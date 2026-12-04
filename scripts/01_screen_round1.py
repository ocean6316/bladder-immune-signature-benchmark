# -*- coding: utf-8 -*-
"""
路線 C 第一輪規則式初篩（可重現版）。
輸入：literature/pubmed_records_raw.csv（597 筆，PubMed efetch 2026-09-19）
輸出：
  literature/screening_v1_<date>.csv          全部 597 筆的標記與自動決定
  literature/screening_v1_strictA_<date>.csv  嚴格 A 子集
  literature/screening_v1_coreB_<date>.csv    核心 B 子集
  literature/prisma_counts_<date>.csv         PRISMA 各層數字（由程式直接統計，不手抄）
規則定義與 PIPELINE_技術審核版 第 1.2、1.3 節一致。
執行：python scripts/01_screen_round1.py [--date 20260920] [--check]
--check 會與既有的 screening_v1_20260920.csv、screening_v1_coreB_20260920.csv 比對 PMID 集合。
"""
import argparse
import csv
import os
import re
import sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
LIT = os.path.join(ROOT, "literature")

# ---------- 規則（大小寫不分） ----------
RE_PUBTYPE_EXCL = re.compile(
    r"Review|Meta-Analysis|Editorial|Comment|Erratum|Retraction|Retracted Publication|Letter", re.I)
RE_BLADDER = re.compile(r"bladder|urothelial|BLCA", re.I)
RE_PANCANCER = re.compile(r"pan-?cancer", re.I)
RE_SIGNATURE_ANY = re.compile(
    r"signature|risk score|risk model|prognostic model|nomogram|scoring", re.I)
RE_SC = re.compile(r"single[- ]?cell|scRNA", re.I)
RE_IMMUNE_ANY = re.compile(r"immun|checkpoint|PD-?1|PD-?L1|microenvironment", re.I)

RE_MIRNA = re.compile(r"\bmiRNA|microRNA|\bmiR-", re.I)
RE_LNCRNA = re.compile(r"lncRNA|long non-?coding", re.I)
RE_METHYL = re.compile(r"methylation", re.I)
RE_CIRC = re.compile(r"circRNA|circular RNA", re.I)

RE_GEO = re.compile(r"\bGSE\d+|Gene Expression Omnibus", re.I)
RE_ICI = re.compile(
    r"IMvigor|atezolizumab|pembrolizumab|nivolumab|anti-?PD|GSE176307|GSE91061|TIDE", re.I)
RE_LASSO_COX = re.compile(r"LASSO|\bCox\b", re.I)

# 嚴格 A：標題含免疫詞且含 model/score 詞
RE_IMMUNE_TITLE = RE_IMMUNE_ANY
RE_MODEL_TITLE = re.compile(
    r"signature|risk score|risk model|prognostic model|score|model", re.I)
# 核心 B：標題明確含免疫 signature 用語
RE_CORE_B = re.compile(
    r"immune[- ]?related|immune gene|immune checkpoint|checkpoint|PD-?1|PD-?L1|"
    r"immune[- ]?associated|immune signature|immune score|immune infiltration|"
    r"immune microenvironment|immune subtype", re.I)


def subtype(title):
    if RE_MIRNA.search(title):
        return "miRNA"
    if RE_LNCRNA.search(title):
        return "lncRNA"
    if RE_METHYL.search(title):
        return "methylation"
    if RE_CIRC.search(title):
        return "circRNA"
    return "mRNA"


def screen_one(rec):
    title = rec["title"] or ""
    abstract = rec["abstract"] or ""
    ta = title + " " + abstract
    pt = rec.get("pub_types", "") or ""
    reasons = []
    if RE_PUBTYPE_EXCL.search(pt):
        reasons.append("pubtype")
    if not RE_BLADDER.search(title):
        reasons.append("title_not_bladder")
    if RE_PANCANCER.search(title):
        reasons.append("pan-cancer_title")
    if not RE_SIGNATURE_ANY.search(ta):
        reasons.append("no_signature_term")
    if RE_SC.search(title) and not RE_SIGNATURE_ANY.search(title):
        reasons.append("scRNA_focus")
    if not RE_IMMUNE_ANY.search(ta):
        reasons.append("no_immune_term")

    st = subtype(title)
    immune_in_title = int(bool(RE_IMMUNE_ANY.search(title)))
    immune_in_abs = int(bool(RE_IMMUNE_ANY.search(abstract)))
    geo = int(bool(RE_GEO.search(ta)))
    ici = int(bool(RE_ICI.search(ta)))
    lasso = int(bool(RE_LASSO_COX.search(ta)))
    priority = (2 if immune_in_title else (1 if immune_in_abs else 0)) + geo + ici + lasso + (1 if st == "mRNA" else 0)

    out = {
        "pmid": rec["pmid"], "year": rec["year"], "first_author": rec["first_author"],
        "journal": rec["journal"], "title": title, "doi": rec["doi"],
        "subtype": st, "immune_in_title": immune_in_title, "GEO_validation": geo,
        "ICI_cohort": ici, "LASSO_Cox": lasso, "priority_score": priority,
        "auto_decision": "exclude" if reasons else "screen",
        "exclude_reason": ";".join(reasons),
    }
    out["strictA"] = int(out["auto_decision"] == "screen" and st == "mRNA"
                         and bool(RE_IMMUNE_TITLE.search(title)) and bool(RE_MODEL_TITLE.search(title)))
    out["coreB"] = int(out["strictA"] == 1 and bool(RE_CORE_B.search(title)))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--date", default="20260920")
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()

    raw_path = os.path.join(LIT, "pubmed_records_raw.csv")
    with open(raw_path, encoding="utf-8", newline="") as f:
        raw = list(csv.DictReader(f))
    rows = [screen_one(r) for r in raw]

    fields = ["pmid", "year", "first_author", "journal", "title", "doi", "subtype",
              "immune_in_title", "GEO_validation", "ICI_cohort", "LASSO_Cox",
              "priority_score", "auto_decision", "exclude_reason", "strictA", "coreB"]

    def write(path, subset):
        with open(path, "w", encoding="utf-8", newline="") as f:
            w = csv.DictWriter(f, fieldnames=fields)
            w.writeheader()
            for r in subset:
                w.writerow(r)

    out_all = os.path.join(LIT, f"screening_v1_{args.date}.csv")
    out_a = os.path.join(LIT, f"screening_v1_strictA_{args.date}.csv")
    out_b = os.path.join(LIT, f"screening_v1_coreB_{args.date}.csv")

    screened = [r for r in rows if r["auto_decision"] == "screen"]
    strict_a = [r for r in rows if r["strictA"]]
    core_b = sorted([r for r in rows if r["coreB"]], key=lambda r: (-r["priority_score"], r["pmid"]))

    # PRISMA 數字
    reason_counts = Counter()
    for r in rows:
        if r["auto_decision"] == "exclude":
            reason_counts[r["exclude_reason"].split(";")[0]] += 1
    st_counts = Counter(r["subtype"] for r in screened)
    prisma = [
        ("records_identified_pubmed", len(rows)),
        ("round1_excluded_total", len(rows) - len(screened)),
    ] + [(f"round1_excluded_{k}", v) for k, v in sorted(reason_counts.items())] + [
        ("round1_remaining", len(screened)),
    ] + [(f"round1_remaining_{k}", v) for k, v in sorted(st_counts.items())] + [
        ("round1_remaining_lncRNA_supplementary_list", st_counts.get("lncRNA", 0)),
        ("strictA_mRNA_immune_title_model_title", len(strict_a)),
        ("coreB_explicit_immune_signature_title", len(core_b)),
    ]

    if args.check:
        ok = True
        for name, subset in [(f"screening_v1_{args.date}.csv", rows),
                             (f"screening_v1_coreB_{args.date}.csv", core_b)]:
            p = os.path.join(LIT, name)
            if not os.path.exists(p):
                print(f"[check] {name} 不存在，略過")
                continue
            with open(p, encoding="utf-8", newline="") as f:
                old = list(csv.DictReader(f))
            old_ids = {r["pmid"] for r in old}
            new_ids = {r["pmid"] for r in subset}
            if name.startswith("screening_v1_2") or name.startswith("screening_v1_" + args.date):
                old_dec = {r["pmid"]: r["auto_decision"] for r in old}
                new_dec = {r["pmid"]: r["auto_decision"] for r in subset}
                diff = [k for k in old_dec if old_dec[k] != new_dec.get(k)]
                print(f"[check] {name}: PMID 集合相同={old_ids == new_ids}, auto_decision 不同={len(diff)}")
                if diff:
                    ok = False
                    for k in diff[:20]:
                        print("   ", k, old_dec[k], "->", new_dec.get(k))
            else:
                print(f"[check] {name}: 舊 {len(old_ids)} 新 {len(new_ids)} 相同={old_ids == new_ids}")
                if old_ids != new_ids:
                    ok = False
                    print("    舊有新無:", sorted(old_ids - new_ids))
                    print("    新有舊無:", sorted(new_ids - old_ids))
        print("[check] 結果:", "一致" if ok else "不一致")
        for k, v in prisma:
            print(f"  {k}: {v}")
        return 0 if ok else 1

    write(out_all, rows)
    write(out_a, strict_a)
    write(out_b, core_b)
    with open(os.path.join(LIT, f"prisma_counts_{args.date}.csv"), "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(["item", "n"])
        w.writerows(prisma)
    for k, v in prisma:
        print(f"{k}: {v}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
