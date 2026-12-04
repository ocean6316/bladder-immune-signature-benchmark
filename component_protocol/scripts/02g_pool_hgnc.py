# 路線 F 凍結前（只用表現量與基因名單）：隨機池以路線 C、D random_null 的 universe 為準，做與 signature 端相同的 HGNC prev_symbol 對照後再歸屬（計畫 v3 4.4，D5）
# 用法：python scripts/02g_pool_hgnc.py <out_date>
# 輸入：data/reference/pool_universe_<cancer>_<date>.txt（由 random_null_distributions 的 meta$universe 匯出）、單細胞每基因每大類表、HGNC 完整表、meta-PCNA
# 規則與 02b 相同：meta-PCNA 優先 → 增殖；某類 mean 占五類總和 ≥ share 且 log2FC ≥ lfc → 該類；否則非特異；不在單細胞表或全 0 → 未偵測
# 輸出：data/processed/pool_attribution_<cancer>_hgnc_<date>.csv（三個門檻各一欄、對照依據）、results/step1_pool_attribution_counts_hgnc_<date>.csv
import os, sys
import numpy as np, pandas as pd
out_date = sys.argv[1]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
hg = pd.read_csv(os.path.join(root, "data/reference/hgnc/hgnc_complete_set_20261103.txt"), sep="\t", low_memory=False, usecols=["symbol", "prev_symbol"])
cur = set(hg["symbol"].str.upper())
prev = {}
for sym, al in zip(hg["symbol"], hg["prev_symbol"].fillna("")):
    for a in al.split("|"):
        a = a.strip().upper()
        if a and a not in prev:
            prev[a] = sym.upper()
pcna = set(pd.read_csv(os.path.join(root, "..", "companion_project", "data", "reference", "metaPCNA_Venet2011_TableS1.csv")).iloc[:, 0].astype(str).str.upper())
sc_files = {"kidney": "data/processed/sc_gene_by_class_kidney_Li2022_20261103.csv", "bladder": "data/processed/sc_gene_by_class_bladder_Chen2020_20261103.csv"}
classes = ["lymphoid", "myeloid", "stromal", "endothelial", "tumor_epithelial"]
counts = []
for cancer, scf in sc_files.items():
    sc = pd.read_csv(os.path.join(root, scf)); sc["gene"] = sc["gene"].astype(str).str.upper(); sc = sc.drop_duplicates("gene").set_index("gene")
    M = sc[[f"mean_{c}" for c in classes]].astype(float)
    pool = [g.strip().upper() for g in open(os.path.join(root, f"data/reference/pool_universe_{cancer}_{out_date}.txt"), encoding="utf-8") if g.strip()]
    rows = []
    for g in pool:
        used, basis = g, "as_is"
        if g not in M.index and g not in pcna:
            cand = prev.get(g)
            if cand and cand in M.index:
                used, basis = cand, "prev_symbol"
            elif cand:
                basis = "prev_symbol_not_in_sc"
            elif g in cur:
                basis = "current_not_in_sc"
            else:
                basis = "unknown"
        rec = dict(cancer=cancer, gene=g, gene_used=used, basis=basis)
        for name, st, lt in [("attribution", 0.5, 1.0), ("attribution_40_0.5", 0.4, 0.5), ("attribution_60_1.5", 0.6, 1.5)]:
            if g in pcna or used in pcna:
                rec[name] = "proliferation"; continue
            if used not in M.index:
                rec[name] = "not_detected"; continue
            m = M.loc[used].values; tot = m.sum()
            if tot <= 0:
                rec[name] = "not_detected"; continue
            k = int(np.argmax(m)); share = m[k] / tot; rest = np.delete(m, k).mean(); lfc = np.log2((m[k] + 1e-3) / (rest + 1e-3))
            rec[name] = classes[k] if (share >= st and lfc >= lt) else "nonspecific"
        rows.append(rec)
    d = pd.DataFrame(rows)
    dup = d[d.basis == "prev_symbol"].gene_used.duplicated(keep=False).sum()
    collide = d[(d.basis == "prev_symbol") & d.gene_used.isin(set(d[d.basis == "as_is"].gene))].shape[0]
    f = os.path.join(root, "data/processed", f"pool_attribution_{cancer}_hgnc_{out_date}.csv"); d.to_csv(f, index=False, encoding="utf-8")
    print(f"==== {cancer}: pool {len(d)} | prev_symbol rescued {int((d.basis=='prev_symbol').sum())} | still not in sc {int(d.basis.isin(['prev_symbol_not_in_sc','current_not_in_sc','unknown']).sum())} | mapped-to-duplicate {int(dup)} | mapped onto an as-is pool gene {collide}")
    for name in ["attribution", "attribution_40_0.5", "attribution_60_1.5"]:
        vc = d[name].value_counts()
        for cls, n in vc.items():
            counts.append(dict(cancer=cancer, version=name, cls=cls, n=int(n)))
    print(d.attribution.value_counts().to_string())
pd.DataFrame(counts).to_csv(os.path.join(root, "results", f"step1_pool_attribution_counts_hgnc_{out_date}.csv"), index=False, encoding="utf-8")
print("done")
