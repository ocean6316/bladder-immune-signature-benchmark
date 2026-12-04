# -*- coding: utf-8 -*-
"""
抓最終納入 signature 的 PMC 開放取用全文（Europe PMC REST，JATS XML）。
輸入：literature/screening_final_<date>.csv（final_decision == include）
輸出：literature/fulltext/<pmid>.xml；索引 literature/fulltext_index_<date>.csv
    欄位：pmid, pmcid, is_open_access, fulltext_xml_downloaded, has_tables, note
抓不到全文者列在索引，請使用者提供 PDF 放到 literature/fulltext_pdf/<pmid>.pdf。
執行：python scripts/05_fetch_fulltext.py [--date 20260920]
"""
import argparse
import csv
import os
import re
import time
import urllib.request
import urllib.parse
import json

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
LIT = os.path.join(ROOT, "literature")
FT = os.path.join(LIT, "fulltext")
os.makedirs(FT, exist_ok=True)
EPMC = "https://www.ebi.ac.uk/europepmc/webservices/rest/"


def get(url, retries=3):
    for i in range(retries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "routeC-benchmark/1.0 (your.email@example.org)"})
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read()
        except Exception as e:
            err = e
            time.sleep(2 * (i + 1))
    raise err


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--date", default="20260920")
    a = ap.parse_args()
    rows = [r for r in csv.DictReader(open(os.path.join(LIT, f"screening_final_{a.date}.csv"), encoding="utf-8", newline=""))
            if r["final_decision"] == "include"]
    out = []
    for r in rows:
        pmid = r["pmid"]
        rec = {"pmid": pmid, "first_author": r["first_author"], "year": r["year"], "pmcid": "", "is_open_access": "",
               "fulltext_xml_downloaded": 0, "has_tables": "", "note": ""}
        try:
            q = urllib.parse.quote(f"EXT_ID:{pmid} AND SRC:MED")
            js = json.loads(get(f"{EPMC}search?query={q}&format=json&resultType=lite"))
            hits = js.get("resultList", {}).get("result", [])
            if hits:
                h = hits[0]
                rec["pmcid"] = h.get("pmcid", "")
                rec["is_open_access"] = h.get("isOpenAccess", "")
            dest = os.path.join(FT, f"{pmid}.xml")
            if rec["pmcid"]:
                if not os.path.exists(dest):
                    xml = get(f"{EPMC}{rec['pmcid']}/fullTextXML")
                    if xml and b"<article" in xml[:2000]:
                        open(dest, "wb").write(xml)
                if os.path.exists(dest):
                    rec["fulltext_xml_downloaded"] = 1
                    txt = open(dest, "rb").read()
                    rec["has_tables"] = len(re.findall(rb"<table-wrap", txt))
            else:
                rec["note"] = "no PMCID"
        except Exception as e:
            rec["note"] = f"error: {type(e).__name__}: {str(e)[:80]}"
        out.append(rec)
        print(pmid, rec["pmcid"], rec["fulltext_xml_downloaded"], rec["has_tables"], rec["note"], flush=True)
        time.sleep(0.4)
    idx = os.path.join(LIT, f"fulltext_index_{a.date}.csv")
    with open(idx, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(out[0].keys()))
        w.writeheader()
        w.writerows(out)
    n_ok = sum(r["fulltext_xml_downloaded"] for r in out)
    print(f"downloaded {n_ok}/{len(out)} -> {idx}")


if __name__ == "__main__":
    main()
