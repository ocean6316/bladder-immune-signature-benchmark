# 路線 F 凍結：複製世代物件與 signature 基因檔到本資料夾、計算凍結清單 md5（計畫 v4 第七節凍結清單）
# 用法：python scripts/02z_freeze_manifest.py <freeze_date>
# 輸出：data/reference/routeF_freeze_md5_<date>.csv（路徑、md5、大小、角色）；data/processed/cohorts_norm_<cancer>_frozen_<date>.rds（不進 git，只記 md5）；signatures/<cancer>/*.csv
import os, sys, hashlib, shutil, glob
import pandas as pd
date = sys.argv[1]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
base = os.path.join(root, "..")
C = os.path.join(base, "路線C_benchmark_20260919"); D = os.path.join(base, "companion_project"); E = os.path.join(base, "companion_project_2")
def md5(p):
    h = hashlib.md5()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()
rows = []
def add(p, role, src=None):
    rows.append(dict(path=os.path.relpath(p, root).replace("\\", "/"), md5=md5(p), bytes=os.path.getsize(p), role=role, source=(os.path.relpath(src, base).replace("\\", "/") if src else "")))
# 1. 世代物件（複製；不進 git）
for cancer, src in [("bladder", os.path.join(C, "data/processed/cohorts_norm_v3.rds")), ("kidney", os.path.join(D, "data/processed/cohorts_norm_v2.rds"))]:
    dst = os.path.join(root, "data/processed", f"cohorts_norm_{cancer}_frozen_{date}.rds")
    if not os.path.exists(dst): shutil.copy2(src, dst)
    assert md5(src) == md5(dst)
    add(dst, "cohorts", src)
# 2. signature 基因檔（主名單）
lst = pd.read_csv(os.path.join(root, f"data/reference/signature_list_F_{date}.csv"))
for cancer, proj in [("bladder", C), ("kidney", D)]:
    idx = pd.read_csv(os.path.join(proj, "signatures/signature_index.csv"), dtype=str)
    os.makedirs(os.path.join(root, "signatures", cancer), exist_ok=True)
    keep = set(lst.loc[lst.cancer == cancer, "signature_id"])
    n = 0
    for f in sorted(glob.glob(os.path.join(proj, "signatures", "[0-9]*_*.csv"))):
        pm = os.path.basename(f).split("_")[0]
        sid = idx.loc[idx.pmid == pm, "signature_id"]
        if sid.empty or sid.iloc[0] not in keep: continue
        dst = os.path.join(root, "signatures", cancer, os.path.basename(f)); shutil.copy2(f, dst); add(dst, "signature_genes", f); n += 1
    print(cancer, "signature files copied:", n, "of", len(keep))
    shutil.copy2(os.path.join(proj, "signatures/signature_index.csv"), os.path.join(root, "signatures", cancer, "signature_index.csv")); add(os.path.join(root, "signatures", cancer, "signature_index.csv"), "signature_index", os.path.join(proj, "signatures/signature_index.csv"))
# 3. 旗標、範圍、重現判定（引用的路線 C、D 檔，記 md5 不複製）
for p, role in [(os.path.join(C, "signatures/cohort_overlap_flags_20260929.csv"), "flags_bladder"), (os.path.join(D, "signatures/cohort_overlap_flags_20261011.csv"), "flags_kidney"),
                (os.path.join(C, "results/signature_scope_20260929.csv"), "scope_bladder"), (os.path.join(C, "results/step4_signature_calls_20260929.csv"), "reproduction_bladder"),
                (os.path.join(D, "results/step4b_pooled_20261005_n53.csv"), "reproduction_kidney"), (os.path.join(D, "data/reference/metaPCNA_Venet2011_TableS1.csv"), "metaPCNA"),
                (os.path.join(E, "data/reference/MCPcounter_genes_20261005.txt"), "MCPcounter"), (os.path.join(E, "results/E1_axis_scores_C_20261005.rds"), "E1_axes_bladder"),
                (os.path.join(D, "results/E1_axis_scores_20261006.rds"), "E1_axes_kidney")]:
    rows.append(dict(path="(external) " + os.path.relpath(p, base).replace("\\", "/"), md5=md5(p), bytes=os.path.getsize(p), role=role, source=""))
# 4. 本資料夾凍結清單
pats = [("data/reference/signature_list_F_*.csv", "signature_list"), ("data/reference/sc_class_map_*.json", "sc_class_map"), ("data/reference/sc_datasets_md5_*.csv", "sc_datasets"),
        ("data/reference/gene_alias_map_*.csv", "alias_map"), ("data/reference/pool_universe_*.txt", "pool_universe"),
        ("data/processed/sc_gene_by_class_*.csv", "sc_gene_by_class"), ("data/processed/gene_attribution_*_20261103m*.csv", "attribution"), ("data/processed/pool_attribution_*_hgnc_*.csv", "pool_attribution"),
        ("results/step1_layers_*.csv", "layers"), ("results/step1_component_validity*_*.csv", "validity"), ("results/step1_eligible_*.csv", "eligible"), ("results/step1_sim_*.csv", "simulation"),
        ("results/step1_pool_attribution_counts_hgnc_*.csv", "pool_counts"), ("results/Step1_*.md", "reports"),
        ("計畫/研究設計與分析方法_v4_*.md", "plan_frozen"), ("scripts/02*.py", "scripts"), ("scripts/02*.R", "scripts"), ("scripts/01_*.R", "scripts")]
for pat, role in pats:
    for p in sorted(glob.glob(os.path.join(root, pat))):
        add(p, role)
out = pd.DataFrame(rows); f = os.path.join(root, "data/reference", f"routeF_freeze_md5_{date}.csv"); out.to_csv(f, index=False, encoding="utf-8")
print(out.role.value_counts().to_string()); print("寫出：", f)
