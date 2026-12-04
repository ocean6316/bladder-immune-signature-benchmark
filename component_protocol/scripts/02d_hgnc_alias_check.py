# 路線 F Step F1：未偵測基因的 HGNC 別名核對（不碰存活）
# 用法：python scripts/02d_hgnc_alias_check.py <out_date>
# 對主名單（data/reference/signature_list_F_<date>.csv）內 signature 的所有基因符號：
#   若不在該癌別主單細胞表的基因名單內，查 HGNC prev_symbol / alias_symbol 對到現行 symbol，再查是否在單細胞表內。
# 輸出：data/reference/gene_alias_map_<date>.csv（原符號 → 單細胞表中可用的符號，含依據）
import os, sys, glob
import pandas as pd

out_date = sys.argv[1]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
hg = pd.read_csv(os.path.join(root, "data/reference/hgnc/hgnc_complete_set_20261103.txt"), sep="\t", low_memory=False,
                 usecols=["symbol", "alias_symbol", "prev_symbol"])
cur = set(hg["symbol"].str.upper())
lookup = {}
for kind in ["prev_symbol", "alias_symbol"]:
    for sym, al in zip(hg["symbol"], hg[kind].fillna("")):
        for a in al.split("|"):
            a = a.strip().upper()
            if a and a not in lookup:
                lookup[a] = (sym.upper(), kind)

sc_files = {"kidney": "data/processed/sc_gene_by_class_kidney_Li2022_20261103.csv",
            "bladder": "data/processed/sc_gene_by_class_bladder_Chen2020_20261103.csv"}
projs = {"bladder": "路線C_benchmark_20260919", "kidney": "companion_project"}
lst = pd.read_csv(os.path.join(root, f"data/reference/signature_list_F_{out_date}.csv"))
rows = []
for cancer, scf in sc_files.items():
    sc_genes = set(pd.read_csv(os.path.join(root, scf), usecols=["gene"])["gene"].astype(str).str.upper())
    proj = os.path.join(root, "..", projs[cancer])
    idx = pd.read_csv(os.path.join(proj, "signatures/signature_index.csv"), dtype=str)
    keep = set(lst.loc[lst.cancer == cancer, "signature_id"])
    for f in glob.glob(os.path.join(proj, "signatures", "[0-9]*_*.csv")):
        d = pd.read_csv(f, dtype=str)
        if "pmid" not in d.columns or len(d) == 0:
            continue
        sid = idx.loc[idx.pmid == str(d.pmid.iloc[0]), "signature_id"]
        if sid.empty or sid.iloc[0] not in keep:
            continue
        gcol = "gene_symbol" if "gene_symbol" in d.columns else "gene_symbol_reported"
        for g in d[gcol].dropna().astype(str).str.upper().str.strip().unique():
            if not g or g in sc_genes:
                continue
            hit = lookup.get(g)
            cand = hit[0] if hit else None
            status = ("mapped_in_sc" if cand and cand in sc_genes else
                      "mapped_not_in_sc" if cand else
                      "current_symbol_not_in_sc" if g in cur else "unknown_symbol")
            rows.append(dict(cancer=cancer, signature_id=sid.iloc[0], gene_reported=g, hgnc_current=cand or (g if g in cur else ""),
                             basis=hit[1] if hit else ("current" if g in cur else ""), in_sc_after_map=int(bool(cand and cand in sc_genes)), status=status))
out = pd.DataFrame(rows).drop_duplicates()
f = os.path.join(root, f"data/reference/gene_alias_map_{out_date}.csv")
out.to_csv(f, index=False, encoding="utf-8")
print(out.groupby(["cancer", "status"]).size().to_string())
print(out[out.in_sc_after_map == 1].to_string(index=False))
print("寫出：", f)
