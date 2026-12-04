# -*- coding: utf-8 -*-
"""
合併 signatures/index_parts/<pmid>.csv 成 signatures/signature_index.csv，並套用 DOI 修正。
欄位以抽取規範第二節為準；各 part 欄位不齊時以規範欄位為準、缺的填空。
執行：python scripts/08_merge_index.py
"""
import csv
import glob
import json
import os
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SIG = os.path.join(ROOT, "signatures")
FIELDS = ["signature_id", "pmid", "first_author", "year", "journal", "doi", "category", "score_type", "n_genes",
          "genes_with_coefficients", "gene_source_set", "selection_method", "training_cohort", "expression_unit",
          "standardized", "risk_score_formula", "cutoff_method", "validation_cohorts", "reported_train_metrics",
          "reported_validation_metrics", "ici_cohorts_tested", "code_available", "data_available",
          "q1_coef_public", "q2_expr_unit", "q3_cutoff_prespecified", "q4_external_validation", "q5_multivariable",
          "q6_code_public", "q7_ici_tested", "extraction_status", "extraction_source", "notes"]


def main():
    doi_fix = {}
    p = os.path.join(ROOT, "literature", "doi_corrections_all_20260920.csv")
    if os.path.exists(p):
        doi_fix = {r["pmid"]: r["doi_new"] for r in csv.DictReader(open(p, encoding="utf-8")) if r["doi_new"]}
    else:
        p2 = os.path.join(ROOT, "literature", "doi_corrections_20260920.json")
        if os.path.exists(p2):
            doi_fix = json.load(open(p2))
    rows = []
    for f in sorted(glob.glob(os.path.join(SIG, "index_parts", "*.csv"))):
        rs = list(csv.DictReader(open(f, encoding="utf-8-sig")))
        if not rs:
            print("empty", f); continue
        r = rs[0]
        extra = [k for k in r if k not in FIELDS]
        if extra:
            r["notes"] = (r.get("notes", "") + " | extra_cols: " + "; ".join(f"{k}={r[k]}" for k in extra)).strip(" |")
        if r.get("pmid") in doi_fix:
            r["doi"] = doi_fix[r["pmid"]]
        rows.append({k: r.get(k, "") for k in FIELDS})
    rows.sort(key=lambda x: (x["category"], x["year"], x["pmid"]))
    out = os.path.join(SIG, "signature_index.csv")
    with open(out, "w", encoding="utf-8", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=FIELDS); w.writeheader(); w.writerows(rows)
    print(out, len(rows))
    print("status:", Counter(r["extraction_status"] for r in rows))
    print("score_type:", Counter(r["score_type"] for r in rows))
    for q in [f for f in FIELDS if f.startswith("q")]:
        print(q, Counter(r[q] for r in rows))


if __name__ == "__main__":
    main()
