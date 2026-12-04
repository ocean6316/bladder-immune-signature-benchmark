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
