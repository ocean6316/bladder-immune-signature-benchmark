你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文全文抽出基因、係數與建模細節，寫成 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。

你負責的論文（PMID | 第一作者 | 年 | category）：
{PAPER_LIST}

每篇的資料來源：
- 全文 markdown：literature/fulltext_md/<pmid>.md（含表格與圖說）
- 補充材料：literature/fulltext_supp/<pmid>/（xlsx、docx、pdf、csv；用 python 的 openpyxl、python-docx 或 pdfplumber 讀；沒裝就 pip install）
- 開放取用 PDF：literature/fulltext_pdf/<pmid>.pdf（若有）
- 三者都沒有的，用 literature/pubmed_records_raw.csv 的摘要填能填的欄位，extraction_status 填 missing_fulltext

每篇要產出：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。FirstAuthor 用姓氏（如 Wang），Year 四位數。
2. 一列索引，追加到 signatures/signature_index.csv（若檔案不存在就先寫標題列）。欄位順序依規範第二節。追加前先讀檔確認不會重複 pmid。多個 agent 同時寫這個檔會衝突，所以你改成寫到 signatures/index_parts/<pmid>.csv（一篇一檔，含標題列），最後由我合併。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文表格 > 補充表 > 圖上讀值（note 註明）> 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型。
- 基因對模型與基因集模型依規範處理。
- 報告品質七項 q1 到 q7 依規範定義填 0/1，判斷依據簡短寫在 notes。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處 | 需要人工看的問題」。不要在回報裡貼整個 csv。
