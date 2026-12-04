# -*- coding: utf-8 -*-
"""
補抓：(1) 有 PMCID 者的補充材料 zip（Europe PMC supplementaryFiles），解壓到 literature/fulltext_supp/<pmid>/
      (2) Europe PMC 500 錯誤者改走 NCBI PMC OAI 取 XML
      (3) 無 PMCID 者用 Unpaywall 找開放取用 PDF，存 literature/fulltext_pdf/<pmid>.pdf
輸出：更新 literature/fulltext_index_<date>.csv（新增 supp_files、pdf_downloaded、oa_url 欄）
執行：python scripts/05b_fetch_supp_and_oa.py [--date 20260920]
"""
import argparse
import csv
import io
import json
import os
import time
import urllib.parse
import urllib.request
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
LIT = os.path.join(ROOT, "literature")
FT = os.path.join(LIT, "fulltext"); SUPP = os.path.join(LIT, "fulltext_supp"); PDF = os.path.join(LIT, "fulltext_pdf")
for d in (FT, SUPP, PDF):
    os.makedirs(d, exist_ok=True)
EMAIL = "your.email@example.org"
UA = {"User-Agent": f"routeC-benchmark/1.0 ({EMAIL})"}


def get(url, timeout=30):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read(), r.headers.get("Content-Type", "")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--date", default="20260920")
    a = ap.parse_args()
    idx_path = os.path.join(LIT, f"fulltext_index_{a.date}.csv")
    rows = list(csv.DictReader(open(idx_path, encoding="utf-8", newline="")))
    final = {r["pmid"]: r for r in csv.DictReader(open(os.path.join(LIT, f"screening_final_{a.date}.csv"), encoding="utf-8", newline=""))}
    for r in rows:
        pmid = r["pmid"]; r.setdefault("supp_files", ""); r.setdefault("pdf_downloaded", "0"); r.setdefault("oa_url", "")
        # (1) supplementary files
        if r["pmcid"]:
            d = os.path.join(SUPP, pmid)
            try:
                if not os.path.isdir(d) or not os.listdir(d):
                    data, ct = get(f"https://www.ebi.ac.uk/europepmc/webservices/rest/{r['pmcid']}/supplementaryFiles?includeInlineImage=false")
                    if data[:2] == b"PK":
                        os.makedirs(d, exist_ok=True)
                        with zipfile.ZipFile(io.BytesIO(data)) as z:
                            z.extractall(d)
                if os.path.isdir(d):
                    fs = []
                    for root_, _, files in os.walk(d):
                        fs += [os.path.relpath(os.path.join(root_, f), d) for f in files]
                    r["supp_files"] = ";".join(sorted(fs))[:500]
            except Exception as e:
                r["note"] = (r.get("note", "") + f" supp:{type(e).__name__}").strip()
        # (2) XML via NCBI OAI when Europe PMC failed
        if r["pmcid"] and r["fulltext_xml_downloaded"] != "1":
            try:
                num = r["pmcid"].replace("PMC", "")
                data, ct = get(f"https://www.ncbi.nlm.nih.gov/pmc/oai/oai.cgi?verb=GetRecord&identifier=oai:pubmedcentral.nih.gov:{num}&metadataPrefix=pmc")
                if b"<article" in data:
                    s = data.find(b"<article"); e = data.rfind(b"</article>") + len(b"</article>")
                    open(os.path.join(FT, f"{pmid}.xml"), "wb").write(data[s:e])
                    r["fulltext_xml_downloaded"] = "1"; r["note"] = "via NCBI OAI"
            except Exception as e:
                r["note"] = (r.get("note", "") + f" oai:{type(e).__name__}").strip()
        # (3) Unpaywall for OA PDF
        if r["fulltext_xml_downloaded"] != "1":
            doi = final.get(pmid, {}).get("doi", "")
            dest = os.path.join(PDF, f"{pmid}.pdf")
            if os.path.exists(dest):
                r["pdf_downloaded"] = "1"
            elif doi:
                try:
                    js, _ = get(f"https://api.unpaywall.org/v2/{urllib.parse.quote(doi)}?email={EMAIL}")
                    j = json.loads(js)
                    loc = j.get("best_oa_location") or {}
                    url = loc.get("url_for_pdf") or ""
                    r["oa_url"] = url or (loc.get("url") or "")
                    if url:
                        data, ct = get(url)
                        if data[:4] == b"%PDF":
                            open(dest, "wb").write(data); r["pdf_downloaded"] = "1"
                        else:
                            r["note"] = (r.get("note", "") + " oa_not_pdf").strip()
                except Exception as e:
                    r["note"] = (r.get("note", "") + f" unpaywall:{type(e).__name__}").strip()
        print(pmid, r["pmcid"], "xml", r["fulltext_xml_downloaded"], "supp", len(r["supp_files"].split(";")) if r["supp_files"] else 0, "pdf", r["pdf_downloaded"], r.get("note", ""), flush=True)
        time.sleep(0.5)
    fields = ["pmid", "first_author", "year", "pmcid", "is_open_access", "fulltext_xml_downloaded", "has_tables", "supp_files", "pdf_downloaded", "oa_url", "note"]
    with open(idx_path, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields, extrasaction="ignore")
        w.writeheader(); w.writerows(rows)
    print("xml", sum(r["fulltext_xml_downloaded"] == "1" for r in rows), "pdf", sum(r["pdf_downloaded"] == "1" for r in rows), "of", len(rows))


if __name__ == "__main__":
    main()
