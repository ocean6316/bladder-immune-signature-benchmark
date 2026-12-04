# -*- coding: utf-8 -*-
"""
合併第二輪（核心 B）與補漏池的 Claude 決定，套用使用者裁定，產出最終清單。
輸入：
  literature/screening_v2_<date>.csv        核心 B 65 篇
  literature/screening_pool_<date>.csv      補漏池 94 篇
  literature/user_decisions_<date>.csv      使用者裁定（pmid, user_decision, note）；可為通則列 pmid=ALL_CONDITIONAL
輸出：
  literature/screening_final_<date>.csv     每篇一列，final_decision 與來源
  literature/prisma_counts_<date>.csv       追加第二輪與最終數字
規則：user_decision 非空以使用者為準；空白視為同意 Claude 決定；
      ALL_CONDITIONAL=include 表示所有 include_conditional 視為 include。
執行：python scripts/04_finalize_screening.py [--date 20260920]
"""
import argparse
import csv
import os
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
LIT = os.path.join(os.path.dirname(HERE), "literature")


def read(path):
    with open(path, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--date", default="20260920")
    a = ap.parse_args()
    v2 = read(os.path.join(LIT, f"screening_v2_{a.date}.csv"))
    pool = read(os.path.join(LIT, f"screening_pool_{a.date}.csv"))
    ud_path = os.path.join(LIT, f"user_decisions_{a.date}.csv")
    ud = read(ud_path) if os.path.exists(ud_path) else []
    ud_map = {r["pmid"]: r for r in ud}
    all_cond = ud_map.get("ALL_CONDITIONAL", {}).get("user_decision", "")

    rows = []
    for src, lst in (("coreB", v2), ("pool", pool)):
        for r in lst:
            cd = r["claude_decision"]
            fd, note = cd, ""
            if cd == "include_conditional" and all_cond:
                fd, note = all_cond, "ALL_CONDITIONAL 通則"
            if r["pmid"] in ud_map and ud_map[r["pmid"]]["user_decision"]:
                fd, note = ud_map[r["pmid"]]["user_decision"], ud_map[r["pmid"]].get("note", "")
            rows.append({**{k: r[k] for k in ("pmid", "year", "first_author", "journal", "title", "doi")},
                         "source": src, "claude_decision": cd, "category": r["category"], "reason": r["reason"],
                         "n_genes": r["n_genes"], "ext_cohorts": r["ext_cohorts"], "flag": r["flag"],
                         "user_decision": ud_map.get(r["pmid"], {}).get("user_decision", ""),
                         "final_decision": fd, "decision_note": note})
    order = {"include": 0, "include_conditional": 1, "exclude": 2}
    rows.sort(key=lambda x: (order.get(x["final_decision"], 9), x["source"], x["category"], x["year"], x["pmid"]))
    fields = list(rows[0].keys())
    out = os.path.join(LIT, f"screening_final_{a.date}.csv")
    with open(out, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        w.writerows(rows)

    # PRISMA 追加
    c_v2 = Counter(r["claude_decision"] for r in v2)
    c_pool = Counter(r["claude_decision"] for r in pool)
    c_final = Counter(r["final_decision"] for r in rows)
    c_final_src = Counter((r["source"], r["final_decision"]) for r in rows)
    add = [
        ("round2_coreB_screened", len(v2)),
        ("round2_coreB_include", c_v2["include"]),
        ("round2_coreB_include_conditional", c_v2["include_conditional"]),
        ("round2_coreB_exclude", c_v2["exclude"]),
        ("round2_pool_screened", len(pool)),
        ("round2_pool_include", c_pool["include"]),
        ("round2_pool_include_conditional", c_pool["include_conditional"]),
        ("round2_pool_exclude", c_pool["exclude"]),
        ("round3_user_decisions_applied", sum(1 for r in rows if r["decision_note"])),
        ("final_include_total", c_final["include"]),
        ("final_include_from_coreB", c_final_src[("coreB", "include")]),
        ("final_include_from_pool", c_final_src[("pool", "include")]),
        ("final_exclude_total", c_final["exclude"]),
    ]
    pc = os.path.join(LIT, f"prisma_counts_{a.date}.csv")
    base = [r for r in read(pc) if not (r["item"].startswith("round2_") or r["item"].startswith("round3_") or r["item"].startswith("final_"))]
    with open(pc, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(["item", "n"])
        for r in base:
            w.writerow([r["item"], r["n"]])
        w.writerows(add)
    print(out)
    for k, v in add:
        print(f"  {k}: {v}")
    print("final include by category:", Counter(r["category"] for r in rows if r["final_decision"] == "include"))


if __name__ == "__main__":
    main()
