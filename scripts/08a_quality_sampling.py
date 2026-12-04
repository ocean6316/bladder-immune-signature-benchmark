# 08a_quality_sampling.py — Step 8 分層抽樣 12 篇供使用者獨立評分（依 signatures/報告品質評分規範_v1_20260929.md 第二節）
# 母體：完整係數層、去重複（排除 Jiang_2020_32884943）；分層：評分者 1（Sonnet 抽取時）q2 到 q7 總分的三分位；每層 4 篇；種子 2026。
# 輸出：signatures/quality_rating_sample_20260929.csv、signatures/quality_rating_sheet_user_20260929.xlsx（不含任何評分或重現結果）
import csv, os, random
import numpy as np
from openpyxl import Workbook
from openpyxl.styles import Font, Alignment, PatternFill
from openpyxl.worksheet.datavalidation import DataValidation

os.chdir(r"C:\專案\PDL1_manuscript\路線C_benchmark_20260919")
SEED = 2026
DUP_DROP = "Jiang_2020_32884943"
scope = {r["signature_id"]: r for r in csv.DictReader(open("results/signature_scope_20260929.csv", encoding="utf-8"))}
idx = [r for r in csv.DictReader(open("signatures/signature_index.csv", encoding="utf-8"))
       if scope.get(r["signature_id"], {}).get("tier") == "complete" and r["signature_id"] != DUP_DROP]
def q(v):
    try: return int(float(v))
    except ValueError: return 0
for r in idx: r["total_rater1"] = sum(q(r[k]) for k in ["q2_expr_unit", "q3_cutoff_prespecified", "q4_external_validation", "q5_multivariable", "q6_code_public", "q7_ici_tested"])
tot = np.array([r["total_rater1"] for r in idx])
c1, c2 = np.quantile(tot, [1 / 3, 2 / 3])
for r in idx: r["stratum"] = "low" if r["total_rater1"] <= c1 else ("mid" if r["total_rater1"] <= c2 else "high")
strata = {s: sorted([r for r in idx if r["stratum"] == s], key=lambda r: r["pmid"]) for s in ["low", "mid", "high"]}
print("population", len(idx), "| cut points", c1, c2, "| stratum sizes", {s: len(v) for s, v in strata.items()})
rng = random.Random(SEED)
sample, note = [], []
for s in ["low", "mid", "high"]:
    k = min(4, len(strata[s])); sample += rng.sample(strata[s], k)
    if k < 4: note.append(f"{s} short by {4 - k}")
short = 12 - len(sample)
if short:   # 差額由中層補足，再由其他層
    pool = [r for r in strata["mid"] + strata["low"] + strata["high"] if r not in sample]
    sample += rng.sample(pool, short); note.append(f"filled {short} from remaining pool")
print("sample", len(sample), note)

rec = {r["pmid"]: r for r in csv.DictReader(open("literature/pubmed_records_raw.csv", encoding="utf-8"))}
fti = {r["pmid"]: r for r in csv.DictReader(open("literature/fulltext_index_20260920.csv", encoding="utf-8"))}
order = sample[:]; rng.shuffle(order)   # 評分表順序打亂，不依分層
rows = []
for i, r in enumerate(order, 1):
    p = r["pmid"]; pmc = fti.get(p, {}).get("pmcid", "")
    loc = []
    if os.path.exists(f"literature/fulltext_pdf/{p}.pdf"): loc.append(f"本機 PDF：literature/fulltext_pdf/{p}.pdf")
    if pmc: loc.append(f"https://pmc.ncbi.nlm.nih.gov/articles/{pmc}/")
    if os.path.isdir(f"literature/fulltext_supp/{p}"): loc.append(f"補充資料：literature/fulltext_supp/{p}/")
    rows.append({"no": i, "pmid": p, "signature_id": r["signature_id"], "first_author": r["first_author"], "year": r["year"],
                 "title": rec.get(p, {}).get("title", ""), "doi": r["doi"], "fulltext": "；".join(loc), "stratum": r["stratum"], "total_rater1": r["total_rater1"]})
with open("signatures/quality_rating_sample_20260929.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)

## 使用者評分表（不含分層、評分者 1 分數或任何重現結果）
wb = Workbook(); ws = wb.active; ws.title = "評分"
hdr = ["序號", "PMID", "第一作者", "年份", "題目", "DOI", "全文位置",
       "q1 係數公開", "q1 依據位置", "q2 表現值說明", "q2 依據位置", "q3 切點事先定義", "q3 依據位置", "q4 外部驗證", "q4 依據位置",
       "q5 多變項分析", "q5 依據位置", "q6 程式碼公開", "q6 依據位置", "q7 ICI 世代測試", "q7 依據位置", "備註", "評分日期"]
ws.append(hdr)
for r in rows: ws.append([r["no"], r["pmid"], r["first_author"], r["year"], r["title"], f"https://doi.org/{r['doi']}", r["fulltext"]] + [""] * 16)
fill = PatternFill("solid", fgColor="FFF2CC")
for c in ws[1]: c.font = Font(bold=True); c.alignment = Alignment(wrap_text=True, vertical="top")
dv = DataValidation(type="list", formula1='"0,1"', allow_blank=True); ws.add_data_validation(dv)
for col in [8, 10, 12, 14, 16, 18, 20]:
    dv.add(f"{ws.cell(row=2, column=col).coordinate}:{ws.cell(row=len(rows) + 1, column=col).coordinate}")
    for rr in range(2, len(rows) + 2): ws.cell(row=rr, column=col).fill = fill
widths = [5, 10, 12, 6, 50, 28, 40] + [9, 18] * 7 + [30, 12]
for i, wdt in enumerate(widths, 1): ws.column_dimensions[ws.cell(row=1, column=i).column_letter].width = wdt
for row in ws.iter_rows(min_row=2):
    for c in row: c.alignment = Alignment(wrap_text=True, vertical="top")
ws.freeze_panes = "H2"

rs = wb.create_sheet("判定規則")
rules = [
    ("通則", "只根據論文本身（正文、表、圖、補充資料）判斷。有疑問填 0 並在備註寫原因。填 1 時請寫依據位置（例如 Table 2、Results 3.2、Supplementary Table S3）。"),
    ("q1 係數公開", "1：每個基因的係數以數字列在正文公式、表格、補充資料，或圖上直接印出數字。0：只有係數長條圖沒印數字；只有公式形式沒有數字；只列基因；只給部分基因；給的是單變項 HR 而非最終模型係數。"),
    ("q2 表現值說明", "1：寫明計算 risk score 所用的表現值型態或轉換（FPKM、TPM、log2(x+1)、normalized counts、z-score、RMA 等）。0：只寫從 TCGA 下載 RNA-seq；只說差異分析用 counts 但沒說 risk score 用什麼值。"),
    ("q3 切點事先定義", "1：用中位數、平均值，或訓練世代切點原封不動套到驗證世代；每個世代各自用中位數也算 1；只當連續變項用也算 1。0：用 X-tile、surv_cutpoint、maxstat、Youden 等找最佳切點；各驗證世代各自找最佳切點；方法與結果的切點說法矛盾。"),
    ("q4 外部驗證", "1：至少一個非 TCGA 世代（GEO、ArrayExpress、IMvigor210、院內世代）套用 risk score 並做存活分析（KM、Cox、AUC 任一）。0：只有 TCGA 內部切分或 TCGA 全體；外部世代只看表現量或免疫浸潤、沒做存活分析。"),
    ("q5 多變項分析", "1：多變項 Cox 同時納入 risk score 與至少一個臨床變項（年齡、性別、分期、grade 等）並報告結果。0：只有單變項；只有 nomogram 沒報告多變項 Cox 的 risk score 結果。"),
    ("q6 程式碼公開", "1：GitHub 等程式碼連結，或補充資料附程式碼檔。0：可向作者索取；只寫用了哪些 R 套件。"),
    ("q7 ICI 世代測試", "1：在真正接受免疫檢查點抑制劑治療的世代（IMvigor210、GSE176307 或其他癌別的 ICI 世代）比較反應或存活。0：只用 TIDE、IPS、TCIA 等演算法預測；只比較 PD-L1 等基因表現量。"),
    ("完整規範", "signatures/報告品質評分規範_v1_20260929.md"),
]
rs.append(["項目", "規則"])
for a, b in rules: rs.append([a, b])
rs.column_dimensions["A"].width = 16; rs.column_dimensions["B"].width = 120
for row in rs.iter_rows():
    for c in row: c.alignment = Alignment(wrap_text=True, vertical="top")
for c in rs[1]: c.font = Font(bold=True)
wb.save("signatures/quality_rating_sheet_user_20260929.xlsx")
print("saved sample csv and user sheet")
