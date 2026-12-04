# Supplementary Methods S1. Use of AI-assisted tools and full prompts

This supplement accompanies the section Use of AI-assisted tools and follows the journal policy that the AI tools, their versions and the full prompts used in producing the work be disclosed.
Prompts are reproduced verbatim in their original language (Chinese or English); file paths refer to the project repository.

## A. Tasks, tools, human roles and verification

| Task | Tool and version | Dates (2026) | Human role | Verification |
|---|---|---|---|---|
| Development of the detailed protocol | Claude Opus 5.5 and Claude Fable 5.1 (Anthropic), interactive sessions | 20–29 Sep | First author defined the study question, scope and analytical priorities and approved the study decisions | Version-controlled protocol and deviation log |
| Title and abstract screening | Claude Opus 5 and 5.5, Claude Fable 5.1, interactive sessions; criteria in Supplementary Methods (search and selection) | 19–20 Sep | First author decided on the class of conditional records | Scripted first-round rules; screening decisions recorded per record |
| Full-text data extraction, figure reading, reporting-quality rater 1 | Claude Sonnet 5 subagents (prompt C1) | 20–22 Sep | First author supplied PDFs not openly available | Validation script; PyMuPDF sign check (13 PDFs); fidelity analysis; second extraction |
| Implementation and execution of the analysis code; step reports | Claude Opus 5.5, interactive session | 29 Sep–3 Oct | Directed by the first author, who reviewed each step report and decided on study choices | Fully reproducible scripts (seed 2026); internal reviews; review of the pipeline and code, with independent re-execution of the analyses, by a co-author with bioinformatics expertise (C.-H.L.; no major flaws found) |
| Parsing of reported validation metrics (Step 7) | Claude Sonnet 5.5 subagent (prompt in C3) | 29 Sep | — | Spot check of 10 of 140 rows by an independent review |
| Reporting-quality rater 3 | Codex CLI 0.158.0-alpha.2.1 (OpenAI), model gpt-5.6-sol, reasoning effort high, read-only sandbox, input folder outside the project (prompt C2) | 29 Sep–1 Oct | — | Event logs audited: no file access beyond the supplied text |
| Evidence retrieval for rating disagreements (blinded to ratings) | Claude Sonnet 5.5 subagent (prompt in C3) | 3 Oct | — | Evidence quotes stored with locations |
| Adjudication of rating disagreements | Claude Opus 5.5 (aware of reproducibility results) | 3 Oct | Rater 2 discussed and accepted adjudications differing from rater 2 | Sensitivity analyses with rater 1, rater 3 and rater 2 original scores |
| Internal methodological reviews of the protocol, step reports, figures and manuscript | Claude Sonnet 5.5 and Opus 5.5 subagents (prompts in C3) | 29 Sep–3 Oct | First author reviewed the resulting revisions | Each review and its handling recorded |
| Independent second extraction (instructed not to access the first extraction) | Claude Sonnet 5.5 subagents (prompts in C3) | 3 Oct | — | Term-by-term comparison script |
| Assistance in preparing the manuscript | Claude Opus 5.5, interactive session | 3 Oct onwards | The first author reviewed and revised the text sentence by sentence (October 2026); co-author approval is recorded in the cover letter | Internal reviews against source results |

Human input (first author): study direction and scope; decisions on duplicate handling, conditional records and analysis choices proposed during the work; provision of full texts obtained through institutional access; rater 2 scores for 12 papers; review of the protocol, every step report and the manuscript.

## B. Interactive sessions

Protocol development, screening, coordination of extraction, analysis code and manuscript drafting were carried out in interactive Claude Code sessions in which the first author gave instructions and approved decisions step by step.
These sessions comprise several thousand exchanges and cannot be reproduced in full here; the session logs are retained and are available from the corresponding author on request.
Models recorded in the project sessions (number of model responses):

| Session (start date) | Main session models | Subagent models |
|---|---|---|
| 05885a0b (2026-09-20) | claude-fable-5-1 (413); claude-opus-5 (93) | claude-sonnet-5 (944); claude-fable-5-1 (129); claude-sonnet-5-5 (17) |
| 38f62c6e (2026-09-20) | claude-opus-5-5 (735); claude-opus-5 (126); claude-fable-5-1 (76) | claude-opus-5-5 (89) |
| 3bd40d0f (2026-09-29) | claude-fable-5-1 (624) | claude-fable-5-1 (601) |
| 88ad1046 (2026-10-03) | claude-opus-5-5 (13); claude-fable-5-1 (2) |  |
| c4e94109 (2026-09-18) | claude-fable-5-1 (583) |  |
| ec2ef0f8 (2026-09-29) | claude-opus-5-5 (921) | claude-sonnet-5-5 (708); claude-opus-5-5 (197) |

Sessions c4e94109 (18 Sep) and 3bd40d0f (29 Sep onwards) concerned other projects in the same folder (re-analysis of a previous manuscript and a renal cancer study) and are listed for completeness only.

## C. Verbatim prompts

### C1. Data extraction (Claude Sonnet 5 subagents)

Agent prompt template (`signatures/agent_prompt_template.md`; {PAPER_LIST} was replaced by the papers of each batch):

```text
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
```

Extraction protocol read by each agent (`signatures/抽取規範_v1_20260920.md`):

```text
# Signature 抽取規範（v1，2026-09-20）

每篇納入論文產出兩樣東西：一個基因層級 csv，一列索引資料。
抽取者只抄原文，不推論、不補值；原文沒有的欄位填 `NR`（not reported）。
所有數字保留原文精度，不四捨五入。

## 一、基因層級檔：`signatures/<PMID>_<FirstAuthor>_<Year>.csv`

UTF-8，逗號分隔，一列一個基因（基因對模型一列一對）。

| 欄位 | 內容 |
|---|---|
| pmid | PubMed ID |
| gene_symbol_reported | 原文寫的符號，原樣保留 |
| gene_symbol | HGNC 現行符號；與原文相同就照抄，不同時填更新後符號並在 note 說明 |
| gene_symbol_2 | 基因對模型的第二個基因；非基因對留空 |
| coefficient | 原文係數（LASSO 或 Cox 的 beta）；只給 HR 者填 log(HR) 並在 coef_source 註明 `log_HR`；沒有係數填 `NR` |
| direction | `risk`（係數 > 0 或 HR > 1）或 `protective`；原文只給方向也填 |
| coef_source | 係數出處：`Table 2`、`Figure 3B`、`Supplementary Table S3`、`text`、`log_HR`、`NR` |
| note | 任何需要說明的事：符號更新、係數為近似值、圖上讀值等 |

規則：
- 基因集分數模型（ssGSEA、GSVA）：一列一個基因，coefficient 填 `NA`，索引列 `score_type` 填 `gene_set`，若有多個基因集，加欄 `gene_set_name`。
- 基因對模型：`gene_symbol` 與 `gene_symbol_2` 各一個基因，coefficient 為該對的係數；索引列 `score_type` 填 `gene_pair`，並在 `risk_score_formula` 寫清楚比較規則（如 gene_a > gene_b 記 1）。
- 係數只在圖上（forest plot、bar plot）者：盡量讀值，coef_source 填圖號並在 note 寫「圖上讀值」，索引列 `genes_with_coefficients` 仍算有。
- 係數完全沒有者：coefficient 全填 `NR`，索引列 `score_type` 填 `equal_weight`，這篇會以等權重近似並標記部分重現。
- lncRNA 或非編碼基因照抄，note 標 `non-coding`，計分時依 20% 缺失規則處理。

## 二、索引列：`signatures/signature_index.csv`

一篇一列，欄位如下（依序）。

| 欄位 | 內容 |
|---|---|
| signature_id | `<FirstAuthor>_<Year>_<PMID>` |
| pmid、first_author、year、journal、doi | 書目 |
| category | 沿用篩選表的 category |
| score_type | `weighted_linear`、`gene_pair`、`gene_set`、`equal_weight`、`other`（other 要在 notes 說明，例如 RSF） |
| n_genes | 基因數（基因對填對數，並在 notes 註明涉及基因數） |
| genes_with_coefficients | 有係數的基因數 |
| gene_source_set | 起始基因集：`ImmPort`、`InnateDB`、`MSigDB C7`、`checkpoint genes`、`CIBERSORT-derived`、`scRNA marker` 等 |
| selection_method | 篩選方法鏈，如 `DEG > uniCox > LASSO > multiCox` |
| training_cohort | 訓練世代名稱與 n，如 `TCGA-BLCA (n=404)`；若拆 train/test 寫清楚 |
| expression_unit | 訓練資料表現值型態：`FPKM`、`TPM`、`counts`、`log2(FPKM+1)`、`NR` |
| standardized | 建模前是否標準化：`yes`、`no`、`NR` |
| risk_score_formula | 原文公式或描述，如 `sum(coef_i * expr_i)`；基因對寫比較規則 |
| cutoff_method | `median`、`optimal (surv_cutpoint)`、`mean`、`training-derived`、`NR` |
| validation_cohorts | 外部驗證世代，分號分隔，如 `GSE13507 (n=165); IMvigor210 (n=298)` |
| reported_train_metrics | 訓練世代報告值，如 `AUC 1/3/5y 0.71/0.75/0.77; HR 10 (5.6-19)` |
| reported_validation_metrics | 各驗證世代報告值，同格式，以世代名前綴 |
| ici_cohorts_tested | 測過的 ICI 世代與結果，如 `IMvigor210: OS HR 2.42 p=0.0009; response NR`；沒測填 `none` |
| code_available | `yes (URL)`、`no`、`on request` |
| data_available | 同上 |
| q1_coef_public | 報告品質項 1：完整公開基因與係數，0/1 |
| q2_expr_unit | 項 2：說明表現值型態與轉換，0/1 |
| q3_cutoff_prespecified | 項 3：cutoff 事先定義（median、mean、訓練世代切點），非最佳切點，0/1 |
| q4_external_validation | 項 4：至少一個外部驗證世代，0/1 |
| q5_multivariable | 項 5：校正臨床變項的多變項分析，0/1 |
| q6_code_public | 項 6：程式碼或分析流程公開，0/1 |
| q7_ici_tested | 項 7：在 ICI 治療世代測試過，0/1 |
| extraction_status | `complete`、`partial_no_coef`、`partial_figure_read`、`missing_fulltext`、`pending_pdf` |
| extraction_source | 用了哪些檔：`fulltext_md`、`supp: <檔名>`、`pdf` |
| notes | 其他 |

## 三、抽取流程

1. 先讀 `literature/fulltext_md/<pmid>.md`，找 Methods 的建模段落與 Results 的 signature 表。
2. 若係數在補充材料，看 `literature/fulltext_supp/<pmid>/` 內的 xlsx、docx、pdf。
3. 找不到全文者，看 `literature/fulltext_pdf/<pmid>.pdf`；還是沒有就填 `missing_fulltext`，只用摘要填能填的欄位。
4. 基因符號用 `data/processed/gene_universe.csv` 對照；對不到的符號在 note 標 `not in universe`，不要自行改名，除非確定是舊符號（例如 `C10orf54` → `VSIR`）。
5. 寫完後跑 `python scripts/07_validate_extraction.py` 檢查格式。

## 四、常見陷阱

- 係數正負與 direction 要一致；原文 HR < 1 但寫在 risk 組的要照原文，note 標記矛盾。
- LASSO 後又做 multiCox 的，以最終模型的係數為準，並在 selection_method 寫清楚。
- 同一篇有多個模型（如 AI-score 與 prognostic model），只抽宣稱為預後 risk score 的那個，其他在 notes 提一句。
- 表格是圖片時（`[table as image: ...]`），先看補充材料或 pdf；都沒有就填 `partial_figure_read` 並說明。
```

### C2. Reporting-quality rating protocol and rater 3 prompt

Rating protocol (`signatures/報告品質評分規範_v1_20260929.md`):

```text
# 報告品質評分規範 v1（2026-09-29）

本文件在抽樣與任何第二、第三評分之前 commit，作為 Step 8 評分的依據。
所有評分者都只根據論文本身（正文、表格、圖、補充資料）判斷，不參考本研究的任何結果或其他評分者的分數。

## 一、評分者與範圍

| 評分者 | 範圍 | 盲性 |
|---|---|---|
| 評分者 1：Sonnet subagent | 64 篇（2026-09-20 至 09-27 抽取時完成，依抽取規範的簡略定義） | 評分時尚無任何重現結果 |
| 評分者 2：使用者（張顥瀚） | 分層抽樣 12 篇 | 看不到評分者 1、3 的分數，評分表不列任何重現結果 |
| 評分者 3：Codex CLI（GPT，另一家廠牌模型） | 55 篇完整係數層論文 | 只提供論文全文與補充資料文字；工作目錄與本研究資料夾隔離；事件紀錄保留以供稽核 |

- 評分者 2、3 依本文件的詳細規則評分；評分者 1 依抽取規範的簡略定義，規則細化可能造成部分不一致，報告時說明。
- 最終分數：三位（或兩位）一致者照用；不一致者由主分析者回原文查證後裁定，保留裁定紀錄與依據。
- 一致性：評分者兩兩 Cohen kappa（每項與總分）；12 篇三位評分者另報 Fleiss kappa；並報告原始一致率。

## 二、分層抽樣（12 篇，評分者 2）

- 母體：完整係數層且去重複後的 signature 論文（54 篇；Jiang 2020 32884943 與 Tang 2020 32763782 相同，依使用者決定只保留 Tang 2020）。
- 分層依據：評分者 1 的品質總分（q2 到 q7 六項相加，0 到 6），依三分位切成低、中、高三層；每層隨機抽 4 篇。
- 若某層不足 4 篇，差額由相鄰層補足，並記錄。
- 隨機種子 2026；抽樣腳本 `scripts/08a_quality_sampling.py`，結果 `signatures/quality_rating_sample_20260929.csv`。
- 抽樣只用評分者 1 的分數分層，不用任何重現結果。

## 三、七項判定規則

每項填 1 或 0；有疑問時填 0，並在備註寫原因。
每項填 1 時，請記下依據在原文的位置（例如「Table 2」「Results 3.2 第二段」「Supplementary Table S3」）。

### q1 係數公開：最終 signature 每一個基因都有數值係數可查
- 1：每個基因的係數以數字列在正文公式、表格、或補充資料中。
- 1：圖上直接印出數字（例如長條圖旁標了係數值）。
- 0：只有圖（例如 LASSO 係數長條圖）但沒有印出數字。
- 0：只有公式形式（「risk score = Σ coef × expression」）而沒有給數字。
- 0：只列基因、沒有係數；或只給部分基因的係數。
- 0：給的是單變項 HR，而不是最終模型的係數。

### q2 表現值說明：說明計算 risk score 時所用表現值的型態或轉換
- 1：寫明型態或轉換，例如 FPKM、TPM、log2(x + 1)、normalized counts、z-score、RMA 標準化後的晶片值。
- 1：寫明「以 TPM 並 log2 轉換後計算」這類完整說明。
- 0：只寫「從 TCGA 下載 RNA-seq 資料」而沒有說型態。
- 0：只寫差異表現分析用 counts（edgeR、DESeq2），但沒有說 risk score 用什麼值。

### q3 切點事先定義：高低風險分組的切點不是由資料找「最佳值」
- 1：用中位數、平均值、或訓練世代的切點原封不動套到驗證世代。
- 1：只把分數當連續變項使用、沒有分組。
- 0：用 X-tile、survminer surv_cutpoint、maxstat、Youden index 等找最佳切點。
- 1：每個世代各自用中位數或平均值分組（這是事先定好的規則）。
- 0：在每個驗證世代各自重新找「最佳」切點。
- 0：文中切點說法互相矛盾（例如方法寫最佳切點、結果寫中位數），無法確認。

### q4 外部驗證：至少一個不是 TCGA 的世代，套用 risk score 並做存活分析
- 1：GEO、ArrayExpress、IMvigor210 等公開世代，或院內世代，有做存活分析（KM、Cox、AUC 任一）。
- 0：只有 TCGA 內部切分（訓練與測試）、或 TCGA 全體。
- 0：外部世代只用來看基因表現或免疫浸潤，沒有做存活分析。

### q5 多變項分析：risk score 與至少一個臨床變項一起放進 Cox 多變項模型
- 1：多變項 Cox 同時納入 risk score 與年齡、性別、分期、grade 等至少一個臨床變項，並報告結果（表或圖皆可）。
- 0：只有單變項 Cox。
- 0：只有 nomogram 而沒有報告多變項 Cox 的 risk score 結果。

### q6 程式碼公開：分析程式碼或流程可以公開取得
- 1：提供 GitHub 等程式碼連結，或補充資料附有程式碼檔。
- 0：「資料或程式碼可向作者索取」。
- 0：只寫用了哪些 R 套件，沒有提供程式碼。

### q7 ICI 世代測試：在實際接受免疫檢查點抑制劑治療的病人世代測試過 risk score
- 1：IMvigor210、GSE176307、或其他 ICI 治療世代（任何癌別），比較反應或存活。
- 0：只用 TIDE、IPS、TCIA 等演算法預測免疫治療反應，沒有真正接受 ICI 的世代。
- 0：只比較 PD-L1 等檢查點基因的表現量。

## 四、評分表欄位

評分者 2 使用 `signatures/quality_rating_sheet_user_20260929.xlsx`：
每篇一列，欄位為 PMID、第一作者、年份、題目、DOI、全文位置、q1 到 q7（0/1）、各項依據位置、備註、評分日期。
評分者 3 的輸出為 JSON（每篇每項 0/1 與依據），存 `signatures/quality_rating_codex_20260929.csv`，原始回覆與事件紀錄存 `logs/`。

## 五、分析（Step 8，依設計 v2.1）
- 只納入完整係數層；q1（係數公開）與計分方式相關，不進相關分析，只描述。
- 主分析：最終品質總分（q2 到 q7）與重現世代數的 Spearman rho，H4 門檻 0.35；次要為各項單變項；探索性 Firth logistic（至多三個共變項：發表年、基因數、訓練樣本數）。
```

Codex CLI prompt (`scripts/08c_codex_quality_prompt.md`), run as `codex exec -s read-only --json` with the paper texts on standard input (`scripts/08c_codex_quality_run.sh`):

```text
你是期刊論文報告品質的獨立評分者。標準輸入（stdin）是 5 篇膀胱癌預後 gene signature 論文的全文文字（每篇以「##### 論文 PMID」開頭，含正文、自 XML 擷取的公式與表格、補充資料文字）。

規則：
- 只根據 stdin 提供的論文內容判斷。不要讀取、搜尋或開啟任何其他檔案或網路資源，也不要執行任何指令。
- 每篇評 7 項，每項 1 或 0；有疑問填 0，並在 reason 寫原因。
- 每項都要在 evidence 寫依據位置（例如「Table 2」「Results 3.2」「Supplementary Table S3」「Methods: Data collection」），填 0 時寫你找過的地方或「未見」。

七項判定規則：
q1 係數公開：最終 signature 每一個基因都有數值係數可查。1＝每個基因的係數以數字列在正文公式、表格、補充資料，或圖上直接印出數字。0＝只有係數長條圖沒印數字；只有公式形式（Σ coef × expression）沒有數字；只列基因；只給部分基因；給的是單變項 HR 而非最終模型係數。
q2 表現值說明：說明計算 risk score 所用表現值的型態或轉換。1＝寫明 FPKM、TPM、log2(x+1)、normalized counts、z-score、RMA 等。0＝只寫從 TCGA 下載 RNA-seq；只說差異分析用 counts 但沒說 risk score 用什麼值。
q3 切點事先定義：高低風險分組切點不是由資料找最佳值。1＝中位數、平均值，或訓練世代切點原封不動套到驗證世代；每個世代各自用中位數也算 1；只當連續變項用也算 1。0＝X-tile、surv_cutpoint、maxstat、Youden 等最佳切點；各驗證世代各自找最佳切點；方法與結果的切點說法矛盾。
q4 外部驗證：至少一個非 TCGA 世代（GEO、ArrayExpress、IMvigor210、院內世代）套用 risk score 並做存活分析（KM、Cox、AUC 任一）。0＝只有 TCGA 內部切分或 TCGA 全體；外部世代只看表現量或免疫浸潤、沒做存活分析。
q5 多變項分析：多變項 Cox 同時納入 risk score 與至少一個臨床變項（年齡、性別、分期、grade 等）並報告結果。0＝只有單變項；只有 nomogram 沒報告多變項 Cox 的 risk score 結果。
q6 程式碼公開：GitHub 等程式碼連結，或補充資料附程式碼檔（例如壓縮檔內含 .R 檔）。0＝可向作者索取；只寫用了哪些 R 套件。
q7 ICI 世代測試：在真正接受免疫檢查點抑制劑治療的世代（IMvigor210、GSE176307 或其他癌別的 ICI 世代）比較反應或存活。0＝只用 TIDE、IPS、TCIA 等演算法預測；只比較 PD-L1 等基因表現量。

輸出：只輸出一個 JSON 陣列，不要任何其他文字或 markdown 框線。每篇一個物件，格式：
{"pmid": "數字字串", "q1": 0或1, "q1_evidence": "...", "q2": ..., "q2_evidence": "...", "q3": ..., "q3_evidence": "...", "q4": ..., "q4_evidence": "...", "q5": ..., "q5_evidence": "...", "q6": ..., "q6_evidence": "...", "q7": ..., "q7_evidence": "...", "reason": "有疑問的項目與原因，沒有就空字串"}
```

### C3. All subagent task prompts

31 prompts issued to Claude subagents in the project, in chronological order (exported from the session logs by `scripts/14_export_ai_prompts.py`). "inherit" means the subagent used the main-session model.

#### C3.1. Extract signatures batch 1

Timestamp (UTC): 2026-09-20T08:23:51.636Z; requested model: inherit; main-session model: claude-fable-5-1.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文全文抽出基因、係數與建模細節，寫成 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。

你負責的論文（PMID | 第一作者 | 年 | category）：
38910160 | Wu J | 2024 | immune_checkpoint_gene_signature
39160525 | Chen D | 2024 | immune_checkpoint_gene_signature
34266411 | Fu Y | 2021 | immune_gene_pair
34354750 | Xiong H | 2021 | immune_gene_pair
35223828 | Yi R | 2022 | immune_gene_set_score
39430822 | Zhou X | 2024 | immune_gene_set_score
32117435 | Qiu H | 2020 | immune_gene_signature
32841548 | Wang Y | 2020 | immune_gene_signature
32884943 | Jiang Y | 2020 | immune_gene_signature
33209669 | Xing Q | 2020 | immune_gene_signature
33456631 | Shen C | 2020 | immune_gene_signature
33465047 | Jin K | 2021 | immune_gene_signature
33711453 | Lv Z | 2021 | immune_gene_signature

每篇的資料來源：
- 全文 markdown：literature/fulltext_md/<pmid>.md（含表格與圖說）
- 補充材料：literature/fulltext_supp/<pmid>/（xlsx、docx、pdf、csv；用 python 的 openpyxl、python-docx、pypdf 讀，皆已安裝）
- 開放取用 PDF：literature/fulltext_pdf/<pmid>.pdf（若有）
- 三者都沒有的（例如 33711453 無全文），用 literature/pubmed_records_raw.csv 的摘要填能填的欄位，extraction_status 填 missing_fulltext，基因檔仍要建（摘要有列基因就抄，沒有就只寫標題列）。

每篇要產出：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。FirstAuthor 用姓氏（如 Wang），Year 四位數。
2. 索引列寫到 signatures/index_parts/<pmid>.csv（一篇一檔，含標題列），欄位順序依規範第二節。不要動 signatures/signature_index.csv。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文表格 > 補充表 > 圖上讀值（note 註明）> 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型。
- 基因對模型：gene_symbol 與 gene_symbol_2 各一個基因；基因集模型：一列一基因，coefficient 填 NA，加欄 gene_set_name。
- 報告品質七項 q1 到 q7 依規範定義填 0/1，判斷依據簡短寫在 notes。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python 寫 csv（csv 模組），避免手打逗號錯誤。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處 | 需要人工看的問題」。不要在回報裡貼整個 csv。
```

#### C3.2. Extract signatures batch 2

Timestamp (UTC): 2026-09-20T08:24:03.581Z; requested model: inherit; main-session model: claude-fable-5-1.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文全文抽出基因、係數與建模細節，寫成 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。

你負責的論文（PMID | 第一作者 | 年 | category）：
33747201 | Deng Y | 2021 | immune_gene_signature
33816497 | Li P | 2021 | immune_gene_signature
34512722 | Dong B | 2021 | immune_gene_signature
35169299 | Wang Z | 2022 | immune_gene_signature
35725413 | Jiang L | 2022 | immune_gene_signature
35958586 | Zhang Z | 2022 | immune_gene_signature
36030212 | Xing P | 2022 | immune_gene_signature
36267410 | Zou Y | 2022 | immune_gene_signature
36335813 | Cheng J | 2022 | immune_gene_signature
36421685 | Zhang J | 2022 | immune_gene_signature
36902678 | Wang Z | 2023 | immune_gene_signature
37301098 | Xu PH | 2023 | immune_gene_signature
38073378 | Liu Y | 2023 | immune_gene_signature

每篇的資料來源：
- 全文 markdown：literature/fulltext_md/<pmid>.md（含表格與圖說）
- 補充材料：literature/fulltext_supp/<pmid>/（xlsx、docx、pdf、csv；用 python 的 openpyxl、python-docx、pypdf 讀，皆已安裝）
- 開放取用 PDF：literature/fulltext_pdf/<pmid>.pdf（若有）
- 三者都沒有的（35169299、36335813、37301098、38073378 目前無全文），用 literature/pubmed_records_raw.csv 的摘要填能填的欄位，extraction_status 填 missing_fulltext，基因檔仍要建（摘要有列基因就抄，沒有就只寫標題列）。

每篇要產出：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。FirstAuthor 用姓氏（如 Wang），Year 四位數。
2. 索引列寫到 signatures/index_parts/<pmid>.csv（一篇一檔，含標題列），欄位順序依規範第二節。不要動 signatures/signature_index.csv。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文表格 > 補充表 > 圖上讀值（note 註明）> 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型。
- 基因對模型：gene_symbol 與 gene_symbol_2 各一個基因；基因集模型：一列一基因，coefficient 填 NA，加欄 gene_set_name。
- 報告品質七項 q1 到 q7 依規範定義填 0/1，判斷依據簡短寫在 notes。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python 寫 csv（csv 模組），避免手打逗號錯誤。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處 | 需要人工看的問題」。不要在回報裡貼整個 csv。
```

#### C3.3. Extract signatures batch 3

Timestamp (UTC): 2026-09-20T08:24:16.380Z; requested model: inherit; main-session model: claude-fable-5-1.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文全文抽出基因、係數與建模細節，寫成 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。

你負責的論文（PMID | 第一作者 | 年 | category）：
37740848 | Xiaoqin Z | 2024 | immune_gene_signature
39816541 | Guo C | 2024 | immune_gene_signature
40249571 | Luo X | 2025 | immune_gene_signature_ML
35023971 | Yu J | 2022 | immune_hybrid
37954600 | Zhou G | 2023 | immune_hybrid
40057601 | Guo S | 2025 | immune_hybrid
34112144 | Wang Z | 2021 | TME_derived
35299749 | Xu C | 2022 | TME_derived
35646934 | Jiang Y | 2022 | TME_derived
36147509 | Yao Z | 2022 | TME_derived
37965307 | Shen C | 2023 | TME_derived
36527532 | Zhou R | 2022 | immune_cell_related
36973645 | Li C | 2023 | immune_cell_related

每篇的資料來源：
- 全文 markdown：literature/fulltext_md/<pmid>.md（含表格與圖說）
- 補充材料：literature/fulltext_supp/<pmid>/（xlsx、docx、pdf、csv；用 python 的 openpyxl、python-docx、pypdf 讀，皆已安裝）
- 開放取用 PDF：literature/fulltext_pdf/<pmid>.pdf（若有）
- 三者都沒有的（37740848、36527532 目前無全文），用 literature/pubmed_records_raw.csv 的摘要填能填的欄位，extraction_status 填 missing_fulltext，基因檔仍要建（摘要有列基因就抄，沒有就只寫標題列）。

每篇要產出：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。FirstAuthor 用姓氏（如 Wang），Year 四位數。
2. 索引列寫到 signatures/index_parts/<pmid>.csv（一篇一檔，含標題列），欄位順序依規範第二節。不要動 signatures/signature_index.csv。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文表格 > 補充表 > 圖上讀值（note 註明）> 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型（例如 35023971 只抽 6 基因預後模型，不抽 PCA 的 AI-score；40249571 若最終為 RSF+Enet，抽 Enet 係數，沒有就 score_type 填 other 並說明）。
- 基因對模型：gene_symbol 與 gene_symbol_2 各一個基因；基因集模型：一列一基因，coefficient 填 NA，加欄 gene_set_name。
- 報告品質七項 q1 到 q7 依規範定義填 0/1，判斷依據簡短寫在 notes。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python 寫 csv（csv 模組），避免手打逗號錯誤。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處 | 需要人工看的問題」。不要在回報裡貼整個 csv。
```

#### C3.4. Extract signatures batch 1

Timestamp (UTC): 2026-09-20T09:51:07.528Z; requested model: sonnet; main-session model: claude-fable-5-1.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文全文抽出基因、係數與建模細節，寫成 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。
注意：literature/screening_final_20260920.csv 的 doi 欄多數是錯的；索引列的 doi 請用 literature/doi_corrections_20260920.json（pmid → 正確 DOI）查，查不到才用 screening_final 的。

你負責的論文（PMID | 第一作者 | 年 | category）：
38910160 | Wu J | 2024 | immune_checkpoint_gene_signature
39160525 | Chen D | 2024 | immune_checkpoint_gene_signature
34266411 | Fu Y | 2021 | immune_gene_pair
34354750 | Xiong H | 2021 | immune_gene_pair
35223828 | Yi R | 2022 | immune_gene_set_score
39430822 | Zhou X | 2024 | immune_gene_set_score
32117435 | Qiu H | 2020 | immune_gene_signature
32841548 | Wang Y | 2020 | immune_gene_signature
32884943 | Jiang Y | 2020 | immune_gene_signature
33209669 | Xing Q | 2020 | immune_gene_signature
33456631 | Shen C | 2020 | immune_gene_signature
33465047 | Jin K | 2021 | immune_gene_signature
33711453 | Lv Z | 2021 | immune_gene_signature

每篇的資料來源：
- 全文 markdown：literature/fulltext_md/<pmid>.md（含表格與圖說）
- 補充材料：literature/fulltext_supp/<pmid>/（xlsx、docx、pdf、csv；用 python 的 openpyxl、python-docx、pypdf 讀，皆已安裝）
- 開放取用 PDF：literature/fulltext_pdf/<pmid>.pdf（若有）
- 不要上網抓其他來源，不要下載圖片。三者都沒有的（例如 33711453 無全文），用 literature/pubmed_records_raw.csv 的摘要填能填的欄位，extraction_status 填 missing_fulltext，基因檔仍要建（摘要有列基因就抄，沒有就只寫標題列）。
- 係數只在圖上而全文 markdown 沒有數值時，不要嘗試讀圖，coefficient 填 NR、coef_source 填圖號、extraction_status 填 partial_no_coef，note 寫「係數僅見於圖 X」。

每篇要產出：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。FirstAuthor 用姓氏（如 Wang），Year 四位數。
2. 索引列寫到 signatures/index_parts/<pmid>.csv（一篇一檔，含標題列），欄位順序依規範第二節。不要動 signatures/signature_index.csv。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文表格 > 補充表 > 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型。
- 基因對模型：gene_symbol 與 gene_symbol_2 各一個基因；基因集模型：一列一基因，coefficient 填 NA，加欄 gene_set_name。
- 報告品質七項 q1 到 q7 依規範定義填 0/1，判斷依據簡短寫在 notes。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python 寫 csv（csv 模組），避免手打逗號錯誤。
- 每完成一篇就立刻寫檔，不要累積到最後才寫。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處 | 需要人工看的問題」。不要在回報裡貼整個 csv。
```

#### C3.5. Extract signatures batch 2

Timestamp (UTC): 2026-09-20T09:51:21.464Z; requested model: sonnet; main-session model: claude-fable-5-1.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文全文抽出基因、係數與建模細節，寫成 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。
注意：literature/screening_final_20260920.csv 的 doi 欄多數是錯的；索引列的 doi 請用 literature/doi_corrections_20260920.json（pmid → 正確 DOI）查，查不到才用 screening_final 的。

你負責的論文（PMID | 第一作者 | 年 | category）：
33747201 | Deng Y | 2021 | immune_gene_signature
33816497 | Li P | 2021 | immune_gene_signature
34512722 | Dong B | 2021 | immune_gene_signature
35169299 | Wang Z | 2022 | immune_gene_signature
35725413 | Jiang L | 2022 | immune_gene_signature
35958586 | Zhang Z | 2022 | immune_gene_signature
36030212 | Xing P | 2022 | immune_gene_signature
36267410 | Zou Y | 2022 | immune_gene_signature
36335813 | Cheng J | 2022 | immune_gene_signature
36421685 | Zhang J | 2022 | immune_gene_signature
36902678 | Wang Z | 2023 | immune_gene_signature
37301098 | Xu PH | 2023 | immune_gene_signature
38073378 | Liu Y | 2023 | immune_gene_signature

每篇的資料來源：
- 全文 markdown：literature/fulltext_md/<pmid>.md（含表格與圖說）
- 補充材料：literature/fulltext_supp/<pmid>/（xlsx、docx、pdf、csv；用 python 的 openpyxl、python-docx、pypdf 讀，皆已安裝）
- 開放取用 PDF：literature/fulltext_pdf/<pmid>.pdf（若有）
- 不要上網抓其他來源，不要下載圖片。三者都沒有的（35169299、36335813、37301098、38073378 目前無全文），用 literature/pubmed_records_raw.csv 的摘要填能填的欄位，extraction_status 填 missing_fulltext，基因檔仍要建（摘要有列基因就抄，沒有就只寫標題列）。
- 係數只在圖上而全文 markdown 沒有數值時，不要嘗試讀圖，coefficient 填 NR、coef_source 填圖號、extraction_status 填 partial_no_coef，note 寫「係數僅見於圖 X」。

每篇要產出：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。FirstAuthor 用姓氏（如 Wang），Year 四位數。
2. 索引列寫到 signatures/index_parts/<pmid>.csv（一篇一檔，含標題列），欄位順序依規範第二節。不要動 signatures/signature_index.csv。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文表格 > 補充表 > 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型。
- 基因對模型：gene_symbol 與 gene_symbol_2 各一個基因；基因集模型：一列一基因，coefficient 填 NA，加欄 gene_set_name。
- 報告品質七項 q1 到 q7 依規範定義填 0/1，判斷依據簡短寫在 notes。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python 寫 csv（csv 模組），避免手打逗號錯誤。
- 每完成一篇就立刻寫檔，不要累積到最後才寫。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處 | 需要人工看的問題」。不要在回報裡貼整個 csv。
```

#### C3.6. Extract signatures batch 3

Timestamp (UTC): 2026-09-20T09:51:36.095Z; requested model: sonnet; main-session model: claude-fable-5-1.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文全文抽出基因、係數與建模細節，寫成 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。
注意：literature/screening_final_20260920.csv 的 doi 欄多數是錯的；索引列的 doi 請用 literature/doi_corrections_20260920.json（pmid → 正確 DOI）查，查不到才用 screening_final 的。

你負責的論文（PMID | 第一作者 | 年 | category）：
37740848 | Xiaoqin Z | 2024 | immune_gene_signature
39816541 | Guo C | 2024 | immune_gene_signature
40249571 | Luo X | 2025 | immune_gene_signature_ML
35023971 | Yu J | 2022 | immune_hybrid
37954600 | Zhou G | 2023 | immune_hybrid
40057601 | Guo S | 2025 | immune_hybrid
34112144 | Wang Z | 2021 | TME_derived
35299749 | Xu C | 2022 | TME_derived
35646934 | Jiang Y | 2022 | TME_derived
36147509 | Yao Z | 2022 | TME_derived
37965307 | Shen C | 2023 | TME_derived
36527532 | Zhou R | 2022 | immune_cell_related
36973645 | Li C | 2023 | immune_cell_related

每篇的資料來源：
- 全文 markdown：literature/fulltext_md/<pmid>.md（含表格與圖說）
- 補充材料：literature/fulltext_supp/<pmid>/（xlsx、docx、pdf、csv；用 python 的 openpyxl、python-docx、pypdf 讀，皆已安裝）
- 開放取用 PDF：literature/fulltext_pdf/<pmid>.pdf（若有）
- 不要上網抓其他來源，不要下載圖片。三者都沒有的（37740848、36527532 目前無全文），用 literature/pubmed_records_raw.csv 的摘要填能填的欄位，extraction_status 填 missing_fulltext，基因檔仍要建（摘要有列基因就抄，沒有就只寫標題列）。
- 係數只在圖上而全文 markdown 沒有數值時，不要嘗試讀圖，coefficient 填 NR、coef_source 填圖號、extraction_status 填 partial_no_coef，note 寫「係數僅見於圖 X」。

每篇要產出：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。FirstAuthor 用姓氏（如 Wang），Year 四位數。
2. 索引列寫到 signatures/index_parts/<pmid>.csv（一篇一檔，含標題列），欄位順序依規範第二節。不要動 signatures/signature_index.csv。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文表格 > 補充表 > 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型（35023971 只抽 6 基因預後模型，不抽 PCA 的 AI-score；40249571 若最終為 RSF+Enet，抽 Enet 係數，沒有就 score_type 填 other 並說明）。
- 基因對模型：gene_symbol 與 gene_symbol_2 各一個基因；基因集模型：一列一基因，coefficient 填 NA，加欄 gene_set_name。
- 報告品質七項 q1 到 q7 依規範定義填 0/1，判斷依據簡短寫在 notes。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python 寫 csv（csv 模組），避免手打逗號錯誤。
- 每完成一篇就立刻寫檔，不要累積到最後才寫。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處 | 需要人工看的問題」。不要在回報裡貼整個 csv。
```

#### C3.7. Extract signatures batch 4

Timestamp (UTC): 2026-09-20T09:51:52.842Z; requested model: sonnet; main-session model: claude-fable-5-1.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文全文抽出基因、係數與建模細節，寫成 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。
注意：literature/screening_final_20260920.csv 的 doi 欄多數是錯的；索引列的 doi 請用 literature/doi_corrections_20260920.json（pmid → 正確 DOI）查，查不到才用 screening_final 的。

你負責的論文（PMID | 第一作者 | 年 | category）：
37244876 | Shi X | 2023 | immune_cell_related（有 literature/fulltext_pdf/37244876.pdf，用 pypdf 讀）
37423913 | Jiang Q | 2023 | immune_cell_related（無全文）
37578544 | Lin F | 2023 | immune_cell_related（無全文）
38789872 | Yan T | 2024 | immune_cell_related（無全文）
40662745 | Guan L | 2025 | immune_cell_related（無全文）
41337795 | Huang Y | 2026 | immune_cell_related（無全文）
37063886 | Chen H | 2023 | immune_cell_related_ML
33937319 | Zhang LH | 2021 | immune_gene_pair
34899849 | Zheng X | 2021 | immune_gene_pair
35280438 | Zhou R | 2022 | immune_gene_pair
37379131 | Zhou R | 2023 | immune_gene_pair
38848880 | Zhou R | 2024 | immune_gene_pair（無全文）
32096345 | Jiang W | 2020 | immune_gene_signature

每篇的資料來源：
- 全文 markdown：literature/fulltext_md/<pmid>.md（含表格與圖說）
- 補充材料：literature/fulltext_supp/<pmid>/（xlsx、docx、pdf、csv；用 python 的 openpyxl、python-docx、pypdf 讀，皆已安裝）
- 開放取用 PDF：literature/fulltext_pdf/<pmid>.pdf（若有）
- 不要上網抓其他來源，不要下載圖片。三者都沒有的，用 literature/pubmed_records_raw.csv 的摘要填能填的欄位，extraction_status 填 missing_fulltext，基因檔仍要建（摘要有列基因就抄，沒有就只寫標題列）。
- 係數只在圖上而全文 markdown 沒有數值時，不要嘗試讀圖，coefficient 填 NR、coef_source 填圖號、extraction_status 填 partial_no_coef，note 寫「係數僅見於圖 X」。

每篇要產出：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。FirstAuthor 用姓氏（如 Zhou），Year 四位數。
2. 索引列寫到 signatures/index_parts/<pmid>.csv（一篇一檔，含標題列），欄位順序依規範第二節。不要動 signatures/signature_index.csv。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文表格 > 補充表 > 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型。
- 基因對模型（33937319、34899849、35280438、37379131、38848880）：一列一對，gene_symbol 與 gene_symbol_2 各一個基因，coefficient 為該對係數，索引 score_type 填 gene_pair，risk_score_formula 寫比較規則（哪個大記 1）。37063886 為 101 種機器學習組合，若最終模型有線性係數就抽，沒有就 score_type 填 other 並說明。
- 基因集模型：一列一基因，coefficient 填 NA，加欄 gene_set_name。
- 報告品質七項 q1 到 q7 依規範定義填 0/1，判斷依據簡短寫在 notes。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python 寫 csv（csv 模組），避免手打逗號錯誤。
- 每完成一篇就立刻寫檔，不要累積到最後才寫。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處 | 需要人工看的問題」。不要在回報裡貼整個 csv。
```

#### C3.8. Extract signatures batch 5

Timestamp (UTC): 2026-09-20T09:52:06.795Z; requested model: sonnet; main-session model: claude-fable-5-1.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文全文抽出基因、係數與建模細節，寫成 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。
注意：literature/screening_final_20260920.csv 的 doi 欄多數是錯的；索引列的 doi 請用 literature/doi_corrections_20260920.json（pmid → 正確 DOI）查，查不到才用 screening_final 的。

你負責的論文（PMID | 第一作者 | 年 | category）：
32570217 | Liu L | 2020 | immune_gene_signature
32763782 | Tang Y | 2020 | immune_gene_signature（無全文，摘要有 10 個基因）
33048468 | Luo Y | 2020 | immune_gene_signature
33323544 | Li H | 2020 | immune_gene_signature
33391264 | Wu X | 2020 | immune_gene_signature
34530089 | Zhang Y | 2022 | immune_gene_signature（無全文）
35251120 | Wang C | 2022 | immune_gene_signature
36685901 | Deng H | 2022 | immune_gene_signature
36978709 | Liu S | 2023 | immune_gene_signature
38229504 | Yin G | 2023 | immune_gene_signature（中文期刊，全文 markdown 可能含中文）
35309900 | Zheng H | 2022 | inflammatory_response
38216619 | Wang Y | 2024 | inflammatory_response

每篇的資料來源：
- 全文 markdown：literature/fulltext_md/<pmid>.md（含表格與圖說）
- 補充材料：literature/fulltext_supp/<pmid>/（xlsx、docx、pdf、csv；用 python 的 openpyxl、python-docx、pypdf 讀，皆已安裝）
- 開放取用 PDF：literature/fulltext_pdf/<pmid>.pdf（若有）
- 不要上網抓其他來源，不要下載圖片。三者都沒有的，用 literature/pubmed_records_raw.csv 的摘要填能填的欄位，extraction_status 填 missing_fulltext，基因檔仍要建（摘要有列基因就抄，沒有就只寫標題列）。
- 係數只在圖上而全文 markdown 沒有數值時，不要嘗試讀圖，coefficient 填 NR、coef_source 填圖號、extraction_status 填 partial_no_coef，note 寫「係數僅見於圖 X」。

每篇要產出：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。FirstAuthor 用姓氏（如 Liu），Year 四位數。
2. 索引列寫到 signatures/index_parts/<pmid>.csv（一篇一檔，含標題列），欄位順序依規範第二節。不要動 signatures/signature_index.csv。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文表格 > 補充表 > 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型。
- 基因對模型：gene_symbol 與 gene_symbol_2 各一個基因；基因集模型：一列一基因，coefficient 填 NA，加欄 gene_set_name。
- 報告品質七項 q1 到 q7 依規範定義填 0/1，判斷依據簡短寫在 notes。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python 寫 csv（csv 模組），避免手打逗號錯誤。
- 每完成一篇就立刻寫檔，不要累積到最後才寫。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處 | 需要人工看的問題」。不要在回報裡貼整個 csv。
```

#### C3.9. Read coefficients from figures

Timestamp (UTC): 2026-09-20T10:04:19.836Z; requested model: sonnet; main-session model: claude-fable-5-1.

```text
任務：七篇膀胱癌 signature 論文的係數或基因清單只在圖上，請下載圖片、用視覺讀取，補進既有的 csv。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
規範：signatures/抽取規範_v1_20260920.md。

論文與要讀的圖（PMID | PMCID | 基因檔 | 目標）：
1. 35299749 | 見 literature/fulltext_index_20260920.csv 的 pmcid 欄 | signatures/35299749_Xu_2022.csv | risk score 公式為圖片；找出公式圖（Methods/Results 提到 formula 的 figure），讀 8 個基因的係數與正負。
2. 38910160 | 同上 | signatures/38910160_Wu_2024.csv | Fig 6H 的 9 基因 multiCox 係數 bar plot；讀出 9 個基因名與係數（含正負），補上目前缺的 4 個基因列。
3. 32117435 | 同上 | signatures/32117435_Qiu_2020.csv | Fig 3A/3B 的 LASSO 係數；讀 7 基因的係數與正負。
4. 36685901 | 同上 | signatures/36685901_Deng_2022.csv | Figure 2C 的 3 基因係數。
5. 36978709 | 同上 | signatures/36978709_Liu_2023.csv | 公式圖片；讀 5 基因係數與正負。
6. 35023971 | 同上 | signatures/35023971_Yu_2022.csv | Figure 8A 的 6 基因 Cox 模型係數（或 HR）。
7. 37063886 | 同上 | signatures/37063886_Chen_2023.csv | Figure 2B 的最終 14 基因名稱（只要基因名，係數本來就沒有）。

圖片取得方式：
- 先在 literature/fulltext/<pmid>.xml 找 <fig> 元素的 label 與 <graphic xlink:href="...">，取 href（不含副檔名或含 .jpg）。
- 下載網址：https://www.ncbi.nlm.nih.gov/pmc/articles/<PMCID>/bin/<href>.jpg（若 404 試 https://europepmc.org/articles/<PMCID>/bin/<href>.jpg）。用 python urllib 下載到 literature/fulltext_fig/<pmid>/<href>.jpg，加 User-Agent。
- 用 Read 工具開圖片看。太小看不清就用 PIL 裁切放大目標 panel 再看。

寫入規則：
- 讀到的係數填 coefficient，coef_source 填「Figure X (圖上讀值)」，note 寫「圖上讀值，約值」。bar plot 沒標數字只能估的，估到小數第二位並 note 標「估讀」；只能判斷正負的，coefficient 填 NR，direction 填 risk/protective，note 寫「僅能判斷方向」。
- 不要改動其他既有欄位；新增基因列時 pmid、gene_symbol_reported、gene_symbol 都要填。
- 同步更新 signatures/index_parts/<pmid>.csv 的 genes_with_coefficients、extraction_status（有讀到係數改 partial_figure_read；只有方向仍為 partial_no_coef）、extraction_source（加 "figure: <href>"）、notes。
- 用 Python csv 模組寫檔，UTF-8 無 BOM。
- 如果圖片下載失敗或根本看不清，該篇維持原樣並在回報說明。

回報：每篇一行「pmid | 圖檔 | 讀到幾個係數 | 幾個只有方向 | 問題」。
```

#### C3.10. Re-extract 7 papers from PDFs

Timestamp (UTC): 2026-09-22T10:01:06.863Z; requested model: sonnet; main-session model: claude-opus-5.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文的 PDF 全文抽出基因、係數與建模細節，覆寫既有的 csv。這 7 篇先前只用摘要抽過，現在有 PDF 了。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。

你負責的論文（PMID | 第一作者 | 年 | category | 既有基因檔）：
32763782 | Tang Y | 2020 | immune_gene_signature | signatures/32763782_Tang_2020.csv
33711453 | Lv Z | 2021 | immune_gene_signature | signatures/33711453_Lv_2021.csv
34530089 | Zhang Y | 2022 | immune_gene_signature | signatures/34530089_Zhang_2022.csv
36335813 | Cheng J | 2022 | immune_gene_signature | signatures/36335813_Cheng_2022.csv
37301098 | Xu PH | 2023 | immune_gene_signature | signatures/37301098_Xu_2023.csv
37740848 | Xiaoqin Z | 2024 | immune_gene_signature | signatures/37740848_Xiaoqin_2024.csv
38073378 | Liu Y | 2023 | immune_gene_signature | signatures/38073378_Liu_2023.csv

資料來源（優先順序）：
1. PDF 純文字：literature/fulltext_pdf_txt/<pmid>.txt（已用 pypdf 抽好，含頁碼標記）。先讀這個。
2. 表格若在純文字裡排版亂掉，用 pypdf 重新讀該頁，或用 pdfplumber（若未安裝：pip install pdfplumber）的 extract_tables 讀該頁表格。
3. 原 PDF：literature/fulltext_pdf/<pmid>.pdf。
4. 不要上網抓其他來源，不要讀圖。係數只在圖上時 coefficient 填 NR、coef_source 填圖號、extraction_status 填 partial_no_coef。

每篇要產出（覆寫既有檔）：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。檔名用既有的。
2. signatures/index_parts/<pmid>.csv：覆寫，欄位順序依規範第二節。先讀既有的那一列，保留 signature_id、pmid、first_author、year、journal、doi、category 不變，其他欄位依 PDF 重填。extraction_status 依規範填（complete / partial_no_coef），extraction_source 填 "pdf"。q1 到 q7 依規範重新判定。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文公式或表格 > 補充表（PDF 內若附）> 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型。37740848 含 1 個 lncRNA（NR2F1-AS1），照抄並 note 標 non-coding。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python csv 模組寫檔。每完成一篇就立刻寫檔。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處（頁碼與表號） | 需要人工看的問題」。不要貼整個 csv。
```

#### C3.11. Re-extract 6 papers from PDFs

Timestamp (UTC): 2026-09-22T10:01:20.369Z; requested model: sonnet; main-session model: claude-opus-5.

```text
你是文獻資料抽取員。任務：從膀胱癌預後 gene signature 論文的 PDF 全文抽出基因、係數與建模細節，覆寫既有的 csv。這 6 篇先前只用摘要抽過，現在有 PDF 了。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
先完整讀規範：signatures/抽取規範_v1_20260920.md（欄位定義與規則，務必遵守）。
基因符號對照表：data/processed/gene_universe.csv（第一欄 gene_symbol）。

你負責的論文（PMID | 第一作者 | 年 | category | 既有基因檔）：
36527532 | Zhou R | 2022 | immune_cell_related | signatures/36527532_Zhou_2022.csv
37423913 | Jiang Q | 2023 | immune_cell_related | signatures/37423913_Jiang_2023.csv
37578544 | Lin F | 2023 | immune_cell_related | signatures/37578544_Lin_2023.csv
38789872 | Yan T | 2024 | immune_cell_related | signatures/38789872_Yan_2024.csv
41337795 | Huang Y | 2026 | immune_cell_related | signatures/41337795_Huang_2026.csv
38848880 | Zhou R | 2024 | immune_gene_pair | signatures/38848880_Zhou_2024.csv

資料來源（優先順序）：
1. PDF 純文字：literature/fulltext_pdf_txt/<pmid>.txt（已用 pypdf 抽好，含頁碼標記）。先讀這個。
2. 表格若在純文字裡排版亂掉，用 pypdf 重新讀該頁，或用 pdfplumber（若未安裝：pip install pdfplumber）的 extract_tables 讀該頁表格。
3. 原 PDF：literature/fulltext_pdf/<pmid>.pdf。
4. 不要上網抓其他來源，不要讀圖。係數只在圖上時 coefficient 填 NR、coef_source 填圖號、extraction_status 填 partial_no_coef。

每篇要產出（覆寫既有檔）：
1. signatures/<PMID>_<FirstAuthor>_<Year>.csv：欄位固定為 pmid,gene_symbol_reported,gene_symbol,gene_symbol_2,coefficient,direction,coef_source,note（UTF-8，無 BOM）。檔名用既有的。
2. signatures/index_parts/<pmid>.csv：覆寫，欄位順序依規範第二節。先讀既有的那一列，保留 signature_id、pmid、first_author、year、journal、doi、category 不變，其他欄位依 PDF 重填。extraction_status 依規範填（complete / partial_no_coef），extraction_source 填 "pdf"。q1 到 q7 依規範重新判定。

抽取原則：
- 只抄原文，不推論。原文沒寫填 NR。
- 係數優先順序：正文公式或表格 > 補充表（PDF 內若附）> 沒有（NR）。
- LASSO 後再做 multiCox 的，以最終模型係數為準。36527532 與 37423913 摘要說 LASSO 加隨機森林篩選後做多變項 Cox，抽最終 Cox 模型的係數。
- 38848880 是基因對模型：一列一對，gene_symbol 與 gene_symbol_2 各一個基因，coefficient 為該對係數，索引 score_type 填 gene_pair，risk_score_formula 寫比較規則（哪個大記 1）。
- 同一篇有多個模型，只抽宣稱為預後 risk score 的主模型。
- 基因符號對不到 gene_universe 時，note 標 not in universe，不要自行改名，除非確定是舊符號。
- 用 Python csv 模組寫檔。每完成一篇就立刻寫檔。

做完後回報：每篇一行「pmid | 狀態 | 基因數 | 有係數數 | 係數出處（頁碼與表號） | 需要人工看的問題」。不要貼整個 csv。
```

#### C3.12. Independent review of study design

Timestamp (UTC): 2026-09-29T06:03:04.459Z; requested model: sonnet; main-session model: claude-fable-5-1.

```text
你是獨立的研究設計審查員。你沒有參與這份設計的撰寫，請以乾淨的眼光審查。

待審文件：C:\專案\PDL1_manuscript\路線C_benchmark_20260919\研究設計與分析方法_v1_20260929.md
（可一併對照白話版：C:\專案\PDL1_manuscript\路線C_benchmark_20260919\研究設計白話版_v1_20260929.md，檢查兩者是否一致）

檢查量表：
1. C:\Users\user\.claude\skills\research-guardian\references\experiment-checklist.md（全部）
2. C:\Users\user\.claude\skills\research-guardian\references\logic-fallacy-chain.md 的 Layer 2（因果推理）與 Layer 3（統計推理）
3. C:\Users\user\.claude\skills\research-guardian\references\issue-schema.md 的輸出格式與反幻覺規則

審查範圍：這是一份「已發表 gene signature 的多世代 benchmark」研究的分析計畫，尚未執行。請針對設計本身找問題，不要重寫設計。

特別要檢查的點：
- 主要分析與次要、探索性分析的區分是否清楚，門檻是否事先定義。
- 可重現性判定（C-index ≥ 0.60 且校正 HR 的 CI 不含 1）與隨機對照（95 百分位）的定義是否合理、是否有隱藏的循環論證或資料洩漏。
- 隨機對照的空分布用「等權重、隨機正負號」而 signature 用原文係數，兩者可比性是否有問題；文件自己有沒有處理這個問題。
- meta-analysis 合併 C-index 的做法（DerSimonian-Laird 加 bootstrap SE）是否合適，有沒有更合適的替代。
- 世代 endpoint 混用（OS、DSS、PFS）與 NMIBC/MIBC 混用的處理是否足夠。
- ICI 世代沒有對照組時的用語是否恰當。
- 多重比較的處理是否一致。
- 樣本量段落的估計是否合理。
- 「訓練世代 TCGA 重算」的角色是否寫清楚，會不會被讀者誤當驗證。
- 有無反模式：cherry-pick 指標、只報正面結果、基線不公平、目標指標不一致。
- 白話版與技術版有無數字或邏輯不一致。

輸出格式：依 issue-schema.md 的標準格式，每個 issue 要有：severity（critical / major / minor）、evidence（引用文件中的原句或段落位置）、why（為什麼是問題）、suggested_fix（具體改法）、confidence（0 到 1）。沒有原文證據的判定不要輸出。最後給整體信心等級（🟢🟡🔴）與一段 5 句以內的總評。用繁體中文。不要貼整份文件回來。
```

#### C3.13. Re-review design v2 quickly

Timestamp (UTC): 2026-09-29T06:20:02.890Z; requested model: sonnet; main-session model: claude-fable-5-1.

```text
你是獨立審查員，做 v2 的複審（QUICK 模式）。你沒有參與撰寫。

文件：
- v2 技術版：C:\專案\PDL1_manuscript\路線C_benchmark_20260919\研究設計與分析方法_v2_20260929.md
- v2 白話版：C:\專案\PDL1_manuscript\路線C_benchmark_20260919\研究設計白話版_v2_20260929.md
- v1 審查的 22 項意見摘要在 v2 技術版第十一節「審查意見處置表」。

任務：只檢查以下七項 v1 審查列為優先的問題，在 v2 是否確實解決，而不是只在處置表上寫「採納」：
EX-001（重現判定以隨機組校準、HR 方向）、EX-002（三種空分布與缺失遮蔽、同組 ID）、EX-003（不折疊、單尾、反向清單）、EX-004（兩版計分）、EX-005（TCGA 忠實度檢查與角色）、EX-006（獨立性旗標進主分析、含 ICI）、EX-007（門檻不引用試跑）。

對每項回答：resolved / partially resolved / not resolved，附 v2 文件中的原句證據（引用段落位置），若 partially 或 not，給一句具體改法。
另外掃描 v2 有沒有新引入的矛盾（例如前後對世代角色、分母、指標的說法不一致；白話版與技術版不一致）。最多列 5 個新問題，每個附證據。
最後給整體信心等級（🟢🟡🔴）與三句以內總評。繁體中文，不要貼整份文件。
```

#### C3.14. Independent review of Step 3 report

Timestamp (UTC): 2026-09-29T12:07:50.246Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
你是獨立審查者（research-guardian 精神：防止幻覺、數字錯誤、過度解讀）。請用繁體中文回覆。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919（膀胱癌免疫 signature 多世代 benchmark）。
待審文件：results/逐步報告_Step3_20260929.md（Step 3 隨機空分布結果報告，給統計能力較弱的博士生看）。
凍結的分析計畫：研究設計與分析方法_v2_20260929.md（重點看 Step 3、Step 4、第八節解讀規則、第十節偏離紀錄最後四列）。
原始結果檔（請用 Python 讀 csv 自行核算，不要只信報告）：
- results/step3_null_summary_20260929.csv 與 results/step3_null_summary_20260929_metapcna.csv（每 signature × cohort × variant × null：obs_uno_c、p05/p50/p95/p975、emp_p、emp_p_bh、obs_gt_p95、primary_null、eligible_main 等）
- results/step3_calibration_20260929*.csv、results/step3_chance_count_20260929*.csv
- results/step3_report_tables_20260929*.csv、results/metapcna_pilot_cohorts_20260929.csv、results/metapcna_pilot_20260929.csv
- 腳本 scripts/03_random_null.R、scripts/03c_step3_summary.R
「主分析合格」= eligible_main == TRUE；主要空分布 = primary_null == TRUE；主版 = variant zscore。

請審查：
1. 數字核對：報告中每一個數字（門檻表、18/133、22 與 11、BH 數、3/52 與名單、各對照表、反向清單、校準 0.15、13.8%、0.8%、0.24/0.006/0.12、meta-PCNA 各數字、合格世代數分布）逐一從 csv 核算，列出不符者。
2. 解讀是否過度：有無因果語言、有無把 Step 4 的判定提前宣稱、H2 的敘述是否符合設計的 H2 定義與分母、「預期約 7 個（5%）」這類比較是否恰當（組合間非獨立）、meta-PCNA「沒有減半」的判讀是否符合第八節規則。
3. 方法實作是否符合凍結計畫 Step 3（型別規則、遮蔽、同組 ID、兩版計分、判定校準）；偏離是否都已登記在第十節。只看腳本邏輯，不必重跑。
4. 對目標讀者是否清楚、有無遺漏重要限制。

輸出格式：先一句總評（可直接採用 / 小修後採用 / 需大修），再逐條列出問題，每條標嚴重度（critical / major / minor）、位置、問題、建議修改文字。不要修改任何檔案。
```

#### C3.15. Independent review of Step 4/4b report

Timestamp (UTC): 2026-09-29T13:20:18.760Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
你是獨立審查者（research-guardian 精神：防止幻覺、數字錯誤、過度解讀）。請用繁體中文回覆。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919（膀胱癌免疫 signature 多世代 benchmark）。
待審文件：results/逐步報告_Step4_Step4b_20260929.md（給統計能力較弱的博士生看）。
凍結的分析計畫：研究設計與分析方法_v2_20260929.md（重點：第一節 H1/H2 與主要結局、Step 4、Step 4b、Step 11 穩健判準、第八節解讀規則、第十節偏離紀錄最後幾列）。
結果檔（請用 Python 讀 csv 自行核算，不要只信報告）：
- results/step4_combo_calls_20260929.csv、step4_signature_calls_20260929.csv、step4_summary_grid_20260929.csv、step4_chance_count_20260929.csv、step4_bh_20260929.csv
- results/step4b_pooled_cox_20260929.csv、step4b_meta_logitC_20260929.csv
- 參考：results/step2_performance_20260929.csv、step3_null_summary_20260929.csv
- 腳本：scripts/04_reproducibility.R、scripts/04b_pooled.R、scripts/lib_step3.R、logs/04_reproducibility_20260929.log、logs/04b_pooled_20260929.log
背景：使用者決定 Jiang_2020_32884943 與 Tang_2020_32763782 為同一 signature，主分析只保留 Tang（旗標取聯集）。

請審查：
1. 數字核對：報告中每個數字逐一由 csv 核算，列出不符者。
2. 規則實作是否符合凍結計畫 Step 4 與 4b（組合與 signature 層級定義、偶然校準、BH、stratified Cox 的層與共變項、pooled 空分布、REML+HKSJ、k=2 處理、事件 < 20 排除）；偏離是否已登記。
3. 解讀是否過度：H1「穩健」的判定是否符合 Step 11 的穩健判準（注意 Step 11 的敏感度清單比本步驟格子多，現在宣稱穩健是否過早）；「多於偶然」的敘述是否恰當；7 個候選清單的措辭；UROMOL 的解讀；有無因果語言。
4. 對目標讀者是否清楚、有無遺漏重要限制（例如 H2 的正式判定是否應在此報告寫出）。

輸出格式：先一句總評（可直接採用／小修後採用／需大修），再逐條列出問題，每條標嚴重度（critical／major／minor）、位置、問題、建議修改文字。不要修改任何檔案。
```

#### C3.16. Independent review of Step 5 report

Timestamp (UTC): 2026-09-29T13:41:33.771Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
你是獨立審查者（research-guardian 精神：防止幻覺、數字錯誤、過度解讀）。請用繁體中文回覆。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919（膀胱癌免疫 signature 多世代 benchmark）。
待審文件：results/逐步報告_Step5_20260929.md（Step 5 ICI 族群內關聯，給統計能力較弱的博士生看）。
凍結的分析計畫：研究設計與分析方法_v2_20260929.md（重點：第一節 H3、Step 5、第七節多重性與效力、第八節解讀規則、第十節偏離紀錄）。
結果檔（請用 Python 讀 csv 自行核算，不要只信報告）：results/step5_ici_20260929.csv（欄 main 為主要結果集合；variant、cohort、independence、tier、auc/auc_lo/auc_hi/auc_p/auc_p_bh、dauc_vs_teff/dauc_lo/dauc_hi、cor_teff、os_hr 等）、step5_teff_benchmark_20260929.csv、step5_drug_strata_20260929.csv、step5_summary_20260929.csv；腳本 scripts/05_ici.R；log logs/05_ici_20260929.log；參考 signatures/cohort_overlap_flags_20260929.csv、results/signature_scope_20260929.csv。
背景：重複 signature Jiang_2020_32884943 與 Tang_2020_32763782 依使用者決定只保留 Tang。

請審查：
1. 數字核對：報告中每個數字逐一由 csv 核算（含「原文用過 IMvigor210 32 個」「GSE176307 5 個」、H3 分母 24 與 26、各計數、藥物分層），列出不符者。
2. 實作是否符合凍結計畫 Step 5（反應定義、DeLong、配對比較、OS 校正變項、validated 排除、BH family、H3 分母、藥物分層）；方向「−score 預測反應、不折疊」的操作化是否合理、是否需登記偏離；哪些執行細節尚未登記於第十節。
3. 解讀是否過度：H3 判定的寫法（字面不成立 vs 實質結論）是否符合第八節「不改規則、不追加事後假說」；「顯著比 T-effector 差」「共變 T 細胞浸潤」等說法；有無 predictive 或因果語言。
4. 對目標讀者是否清楚、有無遺漏重要限制。

輸出格式：先一句總評（可直接採用／小修後採用／需大修），再逐條列出問題，每條標嚴重度（critical／major／minor）、位置、問題、建議修改文字。不要修改任何檔案。
```

#### C3.17. Independent review of Step 6 report

Timestamp (UTC): 2026-09-29T13:53:01.938Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
你是獨立審查者（research-guardian 精神：防止幻覺、數字錯誤、過度解讀）。請用繁體中文回覆。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919（膀胱癌免疫 signature 多世代 benchmark）。
待審文件：results/逐步報告_Step6_20260929.md（Step 6 增量價值，給統計能力較弱的博士生看）。
凍結的分析計畫：研究設計與分析方法_v2_20260929.md（重點：第三節世代表的校正變項與 EPV 規則、Step 6、第七節多重性、第八節、第十節偏離紀錄）。
結果檔（請用 Python 讀 csv 自行核算）：results/step6_increment_20260929.csv（欄 base = step6_spec 主要／step2_set 敏感度；layer_role = primary／NMIBC_transportability；variant；c0、c1、dC、lrt_p、lrt_p_bh、increment、dC_teff、dC_vs_teff、n_teff_genes）、step6_teff_increment_20260929.csv、step6_summary_20260929.csv；腳本 scripts/06_increment.R；log logs/06_increment_20260929.log；參考 results/step2_cohort_benchmarks_20260929.csv、step2_performance_20260929.csv。
背景：重複 signature Jiang_2020_32884943 依使用者決定排除；第一次執行沿用 Step 2 共變項組（UROMOL 因 EPV 只剩 T1），後改依 Step 6 條文的疾病變項為主要基線，Step 2 組列敏感度（偏離紀錄尚待登記）。

請審查：
1. 數字核對：報告每個數字由 csv 核算，列出不符者。
2. 實作是否符合凍結計畫 Step 6：基線定義（條文版是否合理、混合世代的自行定義、是否應含年齡）、ΔC 與 LRT、BH family、「有增量」判準、相對 T-effector、tGE8 標記、UROMOL 處理；主要基線的選擇是否屬於「看過結果後換規則」的風險（請評估：第一次結果與改版結果的差異方向、改版是否有條文依據），以及報告是否充分揭露。
3. 解讀是否過度或不足：ΔC 樣本內高估、T-effector 對照的意義、UROMOL 的解讀、有無因果語言。
4. 對目標讀者是否清楚、遺漏的限制，以及應登記於第十節的事項清單。

輸出格式：先一句總評（可直接採用／小修後採用／需大修），再逐條列出問題，每條標嚴重度（critical／major／minor）、位置、問題、建議修改文字。不要修改任何檔案。
```

#### C3.18. Parse reported validation metrics

Timestamp (UTC): 2026-09-29T14:11:15.968Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
請用繁體中文回報。任務：把膀胱癌 signature 論文「原文報告的驗證世代表現數字」從自由文字解析成結構化長表。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919
來源：signatures/signature_index.csv（UTF-8），每列一個 signature，相關欄位：signature_id、validation_cohorts、reported_validation_metrics、reported_train_metrics、training_cohort、notes。
只解析 reported_validation_metrics（必要時參考 validation_cohorts 判斷世代名稱與 endpoint）。訓練世代數字已另外解析過，不要處理 reported_train_metrics。
可以用 Python 讀檔，但數字請逐列人工判讀，不要只靠 regex。若文字不清楚，可查 literature/fulltext_md/ 中該 PMID 的全文確認（檔名含 PMID），但只在必要時。

輸出檔：results/reported_validation_metrics_parsed_20260929.csv（UTF-8，逗號分隔），每個「signature × 世代 × 指標」一列，欄位：
- signature_id
- cohort_raw：原文寫的世代名稱
- cohort_std：標準化，只能是 TCGA_internal_test、TCGA_entire、GSE13507、GSE31684、GSE32894、GSE48075、IMvigor210、GSE176307、UROMOL、other_GEO、other（其他資料庫或自家世代、合併世代等）之一
- endpoint：OS、DSS、CSS、PFS、RFS、DFS、response、NR（未說明）之一；IMvigor210 若是反應 AUC 記 response、存活記 OS
- metric：auc_1y、auc_2y、auc_3y、auc_4y、auc_5y、auc_other_time（在 note 寫時間）、auc_unspecified（沒說時間點的 AUC，含反應 AUC）、c_index 之一
- value：數字（0 到 1）；只收明確寫出的數字，圖上才有、文字沒寫數字者不收
- source_snippet：原文片段（短）
- note：任何疑義（例如 C-index 是 nomogram 而非 risk score 單獨、合併世代、數字可能是 HR 而非 AUC 等）

規則：
- HR、p 值、KM 結果不收（只收 AUC 與 C-index）。
- nomogram 或 risk score 加臨床的 C-index／AUC 要收，但 note 標「nomogram」；risk score 單獨者 note 留空或標「score alone」。
- 若同一世代同指標有多個值（例如不同 endpoint），各一列。
- reported_validation_metrics 為空、NR、或沒有任何 AUC／C-index 數字者，不產生列，但在最後的回報中列出這些 signature_id。

完成後回報：總列數、有數字的 signature 數、各 cohort_std 與 metric 的列數分布、沒有數字的 signature 清單、你不確定的列（列 signature_id 與理由）。不要修改其他任何檔案。
```

#### C3.19. Independent review of Step 7 report

Timestamp (UTC): 2026-09-29T14:16:24.047Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
你是獨立審查者（research-guardian 精神：防止幻覺、數字錯誤、過度解讀）。請用繁體中文回覆。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919（膀胱癌免疫 signature 多世代 benchmark）。
待審文件：results/逐步報告_Step7_20260929.md（Step 7 原文報告值 vs 重評，給統計能力較弱的博士生看）。
凍結的分析計畫：研究設計與分析方法_v2_20260929.md（重點：Step 7、Step 2a、第十節偏離紀錄）。
結果檔（請用 Python 讀 csv 自行核算）：results/step7_pairs_20260929.csv（欄 group、source、cohort、endpoint、metric、reported、reeval、diff、main、variant、nomogram）、step7_summary_20260929.csv、step7_reeval_metrics_20260929.csv；原文值：results/reported_train_metrics_parsed_20260929.csv、results/reported_validation_metrics_parsed_20260929.csv（本步驟由 subagent 抽取）；腳本 scripts/07_reported_vs_reeval.R；log logs/07_reported_vs_reeval_20260929.log；參考 signatures/signature_index.csv（reported_validation_metrics 原文字）、signatures/cohort_overlap_flags_20260929.csv。

請審查：
1. 數字核對：報告每個數字由 csv 核算，列出不符者。
2. 抽取品質抽查：隨機抽 10 列 reported_validation_metrics_parsed，對照 signature_index.csv 的原文字，列出抽錯者。
3. 實作是否符合凍結計畫 Step 7（同指標同時間點、同世代 vs 新世代分組、TCGA 的角色、用語）；配對規則（endpoint 未說明視為 OS、DSS/CSS 對應、B 組參考值的選擇、TCGA_entire 歸 A 組驗證）是否合理、是否需登記偏離；B 組是否應限於 independent 且範圍一致（腳本用 eligible_main）。
4. 解讀是否過度：「接近亂猜」「約八到九成」等說法、落差來源的列舉是否恰當、有無「高估」或因果語言、B 組混淆是否說清楚。
5. 對目標讀者是否清楚、遺漏的限制、以及應登記於第十節的事項。

輸出格式：先一句總評（可直接採用／小修後採用／需大修），再逐條列出問題，每條標嚴重度（critical／major／minor）、位置、問題、建議修改文字。不要修改任何檔案。
```

#### C3.20. Gather blinded evidence for adjudication

Timestamp (UTC): 2026-10-03T04:24:44.005Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
請用繁體中文回報。你的任務是為「論文報告品質評分」的爭議項目蒐集原文證據，供裁定者做最終判斷。你看不到也不需要知道任何評分者的分數。

資料（全部在這個資料夾，不要讀取其他任何地方的檔案，尤其不要開啟任何名為 signature_index、quality_rating、results 的檔案或資料夾）：
- 資料夾：C:\Users\user\AppData\Local\Temp\claude\C-----PDL1-manuscript\ec2ef0f8-dc03-4273-a7b3-b0535ff45fd9\scratchpad\codex_quality
- 待查清單：adjudication_blind_queue.csv（35 列，欄位 pmid、item、batch_file）
- 論文全文：batch_XX.md，每篇以「##### 論文 PMID <pmid>」開頭，含正文、「公式與表格（自 XML 擷取）」與「補充資料」文字。請用 Python 依 PMID 切出該篇文字再搜尋，不要整檔一次讀進來。

判定規則（照字面套用）：
q1 係數公開：1＝最終 signature 每個基因的係數以數字列在正文公式、表格、補充資料，或圖上直接印出數字。0＝只有係數長條圖沒印數字；只有公式形式（Σ coef × expression）沒數字；只列基因；只給部分基因；給的是單變項 HR 而非最終模型係數。基因對（gene pair）模型：每一對都有數值係數即為 1。
q2 表現值說明：1＝寫明「計算 risk score 所用」表現值的型態或轉換（FPKM、TPM、log2(x+1)、normalized counts、z-score、RMA 等）；若資料前處理段寫明表現值型態，且沒有證據顯示 risk score 用的是另一種值，也算 1。0＝只寫從 TCGA 下載 RNA-seq；只說差異分析用 counts（edgeR/DESeq2）而沒說 risk score 用什麼值；只提 log2 fold change 門檻。
q3 切點事先定義：1＝中位數、平均值、或訓練世代切點原封不動套到驗證世代；每個世代各自用中位數或平均值也算 1；只當連續變項也算 1。0＝X-tile、surv_cutpoint、maxstat、Youden 等最佳切點；各驗證世代各自找最佳切點；方法與結果對切點的說法矛盾。
q4 外部驗證：1＝至少一個非 TCGA 世代套用 risk score 並做存活分析。0＝只有 TCGA；外部世代沒做存活分析。
q5 多變項分析：1＝多變項 Cox 同時納入 risk score 與至少一個臨床變項並報告結果（表或圖）。0＝只有單變項；只有 nomogram 而沒報告多變項 Cox 的 risk score 結果。
q6 程式碼公開：1＝GitHub 等程式碼連結，或補充資料附程式碼檔（壓縮檔內含 .R 也算）。0＝可向作者索取；只列 R 套件。
q7 ICI 世代測試：1＝在真正接受免疫檢查點抑制劑治療的世代（IMvigor210、GSE176307 或其他癌別 ICI 世代）比較反應或存活。0＝只用 TIDE、IPS、TCIA 等演算法預測；只比較 PD-L1 等表現。

對清單中每一列（pmid × item）：
1. 搜尋該篇所有相關段落（正文、公式表格、補充資料），摘錄最關鍵的原文 1 到 3 段（英文原文，每段不超過 60 字），並寫出位置（章節名或表號）。
2. 若找不到相關內容，寫明你搜尋過的關鍵字與章節。
3. 依上述規則給出「建議判定」（1 或 0）與一句理由；若規則套用有模糊處，標「邊界」並說明兩種讀法。

輸出檔：C:\Users\user\AppData\Local\Temp\claude\C-----PDL1-manuscript\ec2ef0f8-dc03-4273-a7b3-b0535ff45fd9\scratchpad\codex_quality\adjudication_evidence.csv（UTF-8），欄位：pmid、item、quotes、location、searched、proposed、borderline（TRUE/FALSE）、rationale。
完成後回報：35 列是否都完成、建議為 1 與 0 的數目、標為邊界的列與理由。不要修改其他任何檔案。
```

#### C3.21. Independent review of Step 8 report

Timestamp (UTC): 2026-10-03T04:39:56.429Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
你是獨立審查者（research-guardian 精神：防止幻覺、數字錯誤、過度解讀）。請用繁體中文回覆。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919（膀胱癌免疫 signature 多世代 benchmark）。
待審文件：results/逐步報告_Step8_20261003.md（Step 8 報告品質與重現，給統計能力較弱的博士生看）。
凍結的分析計畫：研究設計與分析方法_v2_20260929.md（重點：第一節 H4、Step 8、第七節多重性與效力、第八節、第十節偏離紀錄）。
規範與紀錄：signatures/報告品質評分規範_v1_20260929.md、signatures/報告品質裁定紀錄_v1_20261003.md。
資料檔（請自行用 Python 核算）：results/step8_agreement_20260929.csv、signatures/quality_rating_user_responses_20261001.csv、signatures/quality_rating_codex_20260929.csv、signatures/signature_index.csv（評分者 1 的 q1_coef_public 等欄）、signatures/quality_adjudication_queue_20260929.csv、signatures/quality_adjudication_record_20261003.csv、signatures/quality_scores_final_20261003.csv、results/step8_quality_vs_reproduction_20261003.csv、results/step8_quality_items_20261003.csv、results/step8_firth_20261003.csv、results/step8_quality_descriptive_20261003.csv、results/step4_signature_calls_20260929.csv、signatures/original_paper_inconsistencies_20261003.csv；腳本 scripts/08e_rater_agreement.py、08f_adjudication.py、08g_quality_vs_reproduction.R；log logs/08g_quality_vs_reproduction_20261003.log。
背景：重複 signature Jiang_2020_32884943 已依使用者決定排除；使用者第一次交回的評分表經比對為 AI 代填，未採用，使用者其後以對話方式逐篇自行作答。

請審查：
1. 數字核對：報告每個數字由檔案核算，列出不符者（含「使用者有 9 項與 AI 不一致，最終有 6 項改為 AI 判定」這類敘述）。
2. 裁定的品質：抽查 10 項裁定（quality_adjudication_record）的證據與決定是否合理、原則是否一致套用；裁定原則是否有偏向任何方向的風險；裁定者知道重現結果的風險是否已充分處理。
3. 實作是否符合凍結計畫 Step 8（母體、q1 排除、主分析、BH family、Firth 共變項、kappa）；哪些需登記於第十節（三位評分者、詳細規範、對話作答、位置欄改為選填、裁定原則、Codex 版本、AI 代填評分表未採用等）。
4. 解讀是否過度或不足：H4 不成立的措辭、地板效應的說明、品質描述用於報告標準建議的分寸、q5 的處理、原文矛盾清單的用語（不推測原因、不指控）。
5. 對目標讀者是否清楚、有無遺漏重要限制。

輸出格式：先一句總評（可直接採用／小修後採用／需大修），再逐條列出問題，每條標嚴重度（critical／major／minor）、位置、問題、建議修改文字。不要修改任何檔案。
```

#### C3.22. Independent review of Step 9 report

Timestamp (UTC): 2026-10-03T05:09:44.728Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
你是獨立審查者（research-guardian 精神：防止幻覺、數字錯誤、過度解讀）。請用繁體中文回覆。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919（膀胱癌免疫 signature 多世代 benchmark）。
待審文件：results/逐步報告_Step9_20261003.md（Step 9 探索性：signature 一致性、核心基因、consensus score；給統計能力較弱的博士生看）。
凍結的分析計畫：研究設計與分析方法_v2_20260929.md（重點：Step 9、第八節、第十節偏離紀錄）。
結果檔（請自行用 Python 核算）：results/step9_pair_concordance_20261003.csv、step9_concordance_summary_20261003.csv、step9_sig_axes_20261003.csv、step9_core_genes_20261003.csv、step9_gene_overlap_20261003.csv、step9_consensus_20261003.csv；腳本 scripts/09_concordance_coregenes.R；log logs/09_concordance_coregenes_20261003.log；參考 signatures/n3_gene_pool_map_20260929.csv、signatures/<PMID>_*.csv、results/step4b_meta_logitC_20260929.csv。

請審查：
1. 數字核對：報告每個數字由檔案核算，列出不符者（例如「39 個核心基因中大多數方向一致」「與 Tang 2020 共用 ≥ 3 個基因的 10 個」「高度重疊大多是 2020 到 2021 年 ImmPort 起點研究」這類敘述要查證）。
2. 實作是否符合凍結計畫 Step 9（頂尖定義、兩兩相關與 kappa、N2 隨機組間相關分布的取法、核心基因門檻與敏感度、背景為起始池聯集、出現機會標準化、consensus 跑 Step 2 到 4）；起始池擴充、基因對方向推定、consensus 世代獨立性等做法是否合理；需登記於第十節的事項。
3. 腳本正確性：隨機對照相關（zrank、shift）、Poisson-binomial、kappa、consensus 的 N1 空分布與判定，有無錯誤。
4. 解讀是否過度：「同質化研究流程造成」的推論是否有證據支持或需降階、頂尖 10 個「共同捕捉預後模式」、consensus「沒有明顯優勢」等；有無機制推論或新 signature 宣稱。
5. 對目標讀者是否清楚、有無遺漏重要限制。

輸出格式：先一句總評（可直接採用／小修後採用／需大修），再逐條列出問題，每條標嚴重度（critical／major／minor）、位置、問題、建議修改文字。不要修改任何檔案。
```

#### C3.23. Independent review of Step 10 report

Timestamp (UTC): 2026-10-03T06:31:00.835Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
你是獨立審查者（research-guardian 精神：防止幻覺、數字錯誤、過度解讀）。請用繁體中文回覆。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919（膀胱癌免疫 signature 多世代 benchmark）。
待審文件：results/逐步報告_Step10_20261003.md（Step 10 GSE87304 探索，給統計能力較弱的博士生看）。
凍結的分析計畫：研究設計與分析方法_v2_20260929.md（重點：Step 10、第三節世代表、第十節偏離紀錄）。
結果檔（請自行用 Python 核算）：results/step10_gse87304_20261003.csv、step10_gse87304_reference_20261003.csv、step10_subtype_medians_20261003.csv；腳本 scripts/10_gse87304.R；log logs/10_gse87304_20261003.log；參考 results/new_cohorts_QC_20260920.md（GSE87304 說明）、literature/cohort_docs/Seiler2017_EurUrol_suppl/（若有分型說明）。

請審查：
1. 數字核對：報告每個數字由檔案核算，列出不符者。
2. 實作是否符合凍結計畫 Step 10（Kruskal-Wallis、Jonckheere、分期合併方式、BH family）；需登記於第十節的事項（clinfun 安裝、置換次數、雙尾、cT 合併規則、參考指標等）。
3. 解讀是否過度：特別是「Claudin Low 在原研究中屬免疫浸潤較多的分型」是否有依據（請查 Seiler 2017 或本 repo 文件；若無法證實，建議怎麼改）、「風險分數有相當一部分在反映免疫或基質組成」是否過度、意義 2 的「矛盾」說法、意義 3 與 Step 6 的連結；有無機制推論。
4. 統計細節：epsilon² 公式（H / ((n²−1)/(n+1))）是否正確、效果量門檻（0.01/0.08/0.26）出處是否恰當、Jonckheere 有 ties 時 clinfun 置換是否合理。
5. 對目標讀者是否清楚、有無遺漏重要限制。

輸出格式：先一句總評（可直接採用／小修後採用／需大修），再逐條列出問題，每條標嚴重度（critical／major／minor）、位置、問題、建議修改文字。不要修改任何檔案。
```

#### C3.24. Independent review of Step 11 report

Timestamp (UTC): 2026-10-03T06:46:43.795Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
你是獨立審查者（research-guardian 精神：防止幻覺、數字錯誤、過度解讀）。請用繁體中文回覆。

工作目錄：C:\專案\PDL1_manuscript\路線C_benchmark_20260919（膀胱癌免疫 signature 多世代 benchmark）。
待審文件：results/逐步報告_Step11_20261003.md（Step 11 敏感度分析與穩健判準，給統計能力較弱的博士生看）。
凍結的分析計畫：研究設計與分析方法_v2_20260929.md（重點：第一節 H1/H2、Step 4、Step 11 的 12 項與穩健判準、第八節、第十節偏離紀錄）。
結果檔（請自行用 Python 核算）：results/step11_regen_20261003.csv、step11_versions_20261003.csv、step11_signature_by_version_20261003.csv、step11_uromol_eortc_high_20261003.csv；腳本 scripts/11a_sensitivity_regen.R、11b_robustness.R、11c_uromol_eortc_high.R；log logs/11a_sensitivity_regen_20261003.log、11b_robustness_20261003.log、11c_uromol_eortc_high_20261003.log；參考 results/step2_performance_20260929.csv、step3_null_summary_20260929*.csv、step4_summary_grid_20260929.csv、fidelity_check_20260929.csv、signatures/cohort_overlap_flags_20260929.csv。

請審查：
1. 數字核對：報告每個數字由檔案核算，列出不符者。
2. 每個版本的實作是否正確且只改一個因素（特別是 N3 不適用者的處理、meta-PCNA 版 HR 的計算、缺失 30% 加入組合的資格判定、GSE13507 OS 版空分布、Harrell 版空分布、世代全納入的定義），以及 H2 在各版本的定義是否一致；是否有遺漏設計表的項目或處理不當。
3. 穩健判準的套用：16 個版本作為分母是否合理（是否應包含 Step 4 的 48 格、Step 8 等）；報告對「方向不變幾乎必然」的說明是否充分；「世代全納入」的解讀（兩個候選在原文用過的世代未通過）是否過度或需補充（例如 Chen 的原文訓練世代是否真的是 GSE31684，請查 signatures/signature_index.csv 與 flags）。
4. 解讀是否過度、有無遺漏重要限制、需登記於第十節的事項。
5. 對目標讀者是否清楚。

輸出格式：先一句總評（可直接採用／小修後採用／需大修），再逐條列出問題，每條標嚴重度（critical／major／minor）、位置、問題、建議修改文字。不要修改任何檔案。
```

#### C3.25. Independent review of figures/tables

Timestamp (UTC): 2026-10-03T09:36:07.053Z; requested model: inherit; main-session model: claude-opus-5-5.

```text
You are an independent reviewer (research-guardian style) for a bladder-cancer signature benchmark project at C:\專案\PDL1_manuscript\路線C_benchmark_20260919. Do NOT modify any files; report only.

Task: audit the newly generated manuscript tables and figures for correctness and fidelity to the frozen analysis plan and step reports.

Inputs:
- Scripts: scripts/12a_tables.R (Tables 1–4), scripts/12b_figures.R (Figures 1–8). They only read prior result files in results/ and signatures/.
- Outputs: results/tables/Table1_signatures_20261003.csv, Table2_reproducibility_20261003.csv, Table3_ici_20261003.csv, Table4_quality_20261003.csv, Tables_main_20261003.docx; results/figures/Figure1..8_*_20261003.png (view the PNGs with the Read tool).
- Plan: 研究設計與分析方法_v2_20260929.md (section 六 lists expected Table 1–4 and Figure 1–8; sections 一, 五 define rules). Deviations in section 十.
- Step reports with authoritative numbers: results/逐步報告_Step3..Step11_*.md (and Step2a_Step2). Key main-analysis numbers: 51 signatures judged, 2 reproduced (Chen_2024_39160525, Zhou_2024_38848880), chance expected 0.15, P(>=2)=0.008; H2 3/51; pooled primary layer 7 signatures HR significant and > pooled null; ICI: IMvigor210 4/24 and GSE176307 10/50 response-associated, none better than T-effector; Step 7 median differences 0.060/0.047/0.155/0.093; H4 rho -0.03.
- Main analysis conventions: z-score variant, complete-coefficient tier, duplicate Jiang_2020_32884943 dropped (Tang_2020_32763782 kept).

Check:
1. Every number printed in tables, table footnotes (see the notes built in 12a_tables.R and the docx), and figure annotations matches the underlying result CSVs and the step reports. Recompute a sample independently (e.g., with Python reading the CSVs) rather than trusting the scripts.
2. Filters are right (variant, tier, dedup, independence, main flags) in each table/figure; denominators are stated correctly.
3. Figure correctness: masking of non-independent cells in Figure 2, marks (• > N2 p95, ★ reproduced) placed on the right cells, PRISMA counts consistent with literature/prisma_counts_20260920.csv and signatures/signature_index.csv / results/signature_scope_20260929.csv, axis labels/legends accurate, nothing misleading (e.g., wording implying predictive/causal claims, overclaiming).
4. Coverage vs plan section 六 (any planned element missing, e.g., Table 2 'N2 percentile', Figure 2 'baseline', Figure 3 'MIBC and NMIBC strata').
5. Readability problems (overlapping labels, truncated text) visible in the PNGs.

Report in Traditional Chinese: a prioritized list (嚴重 / 中等 / 輕微) with file, exact location, what is wrong, evidence (your recomputed value vs shown value), and a suggested fix. End with an overall verdict (可採用 / 小修後採用 / 需大修). Keep it under ~700 words.
```

#### C3.26. Review plain-language summary

Timestamp (UTC): 2026-10-03T09:53:16.575Z; requested model: inherit; main-session model: claude-opus-5-5.

```text
You are an independent reviewer (research-guardian style). Do NOT modify files; report only, in Traditional Chinese, under ~500 words.

File to review: C:\專案\PDL1_manuscript\路線C_benchmark_20260919\results\白話總結_Step1到11與發表價值_20261003.md — a plain-language summary (for a PhD student with limited stats background) of a bladder-cancer immune-signature multi-cohort benchmark, Steps 1–11, plus a final assessment of key findings and publication value.

Authoritative sources in the same project: results/逐步報告_Step2a_Step2_20260929.md, 逐步報告_Step3_20260929.md, 逐步報告_Step4_Step4b_20260929.md, 逐步報告_Step5..Step11_*.md, 逐步報告_圖表_20261003.md, the frozen plan 研究設計與分析方法_v2_20260929.md (sections 一, 八, 十), CLAUDE.md, and literature/同類型benchmark論文與期刊_v1_20260920.md.

Check:
1. Every number and claim matches the step reports (spot-check all numbers; flag any mismatch with the correct value and source).
2. Overclaiming or misleading plain-language analogies (e.g., implying fraud, causality, 'proved', 'first ever' without qualification, predictive claims from ICI cohorts without controls).
3. Missing important limitations or caveats present in the step reports that a reader of this summary should know.
4. Whether the publication-value assessment is balanced and realistic (journal tier suggestions, novelty claim hedged).

Output a prioritized list (嚴重/中等/輕微) with location, problem, evidence, suggested wording; end with overall verdict (可採用/小修後採用/需大修).
```

#### C3.27. Review supplementary tables/figures

Timestamp (UTC): 2026-10-03T10:44:03.054Z; requested model: inherit; main-session model: claude-opus-5-5.

```text
You are an independent reviewer (research-guardian style) for C:\專案\PDL1_manuscript\路線C_benchmark_20260919. Do NOT modify files; report only, in Traditional Chinese, under ~600 words.

Audit the new supplementary material:
- Script: scripts/12c_supplement.R (reads prior result files only).
- Outputs: results/tables/supplement/*.csv (TableS1–S6, S4a–g, DataS1–S3), results/tables/Supplementary_Tables_20261003.docx, results/figures/supplement/FigureS1–S5_*_20261003.png (view with Read), results/figures/supplement/Supplementary_legends_20261003.md.
- signatures/original_paper_inconsistencies_en_20261003.csv is an English translation of signatures/original_paper_inconsistencies_20261003.csv — check translation fidelity.
- Plan: 研究設計與分析方法_v2_20260929.md section 六 (補充 row: 忠實度檢查、方向反轉清單、對標準化敏感清單、全部敏感度、GSE87304、原文矛盾清單) and section 十 deviations.
- Authoritative numbers: results/逐步報告_Step2a_Step2_20260929.md (20 fidelity flags; z vs center 58/291 cells differ >0.03 across all cells), 逐步報告_Step3 (reverse: z-score 1, Li_2020 GSE31684), 逐步報告_Step4_Step4b, Step5 (drug strata), Step6, Step8 (32 sensitivity versions), Step10, Step11 (16 versions).

Check: (1) numbers in tables/footnotes/legends match source CSVs and reports (recompute samples with Python independently); (2) filters correct (variant, tier, dedup Jiang_2020_32884943, independence); (3) footnotes/legends accurate, not overclaiming; note Figure S4 is a new descriptive view (percentile ranks shifted upward: median 0.80, 84% > 0.5, 35/188 > p95) — judge whether it is presented appropriately and whether it changes how the main 'most signatures do not beat random genes' message should be phrased; (4) coverage of the plan's 補充 list; (5) readability issues in PNGs; (6) docx opens (python-docx).

Prioritized list (嚴重/中等/輕微) with location, problem, evidence, fix; overall verdict (可採用/小修後採用/需大修).
```

#### C3.28. Blind second extraction batch 1

Timestamp (UTC): 2026-10-03T11:05:59.232Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
You are doing a BLIND, INDEPENDENT second extraction of model coefficients for a systematic review of bladder-cancer prognostic gene signatures. Project root: C:\專案\PDL1_manuscript\路線C_benchmark_20260919

Your worklist: signatures/second_extraction/worklist_batch1_20261003.csv (20 papers; columns signature_id, pmid, tier, score_type, n_genes, sources).

BLINDING RULES (strict): Do NOT open or search any of these: anything under signatures/ except your worklist file and your output file; anything under results/; scripts/; CLAUDE.md; any *.md design/report files in the project root. Do not grep the project for gene names. Read ONLY the full-text sources: literature/fulltext/<pmid>.xml (JATS XML, includes formulas/tables), literature/fulltext_md/<pmid>.md, literature/fulltext_pdf_txt_mupdf/<pmid>.txt (PyMuPDF text; use this rather than literature/fulltext_pdf_txt which can drop minus signs), literature/fulltext_supp/<pmid>/ (supplementary files; .xlsx/.docx can be read with Python openpyxl/python-docx if installed), literature/fulltext_fig/ (figure images; use only if coefficients appear only in a figure).

TASK: For each paper, find the FINAL prognostic model (risk score formula / multivariable or LASSO coefficients) and record every term:
- weighted linear models: each gene and its coefficient as printed (keep the sign exactly as printed; beware hyphen vs minus characters).
- gene-pair models: each pair (geneA|geneB) and its coefficient.
- gene-set models: each gene set and its coefficient/weight.
- if the paper gives no numeric coefficients (e.g., only direction such as risk/protective, or HR from multivariable Cox), record the direction stated and say so.
Do not use univariable results unless the paper's final score itself uses them.

OUTPUT: write signatures/second_extraction/batch1_20261003.csv (UTF-8) with columns:
pmid, term (gene symbol as printed, or geneA|geneB, or gene-set name), coefficient (as printed, numeric string; blank if none), sign (+ / − / NA), direction_stated (risk / protective / blank), location (e.g., 'Results 3.2 formula', 'Table 2', 'Fig 4C', 'Supp Table S3'), confidence (high / medium / low), note.
One row per model term. If a paper's model cannot be found, add one row with term = NOT_FOUND and explain in note.

When done, reply with a short summary: papers processed, terms extracted, papers with NOT_FOUND or low confidence (with reasons). Keep the reply under 200 words.
```

#### C3.29. Blind second extraction batch 2

Timestamp (UTC): 2026-10-03T11:06:05.993Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
You are doing a BLIND, INDEPENDENT second extraction of model coefficients for a systematic review of bladder-cancer prognostic gene signatures. Project root: C:\專案\PDL1_manuscript\路線C_benchmark_20260919

Your worklist: signatures/second_extraction/worklist_batch2_20261003.csv (20 papers; columns signature_id, pmid, tier, score_type, n_genes, sources).

BLINDING RULES (strict): Do NOT open or search any of these: anything under signatures/ except your worklist file and your output file; anything under results/; scripts/; CLAUDE.md; any *.md design/report files in the project root. Do not grep the project for gene names. Read ONLY the full-text sources: literature/fulltext/<pmid>.xml (JATS XML, includes formulas/tables), literature/fulltext_md/<pmid>.md, literature/fulltext_pdf_txt_mupdf/<pmid>.txt (PyMuPDF text; use this rather than literature/fulltext_pdf_txt which can drop minus signs), literature/fulltext_supp/<pmid>/ (supplementary files; .xlsx/.docx can be read with Python openpyxl/python-docx if installed), literature/fulltext_fig/ (figure images; use only if coefficients appear only in a figure).

TASK: For each paper, find the FINAL prognostic model (risk score formula / multivariable or LASSO coefficients) and record every term:
- weighted linear models: each gene and its coefficient as printed (keep the sign exactly as printed; beware hyphen vs minus characters).
- gene-pair models: each pair (geneA|geneB) and its coefficient.
- gene-set models: each gene set and its coefficient/weight.
- if the paper gives no numeric coefficients (e.g., only direction such as risk/protective, or HR from multivariable Cox), record the direction stated and say so.
Do not use univariable results unless the paper's final score itself uses them.

OUTPUT: write signatures/second_extraction/batch2_20261003.csv (UTF-8) with columns:
pmid, term (gene symbol as printed, or geneA|geneB, or gene-set name), coefficient (as printed, numeric string; blank if none), sign (+ / − / NA), direction_stated (risk / protective / blank), location (e.g., 'Results 3.2 formula', 'Table 2', 'Fig 4C', 'Supp Table S3'), confidence (high / medium / low), note.
One row per model term. If a paper's model cannot be found, add one row with term = NOT_FOUND and explain in note.

When done, reply with a short summary: papers processed, terms extracted, papers with NOT_FOUND or low confidence (with reasons). Keep the reply under 200 words.
```

#### C3.30. Blind second extraction batch 3

Timestamp (UTC): 2026-10-03T11:06:12.584Z; requested model: sonnet; main-session model: claude-opus-5-5.

```text
You are doing a BLIND, INDEPENDENT second extraction of model coefficients for a systematic review of bladder-cancer prognostic gene signatures. Project root: C:\專案\PDL1_manuscript\路線C_benchmark_20260919

Your worklist: signatures/second_extraction/worklist_batch3_20261003.csv (20 papers; columns signature_id, pmid, tier, score_type, n_genes, sources).

BLINDING RULES (strict): Do NOT open or search any of these: anything under signatures/ except your worklist file and your output file; anything under results/; scripts/; CLAUDE.md; any *.md design/report files in the project root. Do not grep the project for gene names. Read ONLY the full-text sources: literature/fulltext/<pmid>.xml (JATS XML, includes formulas/tables), literature/fulltext_md/<pmid>.md, literature/fulltext_pdf_txt_mupdf/<pmid>.txt (PyMuPDF text; use this rather than literature/fulltext_pdf_txt which can drop minus signs), literature/fulltext_supp/<pmid>/ (supplementary files; .xlsx/.docx can be read with Python openpyxl/python-docx if installed), literature/fulltext_fig/ (figure images; use only if coefficients appear only in a figure).

TASK: For each paper, find the FINAL prognostic model (risk score formula / multivariable or LASSO coefficients) and record every term:
- weighted linear models: each gene and its coefficient as printed (keep the sign exactly as printed; beware hyphen vs minus characters).
- gene-pair models: each pair (geneA|geneB) and its coefficient.
- gene-set models: each gene set and its coefficient/weight.
- if the paper gives no numeric coefficients (e.g., only direction such as risk/protective, or HR from multivariable Cox), record the direction stated and say so.
Do not use univariable results unless the paper's final score itself uses them.

OUTPUT: write signatures/second_extraction/batch3_20261003.csv (UTF-8) with columns:
pmid, term (gene symbol as printed, or geneA|geneB, or gene-set name), coefficient (as printed, numeric string; blank if none), sign (+ / − / NA), direction_stated (risk / protective / blank), location (e.g., 'Results 3.2 formula', 'Table 2', 'Fig 4C', 'Supp Table S3'), confidence (high / medium / low), note.
One row per model term. If a paper's model cannot be found, add one row with term = NOT_FOUND and explain in note.

When done, reply with a short summary: papers processed, terms extracted, papers with NOT_FOUND or low confidence (with reasons). Keep the reply under 200 words.
```

#### C3.31. Review Methods draft

Timestamp (UTC): 2026-10-03T11:32:39.120Z; requested model: inherit; main-session model: claude-opus-5-5.

```text
You are an independent reviewer (research-guardian style) for a manuscript Methods section. Do NOT modify files; report only, in Traditional Chinese, under ~700 words.

File: C:\專案\PDL1_manuscript\路線C_benchmark_20260919\CSBJ投稿\manuscript\02_Methods_v1_20261003.md (target journal CSBJ, now published by MDPI; MDPI requires substantive AI use to be described in Methods and named in Acknowledgments).

Authoritative sources in the project root C:\專案\PDL1_manuscript\路線C_benchmark_20260919: frozen plan 研究設計與分析方法_v2_20260929.md (sections 一–十, especially 十 deviation log), literature/篩選方法學_v1_20260920.md, signatures/報告品質評分規範_v1_20260929.md, scripts headers (00_prepare_data_from_routeB.R, 00c_prepare_new_cohorts.R, 01_score_signatures.R, lib_step2.R, 02a, 02_step2, 03_random_null.R, 04, 04b, 05_ici.R, 06_increment.R, 07, 08g, 09, 10, 11b, 13_second_extraction_compare.py, 13b_xiaoqin_sensitivity.R), step reports results/逐步報告_*.md, git log (use `git log --date=iso` to check protocol timing claims).

Check:
1. Factual accuracy of every methodological claim vs scripts/plan/deviation log (cohort n/events, covariates, preprocessing, scoring rules, null definitions, thresholds, layers, ICI definitions, Step 6 baselines, Step 7 matching, Step 8 raters/adjudication, Step 9–11). Flag anything stated that was not actually done, or done differently.
2. Timing/pre-registration claims (protocol commit 370ac59, Step 1 timing, 20 Sept thresholds, pilot) — accurate and not overstated?
3. Deviations that a reader needs but are missing from Methods (e.g., post-hoc changes: Step 6 baseline, Step 10 Jonckheere change, extra sensitivity versions, second extraction done after analysis, approximate-tier handling, Figure S4 descriptive).
4. The AI-use statement (2.16) and other places describing who did what: is it accurate and complete given what the project records show (e.g., who adjudicated ratings, who screened titles/abstracts, extraction by LLM subagents, independent reviews by LLM subagents, protocol drafting)? The authors want it concise and neutral in tone, but it must not omit or understate substantive uses. Note any wording elsewhere in Methods that implies human work where an LLM did it (e.g., 'by the authors', 'independent review', 'blinded assistant').
5. Missing standard elements for a CSBJ benchmark/methods paper (e.g., search string, ethics statement, data availability placement, reporting guideline such as TRIPOD/PRISMA mention).
6. Clarity/English issues briefly.

Prioritized list (嚴重/中等/輕微) with location (section + sentence), problem, evidence, suggested wording. End with overall verdict (可採用/小修後採用/需大修).
```
