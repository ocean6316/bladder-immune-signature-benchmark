# -*- coding: utf-8 -*-
"""
檢查 signatures/ 的抽取結果格式：
- 每個 <PMID>_<Author>_<Year>.csv 欄位齊全、coefficient 可解析、direction 與係數正負一致
- gene_symbol 對照 data/processed/gene_universe.csv，列出對不到與只在少數世代可測的基因
- signature_index.csv 每列對應到一個基因檔，q1..q7 為 0/1
輸出：signatures/extraction_validation_<date>.md
執行：python scripts/07_validate_extraction.py [--date 20260920]
"""
import argparse
import csv
import glob
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SIG = os.path.join(ROOT, "signatures")
GENE_COLS = ["pmid", "gene_symbol_reported", "gene_symbol", "gene_symbol_2", "coefficient", "direction", "coef_source", "note"]
Q = [f"q{i}_" for i in range(1, 8)]


def is_num(x):
    try:
        float(x); return True
    except Exception:
        return False


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--date", default="20260920"); a = ap.parse_args()
    uni = {r["gene_symbol"]: int(r["n_cohorts"]) for r in csv.DictReader(open(os.path.join(ROOT, "data/processed/gene_universe.csv"), encoding="utf-8"))}
    out = [f"# 抽取檢查（{a.date}）", ""]
    files = sorted(glob.glob(os.path.join(SIG, "[0-9]*_*_*.csv")))
    idx_path = os.path.join(SIG, "signature_index.csv")
    idx = list(csv.DictReader(open(idx_path, encoding="utf-8"))) if os.path.exists(idx_path) else []
    idx_by_pmid = {r["pmid"]: r for r in idx}
    out.append(f"- 基因檔 {len(files)} 個，索引列 {len(idx)} 列。")
    problems = []
    summary = []
    for f in files:
        pmid = os.path.basename(f).split("_")[0]
        with open(f, encoding="utf-8-sig", newline="") as fh:
            rd = csv.reader(fh); cols = next(rd, []); rows = [dict(zip(cols, x)) for x in rd if any(x)]
        missing = [c for c in GENE_COLS if c not in cols]
        if missing:
            problems.append(f"{os.path.basename(f)}: 缺欄位 {missing}")
        n = len(rows); n_coef = sum(1 for r in rows if is_num(r.get("coefficient", "")))
        bad_dir = [r["gene_symbol"] for r in rows if is_num(r.get("coefficient", "")) and float(r["coefficient"]) != 0 and
                   ((float(r["coefficient"]) > 0) != (r.get("direction", "") == "risk"))]
        if bad_dir:
            problems.append(f"{os.path.basename(f)}: 係數正負與 direction 不一致 {bad_dir[:6]}")
        syms = [r["gene_symbol"] for r in rows] + [r["gene_symbol_2"] for r in rows if r.get("gene_symbol_2")]
        not_in = [s for s in syms if s and s not in uni]
        low = [s for s in syms if s in uni and uni[s] < 7]
        if pmid not in idx_by_pmid:
            problems.append(f"{os.path.basename(f)}: 索引表沒有此 pmid")
        else:
            ir = idx_by_pmid[pmid]
            for q in Q:
                k = [c for c in ir if c.startswith(q)]
                if not k or ir[k[0]] not in ("0", "1"):
                    problems.append(f"{pmid}: {q} 不是 0/1")
            if ir.get("n_genes") and ir["n_genes"].isdigit() and int(ir["n_genes"]) != n:
                problems.append(f"{pmid}: 索引 n_genes={ir['n_genes']} 但基因檔 {n} 列")
        summary.append((pmid, n, n_coef, len(not_in), len(low), ", ".join(not_in[:8]), ", ".join(low[:8])))
    out += ["", "## 各檔摘要", "", "| pmid | 基因列 | 有係數 | 不在 universe | 少於 7 世代可測 | 不在 universe 的符號 | 少世代符號 |", "|---|---|---|---|---|---|---|"]
    out += [f"| {s[0]} | {s[1]} | {s[2]} | {s[3]} | {s[4]} | {s[5]} | {s[6]} |" for s in summary]
    out += ["", "## 問題", ""] + ([f"- {p}" for p in problems] or ["- 無"])
    no_file = [r["pmid"] for r in idx if not any(os.path.basename(f).startswith(r["pmid"] + "_") for f in files)]
    if no_file:
        out += ["", "索引有但沒有基因檔：" + ", ".join(no_file)]
    open(os.path.join(SIG, f"extraction_validation_{a.date}.md"), "w", encoding="utf-8").write("\n".join(out))
    print("\n".join(out[-(len(problems) + 3):]))
    print(f"files {len(files)} problems {len(problems)}")


if __name__ == "__main__":
    main()
