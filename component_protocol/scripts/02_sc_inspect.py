# 路線 F：單細胞 h5ad 讀入測試（不碰存活）
# 用法：python scripts/02_sc_inspect.py <h5ad 路徑> [輸出 txt]
# 只讀 obs／var 與 X 的少量格子，報告細胞型別欄位、細胞數、是否 raw count、基因名欄位。
import sys, io, hashlib
import anndata as ad
import numpy as np
import pandas as pd

path = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else None
buf = io.StringIO()
def p(*a):
    print(*a); print(*a, file=buf)

a = ad.read_h5ad(path, backed="r")
p("檔案：", path)
p("細胞數 × 基因數：", a.shape)
p("obs 欄位：", list(a.obs.columns))
p("var 欄位：", list(a.var.columns))
for col in ["cell_type", "author_cell_type", "cell_type_ontology_term_id", "disease", "tissue", "assay",
            "donor_id", "sample", "suspension_type", "is_primary_data", "development_stage"]:
    if col in a.obs.columns:
        vc = a.obs[col].value_counts()
        p(f"\n[{col}] {len(vc)} 類")
        p(vc.head(60).to_string())
# 其他可能的作者註解欄位
for col in a.obs.columns:
    if col not in ["cell_type", "author_cell_type", "disease", "tissue", "assay", "donor_id"] and a.obs[col].dtype.name in ("category", "object"):
        n = a.obs[col].nunique()
        if 2 <= n <= 80:
            p(f"\n[候選註解欄位 {col}] {n} 類：", list(a.obs[col].value_counts().head(15).index))
# X 的型態與值
X = a[:2000].to_memory().X
try:
    import scipy.sparse as sp
    vals = X.data[:2000] if sp.issparse(X) else np.asarray(X).ravel()[:2000]
except Exception:
    vals = np.asarray(X).ravel()[:2000]
vals = vals[vals != 0]
p("\nX 前 2000 細胞非零值樣本：", np.round(vals[:10], 3), " 是否皆整數：", bool(np.all(np.mod(vals, 1) == 0)))
if a.raw is not None:
    p("raw 存在：", a.raw.shape)
    Xr = a.raw[:2000].X
    vr = Xr.data[:2000] if hasattr(Xr, "data") else np.asarray(Xr).ravel()[:2000]
    vr = vr[vr != 0]
    p("raw 非零值樣本：", np.round(vr[:10], 3), " 是否皆整數：", bool(np.all(np.mod(vr, 1) == 0)))
p("var 前 5："); p(a.var.head().to_string())
if "feature_name" in a.var.columns:
    fn = a.var["feature_name"].astype(str)
    for g in ["PTPRC", "CD3E", "NKG7", "KLRF1", "CD68", "COL1A1", "PECAM1", "MKI67", "CA9", "EPCAM"]:
        p(f"  {g}: {'有' if (fn == g).any() else '無'}")
# md5
h = hashlib.md5()
with open(path, "rb") as f:
    for chunk in iter(lambda: f.read(1 << 24), b""):
        h.update(chunk)
p("\nmd5：", h.hexdigest())
if out:
    open(out, "w", encoding="utf-8").write(buf.getvalue())
