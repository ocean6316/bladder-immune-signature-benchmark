# 08b_codex_quality_prep.py — Step 8 評分者 3（Codex CLI）的輸入準備（依 signatures/報告品質評分規範_v1_20260929.md）
# 對 55 篇完整係數層論文，各產生一份純文字：正文（fulltext_md；無則 PyMuPDF 文字）+ XML 中的公式與表格文字（md 轉檔會漏 MathML）
# + 補充資料文字（docx 段落與表格、xlsx/xls 每頁前 60 列、pdf 文字、zip 只列檔名）。
# 為維持盲性，輸出放在研究資料夾以外（argv[1]），檔案內不含任何評分或重現結果；每 5 篇一個批次檔。
# 用法：python 08b_codex_quality_prep.py <out_dir>
import csv, os, re, sys, zipfile, html
import pandas as pd, docx, pymupdf

root = r"C:\專案\PDL1_manuscript\路線C_benchmark_20260919"; os.chdir(root)
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
scope = {r["signature_id"]: r for r in csv.DictReader(open("results/signature_scope_20260929.csv", encoding="utf-8"))}
idx = [r for r in csv.DictReader(open("signatures/signature_index.csv", encoding="utf-8")) if scope.get(r["signature_id"], {}).get("tier") == "complete"]
rec = {r["pmid"]: r for r in csv.DictReader(open("literature/pubmed_records_raw.csv", encoding="utf-8"))}
MAXC = 400000

def xml_extras(p):
    f = f"literature/fulltext/{p}.xml"
    if not os.path.exists(f): return ""
    x = open(f, encoding="utf-8", errors="ignore").read()
    parts = []
    for tag in ["disp-formula", "table-wrap"]:
        for m in re.finditer(rf"<{tag}\b.*?</{tag}>", x, re.S):
            t = re.sub(r"<mml:mo[^>]*>(.*?)</mml:mo>", r" \1 ", m.group(0))
            t = re.sub(r"</(tr|p|label|caption)>", "\n", t); t = re.sub(r"</t[dh]>", " | ", t)
            t = html.unescape(re.sub(r"<[^>]+>", " ", t)); t = re.sub(r"[ \t]+", " ", t)
            parts.append(f"[{tag}]\n" + t.strip())
    return "\n\n".join(parts)

def supp_text(p):
    d = f"literature/fulltext_supp/{p}"
    if not os.path.isdir(d): return "（無補充資料檔）"
    out_ = []
    for fn in sorted(os.listdir(d)):
        fp = os.path.join(d, fn); ext = fn.lower().rsplit(".", 1)[-1]
        try:
            if ext == "docx":
                doc = docx.Document(fp); t = [pp.text for pp in doc.paragraphs if pp.text.strip()]
                for tb in doc.tables:
                    for row in tb.rows[:200]: t.append(" | ".join(c.text.strip() for c in row.cells))
                out_.append(f"--- 補充檔 {fn} ---\n" + "\n".join(t))
            elif ext in ("xlsx", "xls"):
                sheets = pd.read_excel(fp, sheet_name=None, header=None)
                for sn, df in sheets.items():
                    out_.append(f"--- 補充檔 {fn} / 工作表 {sn}（共 {len(df)} 列，列出前 60 列）---\n" + df.head(60).to_csv(index=False, header=False))
            elif ext == "pdf":
                out_.append(f"--- 補充檔 {fn} ---\n" + "".join(pg.get_text() for pg in pymupdf.open(fp)))
            elif ext == "zip":
                out_.append(f"--- 補充檔 {fn}（壓縮檔，內含檔名）---\n" + "\n".join(zipfile.ZipFile(fp).namelist()))
            else:
                out_.append(f"--- 補充檔 {fn}（{ext} 格式，未轉文字）---")
        except Exception as e:
            out_.append(f"--- 補充檔 {fn}（讀取失敗：{type(e).__name__}）---")
    return "\n\n".join(out_)

docs = []
for r in idx:
    p = r["pmid"]
    if os.path.exists(f"literature/fulltext_md/{p}.md"): main, src = open(f"literature/fulltext_md/{p}.md", encoding="utf-8", errors="ignore").read(), "fulltext_md"
    else: main, src = open(f"literature/fulltext_pdf_txt_mupdf/{p}.txt", encoding="utf-8", errors="ignore").read(), "pdf_text"
    body = (f"##### 論文 PMID {p}\n題目：{rec.get(p, {}).get('title', '')}\n第一作者：{r['first_author']}（{r['year']}）\n正文來源：{src}\n\n"
            f"=== 正文 ===\n{main}\n\n=== 公式與表格（自 XML 擷取，可能與正文重複）===\n{xml_extras(p) or '（無 XML）'}\n\n=== 補充資料 ===\n{supp_text(p)}\n")
    if len(body) > MAXC: body = body[:MAXC] + "\n（超過長度上限，以下截斷）\n"
    docs.append((p, body))
docs.sort()
for b in range(0, len(docs), 5):
    chunk = docs[b:b + 5]
    with open(os.path.join(out, f"batch_{b // 5 + 1:02d}.md"), "w", encoding="utf-8") as f: f.write("\n\n".join(t for _, t in chunk))
    print(f"batch_{b // 5 + 1:02d}", [p for p, _ in chunk], sum(len(t) for _, t in chunk))
print("papers", len(docs))
