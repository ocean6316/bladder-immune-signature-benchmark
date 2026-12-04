# 路線 F Step F1：signature 基因的細胞歸屬表（單細胞版主分析；不碰存活）
# 用法：python scripts/02b_cell_attribution.py <cancer: bladder|kidney> <sc_gene_by_class csv> <out_date> [share_thr=0.5] [lfc_thr=1]
# 規則（計畫 3.2）：
#   先 meta-PCNA → proliferation；
#   否則基因在某大類的 mean 占五大類（lymphoid, myeloid, stromal, endothelial, tumor_epithelial）總和 ≥ share_thr
#   且該類 vs 其餘四類平均的 log2FC ≥ lfc_thr → 歸該類；否則 nonspecific；單細胞未偵測 → not_detected。
#   tumor_epithelial、nonspecific、not_detected 合為 "other" 成分。
# 輸出：data/processed/gene_attribution_<cancer>_<date>.csv（每 signature × 基因一列）
#       results/step1_signature_components_<cancer>_<date>.csv（每 signature 一列：各成分基因數、係數絕對值占比）
#       results/step1_attribution_summary_<cancer>_<date>.csv
import sys, os, glob
import numpy as np, pandas as pd

cancer, sc_csv, out_date = sys.argv[1], sys.argv[2], sys.argv[3]
share_thr = float(sys.argv[4]) if len(sys.argv) > 4 else 0.5
lfc_thr = float(sys.argv[5]) if len(sys.argv) > 5 else 1.0
list_csv = sys.argv[6] if len(sys.argv) > 6 else ""    # 可選：主分析名單 data/reference/signature_list_F_<date>.csv
alias_csv = sys.argv[7] if len(sys.argv) > 7 else ""   # 可選：HGNC 別名對照 data/reference/gene_alias_map_<date>.csv
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
keep_ids = None
if list_csv:
    _l = pd.read_csv(list_csv); keep_ids = set(_l.loc[_l.cancer == cancer, "signature_id"])
alias = {}
if alias_csv:
    # 只採 HGNC prev_symbol（正式改名）；alias_symbol 可能一名多指（例如 UCN2 被列為 UTS2 的別名），不採
    _a = pd.read_csv(alias_csv); _a = _a[(_a.cancer == cancer) & (_a.in_sc_after_map == 1) & (_a.basis == "prev_symbol")]
    alias = dict(zip(_a.gene_reported, _a.hgnc_current))
proj = {"bladder": "路線C_benchmark_20260919", "kidney": "companion_project"}[cancer]
proj = os.path.join(root, "..", proj)

# meta-PCNA
pcna = pd.read_csv(os.path.join(root, "..", "companion_project", "data", "reference", "metaPCNA_Venet2011_TableS1.csv"))
pcna_genes = set(pcna.iloc[:, 0].astype(str).str.upper().str.strip())

# 單細胞表
sc = pd.read_csv(sc_csv)
sc["gene"] = sc["gene"].astype(str).str.upper()
classes = ["lymphoid", "myeloid", "stromal", "endothelial", "tumor_epithelial"]
mean_cols = [f"mean_{c}" for c in classes]
sc = sc.drop_duplicates("gene").set_index("gene")

def attribute(g):
    if g in pcna_genes:
        return "proliferation", np.nan, np.nan, np.nan
    if g not in sc.index:
        return "not_detected", np.nan, np.nan, np.nan
    m = sc.loc[g, mean_cols].astype(float).values
    tot = m.sum()
    if tot <= 0:
        return "not_detected", np.nan, np.nan, np.nan
    k = int(np.argmax(m))
    share = m[k] / tot
    rest = np.delete(m, k).mean()
    lfc = np.log2((m[k] + 1e-3) / (rest + 1e-3))
    if share >= share_thr and lfc >= lfc_thr:
        return classes[k], share, lfc, classes[k]
    return "nonspecific", share, lfc, classes[k]

# 讀 signature
idx = pd.read_csv(os.path.join(proj, "signatures", "signature_index.csv"), dtype=str)
rows = []
for f in sorted(glob.glob(os.path.join(proj, "signatures", "[0-9]*_*.csv"))):
    d = pd.read_csv(f, dtype=str)
    if "pmid" not in d.columns or len(d) == 0:
        continue
    pm = str(d["pmid"].iloc[0])
    sid = idx.loc[idx["pmid"] == pm, "signature_id"]
    if sid.empty or pd.isna(sid.iloc[0]):
        continue
    sid = sid.iloc[0]
    if keep_ids is not None and sid not in keep_ids:
        continue
    gcol = "gene_symbol" if "gene_symbol" in d.columns else "gene_symbol_reported"
    for _, r in d.iterrows():
        g = str(r[gcol]).upper().strip()
        if g in ("", "NAN"):
            continue
        coef = pd.to_numeric(r.get("coefficient", np.nan), errors="coerce")
        g_used = alias.get(g, g)
        cls, share, lfc, top = attribute(g_used)
        comp = "other" if cls in ("tumor_epithelial", "nonspecific", "not_detected") else cls
        rows.append(dict(cancer=cancer, signature_id=sid, pmid=pm, gene=g, gene_used=g_used, coefficient=coef,
                         attribution=cls, component=comp, top_class=top, share=share, log2fc=lfc))
att = pd.DataFrame(rows)
os.makedirs(os.path.join(root, "data", "processed"), exist_ok=True)
f1 = os.path.join(root, "data", "processed", f"gene_attribution_{cancer}_{out_date}.csv")
att.to_csv(f1, index=False, encoding="utf-8")

# 每 signature 成分表
comps = ["lymphoid", "myeloid", "stromal", "endothelial", "proliferation", "other"]
out = []
for sid, d in att.groupby("signature_id"):
    n = len(d); absw = d["coefficient"].abs()
    rec = dict(cancer=cancer, signature_id=sid, pmid=d["pmid"].iloc[0], n_genes=n,
               n_coef=int(d["coefficient"].notna().sum()))
    for c in comps:
        m = d["component"] == c
        rec[f"n_{c}"] = int(m.sum())
        rec[f"w_{c}"] = round(float(absw[m].sum() / absw.sum()), 3) if absw.sum() > 0 else np.nan
    rec["n_not_detected"] = int((d["attribution"] == "not_detected").sum())
    rec["n_nonspecific"] = int((d["attribution"] == "nonspecific").sum())
    rec["n_tumor_epithelial"] = int((d["attribution"] == "tumor_epithelial").sum())
    named = [c for c in comps if c != "other" and rec[f"n_{c}"] >= 2]
    rec["n_named_components_ge2"] = len(named)
    rec["named_components"] = ";".join(named)
    rec["eligible_masking_test"] = int(len(named) >= 2 or (len(named) >= 1 and rec["n_other"] >= 2))
    out.append(rec)
comp_tab = pd.DataFrame(out)
f2 = os.path.join(root, "results", f"step1_signature_components_{cancer}_{out_date}.csv")
comp_tab.to_csv(f2, index=False, encoding="utf-8")

# 摘要
vc = att["attribution"].value_counts()
summ = pd.DataFrame({
    "cancer": cancer, "share_thr": share_thr, "lfc_thr": lfc_thr,
    "n_signatures": len(comp_tab), "n_gene_rows": len(att),
    **{f"genes_{k}": int(v) for k, v in vc.items()},
    "sig_two_or_more_named": int((comp_tab["n_named_components_ge2"] >= 2).sum()),
    "sig_one_named_plus_other": int(((comp_tab["n_named_components_ge2"] == 1) & (comp_tab["n_other"] >= 2)).sum()),
    "sig_eligible_masking_test": int(comp_tab["eligible_masking_test"].sum()),
    "sig_lymph_and_myeloid": int(((comp_tab["n_lymphoid"] >= 2) & (comp_tab["n_myeloid"] >= 2)).sum()),
    "sig_lymph_and_stromal": int(((comp_tab["n_lymphoid"] >= 2) & (comp_tab["n_stromal"] >= 2)).sum()),
    "median_prop_other": float((comp_tab["n_other"] / comp_tab["n_genes"]).median()),
}, index=[0])
f3 = os.path.join(root, "results", f"step1_attribution_summary_{cancer}_{out_date}.csv")
summ.to_csv(f3, index=False, encoding="utf-8")
print(summ.T.to_string())
print("寫出：", f1, "\n     ", f2, "\n     ", f3)
