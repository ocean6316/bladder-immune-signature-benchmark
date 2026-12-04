# -*- coding: utf-8 -*-
"""
修正 literature/pubmed_records_raw.csv 的 DOI 欄：原始 efetch 解析誤抓參考文獻的 DOI。
以 Europe PMC search（EXT_ID:<pmid> AND SRC:MED）的 doi 欄為準，逐筆覆寫。
原檔備份為 pubmed_records_raw_doi_uncorrected_<date>.csv；修正紀錄寫 doi_corrections_all_<date>.csv。
執行：python scripts/00d_fix_doi.py [--date 20260920]
"""
import argparse
import csv
import json
import os
import shutil
import time
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
LIT = os.path.join(os.path.dirname(HERE), "literature")


def epmc_doi(pmid):
    q = urllib.parse.quote(f"EXT_ID:{pmid} AND SRC:MED")
    for i in range(3):
        try:
            req = urllib.request.Request(f"https://www.ebi.ac.uk/europepmc/webservices/rest/search?query={q}&format=json&resultType=lite",
                                         headers={"User-Agent": "routeC-benchmark/1.0 (your.email@example.org)"})
            js = json.load(urllib.request.urlopen(req, timeout=30))
            hits = js.get("resultList", {}).get("result", [])
            return hits[0].get("doi", "") if hits else ""
        except Exception:
            time.sleep(2 * (i + 1))
    return None


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--date", default="20260920"); a = ap.parse_args()
    path = os.path.join(LIT, "pubmed_records_raw.csv")
    bak = os.path.join(LIT, f"pubmed_records_raw_doi_uncorrected_{a.date}.csv")
    if not os.path.exists(bak):
        shutil.copy(path, bak)
    rows = list(csv.DictReader(open(bak, encoding="utf-8", newline="")))
    log = []
    for i, r in enumerate(rows):
        new = epmc_doi(r["pmid"])
        status = "lookup_failed" if new is None else ("same" if (new or "").lower() == r["doi"].lower() else ("corrected" if new else "no_doi_in_epmc"))
        log.append({"pmid": r["pmid"], "doi_old": r["doi"], "doi_new": new or "", "status": status})
        if new:
            r["doi"] = new
        if i % 50 == 0:
            print(i, status, flush=True)
        time.sleep(0.25)
    with open(path, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
    with open(os.path.join(LIT, f"doi_corrections_all_{a.date}.csv"), "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["pmid", "doi_old", "doi_new", "status"]); w.writeheader(); w.writerows(log)
    from collections import Counter
    print(Counter(x["status"] for x in log))


if __name__ == "__main__":
    main()
