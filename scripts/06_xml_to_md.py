# -*- coding: utf-8 -*-
"""
把 PMC JATS XML 全文轉成精簡 Markdown，供 signature 抽取用。
輸入：literature/fulltext/<pmid>.xml
輸出：literature/fulltext_md/<pmid>.md
內容：標題、摘要、方法與結果各段落文字、所有表格（轉成 markdown table）、圖說、補充材料連結。
執行：python scripts/06_xml_to_md.py [pmid ...]（不給參數則全部）
"""
import os
import re
import sys
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
LIT = os.path.join(os.path.dirname(HERE), "literature")
SRC = os.path.join(LIT, "fulltext")
DST = os.path.join(LIT, "fulltext_md")
os.makedirs(DST, exist_ok=True)


def text(el):
    if el is None:
        return ""
    return re.sub(r"\s+", " ", "".join(el.itertext())).strip()


XL = "{http://www.w3.org/1999/xlink}href"


def supp_href(sm):
    h = sm.get(XL, "")
    if not h:
        m = sm.find(".//media")
        if m is not None:
            h = m.get(XL, "")
    return h


def table_to_md(tw):
    lines = []
    label = text(tw.find("label")); cap = text(tw.find("caption"))
    lines.append(f"**{label} {cap}**".strip())
    tbl = tw.find(".//table")
    if tbl is None:
        alt = tw.find(".//graphic")
        lines.append(f"[table as image: {alt.get('{http://www.w3.org/1999/xlink}href') if alt is not None else '?'}]")
        return "\n".join(lines)
    rows = []
    for tr in tbl.iter("tr"):
        cells = []
        for c in tr:
            if c.tag in ("td", "th"):
                t = text(c).replace("|", "/")
                span = int(c.get("colspan", "1") or 1)
                cells.append(t)
                cells.extend([""] * (span - 1))
        rows.append(cells)
    if not rows:
        return "\n".join(lines)
    w = max(len(r) for r in rows)
    rows = [r + [""] * (w - len(r)) for r in rows]
    lines.append("| " + " | ".join(rows[0]) + " |")
    lines.append("|" + "---|" * w)
    for r in rows[1:]:
        lines.append("| " + " | ".join(r) + " |")
    foot = tw.find("table-wrap-foot")
    if foot is not None:
        lines.append("_" + text(foot) + "_")
    return "\n".join(lines)


def sec_md(sec, depth=2):
    out = []
    title = text(sec.find("title"))
    if title:
        out.append("#" * min(depth, 5) + " " + title)
    for child in sec:
        if child.tag == "p":
            out.append(text(child))
        elif child.tag == "sec":
            out.append(sec_md(child, depth + 1))
        elif child.tag == "table-wrap":
            out.append(table_to_md(child))
        elif child.tag == "fig":
            out.append(f"[Figure {text(child.find('label'))}: {text(child.find('caption'))}]")
        elif child.tag == "supplementary-material":
            href = supp_href(child)
            out.append(f"[Supplementary: {text(child.find('label'))} {text(child.find('caption'))} {href}]")
        elif child.tag not in ("title", "label"):
            t = text(child)
            if t:
                out.append(f"[{child.tag}] " + t)
    return "\n\n".join(x for x in out if x)


def convert(pmid):
    path = os.path.join(SRC, f"{pmid}.xml")
    root = ET.parse(path).getroot()
    art = root if root.tag == "article" else root.find(".//article")
    front = art.find("front"); body = art.find("body"); back = art.find("back")
    md = [f"# PMID {pmid}: {text(front.find('.//article-title'))}"]
    md.append("## Abstract\n\n" + text(front.find(".//abstract")))
    if body is not None:
        for sec in body.findall("sec"):
            md.append(sec_md(sec))
        # tables/figs floating outside sections
        for tw in body.findall("table-wrap"):
            md.append(table_to_md(tw))
    # floats-group
    for tw in art.findall(".//floats-group/table-wrap"):
        md.append(table_to_md(tw))
    if back is not None:
        for sm in back.findall(".//supplementary-material"):
            href = supp_href(sm)
            md.append(f"[Supplementary: {text(sm.find('label'))} {text(sm.find('caption'))} {href}]")
    out = os.path.join(DST, f"{pmid}.md")
    open(out, "w", encoding="utf-8").write("\n\n".join(md))
    return out


def main():
    pmids = sys.argv[1:] or [f[:-4] for f in os.listdir(SRC) if f.endswith(".xml")]
    for p in pmids:
        try:
            o = convert(p)
            n = open(o, encoding="utf-8").read().count("\n|")
            print(p, "ok", "table_rows", n)
        except Exception as e:
            print(p, "ERROR", type(e).__name__, str(e)[:100])


if __name__ == "__main__":
    main()
