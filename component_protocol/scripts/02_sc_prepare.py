# 路線 F Step F1：單細胞 h5ad → 每基因每大類表現表（不碰存活）
# 用法：python scripts/02_sc_prepare.py data/reference/sc_class_map_<dataset>.json <out_date>
# 輸出：data/processed/sc_gene_by_class_<dataset>_<date>.csv
#   每基因一列：各大類的 mean_log1p_cp10k、detect_frac、n_cells；另輸出每細類（fine_col）版本供描述
#   results/step1_sc_cell_counts_<dataset>_<date>.csv：各大類細胞數
import sys, json, os, hashlib
import numpy as np, pandas as pd
import anndata as ad
import scipy.sparse as sp

cfg_path, out_date = sys.argv[1], sys.argv[2]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
cfg = json.load(open(cfg_path, encoding="utf-8"))
tag = cfg["dataset"]
path = os.path.join(root, cfg["file"])

a = ad.read_h5ad(path, backed="r")
obs = a.obs
keep = np.ones(a.n_obs, dtype=bool)
for col, vals in cfg.get("cell_filters", {}).items():
    keep &= obs[col].astype(str).isin(vals).values
cls = obs[cfg["author_class_col"]].astype(str).map(cfg["class_map"])
keep &= cls.notna().values
idx = np.where(keep)[0]
print(f"{tag}: 全部 {a.n_obs} 細胞，篩後 {len(idx)}")
cls = cls.values[idx]
fine = obs[cfg["fine_col"]].astype(str).values[idx] if cfg.get("fine_col") else cls

# 基因名
var = a.raw.var if (cfg.get("use_raw") and a.raw is not None) else a.var
genes = var[cfg["gene_name_col"]].astype(str).values if cfg["gene_name_col"] in var.columns else var.index.astype(str).values  # "__index__" 或不存在的欄名 → 用 index
n_genes = len(genes)

def chunk_iter(rows, step=20000):
    for s in range(0, len(rows), step):
        r = rows[s:s + step]
        X = a.raw[r].X if (cfg.get("use_raw") and a.raw is not None) else a[r].X
        X = sp.csr_matrix(X) if not sp.issparse(X) else X.tocsr()
        yield r, X

def accumulate(group_labels, label_set):
    sums = {g: np.zeros(n_genes) for g in label_set}
    det = {g: np.zeros(n_genes) for g in label_set}
    n = {g: 0 for g in label_set}
    for r, X in chunk_iter(idx):
        lib = np.asarray(X.sum(axis=1)).ravel(); lib[lib == 0] = 1
        Xn = sp.diags(1e4 / lib) @ X
        Xn.data = np.log1p(Xn.data)
        lab = group_labels[np.searchsorted(idx, r)]
        for g in label_set:
            m = lab == g
            if m.any():
                sub = Xn[m]
                sums[g] += np.asarray(sub.sum(axis=0)).ravel()
                det[g] += np.asarray((sub > 0).sum(axis=0)).ravel()
                n[g] += int(m.sum())
    out = pd.DataFrame({"gene": genes})
    for g in label_set:
        out[f"mean_{g}"] = sums[g] / max(n[g], 1)
        out[f"detect_{g}"] = det[g] / max(n[g], 1)
    return out, n

classes = sorted(set(cls))
tab, ncells = accumulate(cls, classes)
tab.insert(1, "dataset", tag)
os.makedirs(os.path.join(root, "data", "processed"), exist_ok=True)
f1 = os.path.join(root, "data", "processed", f"sc_gene_by_class_{tag}_{out_date}.csv")
tab.to_csv(f1, index=False, encoding="utf-8")
print("寫出：", f1)

fine_set = sorted(set(fine))
tabf, nf = accumulate(fine, fine_set)
f2 = os.path.join(root, "data", "processed", f"sc_gene_by_finetype_{tag}_{out_date}.csv")
tabf.to_csv(f2, index=False, encoding="utf-8")
print("寫出：", f2)

cnt = pd.DataFrame({"dataset": tag, "level": ["class"] * len(classes) + ["fine"] * len(fine_set),
                    "label": classes + fine_set,
                    "n_cells": [ncells[g] for g in classes] + [nf[g] for g in fine_set]})
f3 = os.path.join(root, "results", f"step1_sc_cell_counts_{tag}_{out_date}.csv")
cnt.to_csv(f3, index=False, encoding="utf-8")
print(cnt[cnt.level == "class"].to_string(index=False))
h = hashlib.md5()
with open(path, "rb") as f:
    for c in iter(lambda: f.read(1 << 24), b""):
        h.update(c)
print("來源檔 md5：", h.hexdigest())
