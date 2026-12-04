# -*- coding: utf-8 -*-
"""
路線 C 第二輪篩選：Claude 逐篇讀核心 B 65 篇的標題與摘要，依研究計畫 v2 第五節納入排除標準給決定與理由。
決定寫在本檔（可審核、可修改、可重跑），輸出 literature/screening_v2_<date>.csv。
欄位：
  claude_decision  include / include_conditional / exclude
  category         signature 類型或排除類別
  reason           一句理由
  n_genes          摘要可見的基因數（不確定則空）
  ext_cohorts      摘要提到的外部驗證世代
  flag             需使用者特別留意的事項（撤稿風險、期刊品質、DOI 疑似錯誤等）
  user_decision    留空，由使用者裁定
使用者裁定原則：include_conditional 與 flag 非空者請優先看。
執行：python scripts/02_screen_round2_decisions.py [--date 20260920]
"""
import argparse
import csv
import os
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
LIT = os.path.join(os.path.dirname(HERE), "literature")

# pmid: (decision, category, reason, n_genes, ext_cohorts, flag)
D = {
 "32841548": ("include", "immune_gene_signature", "TCGA 訓練的 13-mRNA 免疫 signature，LASSO，四個外部世代含 IMvigor210，與本研究設計完全對應", "13", "GSE13507;GSE31684;GSE32894;IMvigor210", ""),
 "34266411": ("include", "immune_gene_pair", "30 組免疫基因對（IRGP）signature，TCGA 訓練，GSE31684 驗證；計分為基因對比較而非加權和，需用基因對規則重現", "30 pairs", "GSE31684", "原始紀錄 DOI 疑為他刊（10.2147/OTT.S122463），抽取時以 PMID 為準"),
 "35846123": ("exclude", "theme_pyroptosis", "主題為 pyroptosis 基因，免疫微環境僅為附帶分析（排除標準 4）", "5", "GEO", ""),
 "36267410": ("include", "immune_gene_signature", "3 個免疫相關基因（EGFR、OAS1、MST1R）Cox 模型，TCGA+GSE48075 訓練，IMvigor210 驗證", "3", "IMvigor210", ""),
 "38518167": ("exclude", "not_TCGA_trained", "訓練世代為 IMvigor210，TCGA 僅作驗證（不符納入標準 2）；期刊 Altern Ther Health Med 品質存疑", "7", "TCGA;GEO;GSE176307", "若之後想做 ICI 訓練 signature 的補充比較可再納回"),
 "38714517": ("exclude", "theme_CAF", "主題為 myCAF 標記基因（COL6A1、MAP1B），起點為單細胞 CAF 而非免疫基因集（排除標準 4）", "2", "GEO", "邊界案例：CAF 屬 TME 但非免疫基因集"),
 "39816541": ("include", "immune_gene_signature", "11 個差異表現免疫基因 signature，TCGA 訓練，GSE39281 與 IMvigor210 驗證，摘要已報 AUC", "11", "GSE39281;IMvigor210", ""),
 "32117435": ("include", "immune_gene_signature", "7 個 ImmPort 免疫基因 LASSO-Cox，TCGA 訓練，GSE13507 驗證，基因清單在摘要", "7", "GSE13507", ""),
 "33747201": ("include", "immune_gene_signature", "9 基因（TF+IRG）LASSO-Cox 模型，TCGA 訓練，基因清單在摘要；無外部驗證", "9", "", ""),
 "33816497": ("include", "immune_gene_signature", "8-mRNA 免疫相關 LASSO-Cox，TCGA 訓練，IMvigor210 驗證，基因清單在摘要", "8", "IMvigor210", ""),
 "34026819": ("exclude", "theme_hypoxia", "主題為 hypoxia 基因（排除標準 4）", "4", "GEO", ""),
 "34354750": ("include", "immune_gene_pair", "37 組 IRGP signature，TCGA 訓練，GSE13507 驗證；基因對計分", "37 pairs", "GSE13507", "J Oncol（Hindawi）大量撤稿，抽取前先查 retraction 狀態"),
 "34512722": ("include", "immune_gene_signature", "InnateDB 免疫基因 8 基因 LASSO，TCGA 訓練，GSE31684 與 GSE32894 驗證", "8", "GSE31684;GSE32894", ""),
 "35027921": ("exclude", "theme_PPAR", "主題為 PPAR 標的基因（排除標準 4）", "4", "GSE13507;GSE32894", ""),
 "35169299": ("include", "immune_gene_signature", "17 個免疫基因 LASSO-Cox，TCGA 訓練，GEO 驗證", "17", "GEO", ""),
 "35223828": ("include_conditional", "immune_gene_set_score", "MHC-II signature 為 ssGSEA 路徑分數而非加權基因模型；基因集固定可等權重重現，列為部分重現", "", "IMvigor210;GEO", "計分方式為 ssGSEA，需在方法中另立類別"),
 "35615381": ("exclude", "not_reproducible", "模型為 53 個免疫 term 的 ssGSEA 分數經隨機森林建構，無基因層級係數，無法以 z-score 規則重現", "", "多個 GEO", "邊界案例：若全文有 term 清單與權重可考慮部分重現"),
 "36211349": ("exclude", "theme_EMT", "主題為 EMT 基因（排除標準 4）", "7", "GSE13507;GSE48075", ""),
 "36250643": ("exclude", "theme_metabolism", "主題為代謝基因（排除標準 4）", "", "GSE48075;GSE13507;IMvigor210", ""),
 "36509838": ("exclude", "theme_pyroptosis", "主題為 pyroptosis 基因（排除標準 4）", "15", "GEO", ""),
 "36902678": ("include", "immune_gene_signature", "5 基因 IRGPI（NCAM1、CNTN1、PTGIS、ADRB3、ANLN）多變項 Cox，TCGA 訓練，GSE13507 驗證", "5", "GSE13507", ""),
 "37954600": ("include_conditional", "immune_hybrid", "色胺酸代謝基因與免疫基因交集後的 3 基因 Cox 模型（NAMPT、IDO1、ACAT1），免疫基因集為建構起點之一", "3", "GSE32894", "混合主題，請裁定是否算免疫相關"),
 "38073378": ("include", "immune_gene_signature", "4 個 IRG LASSO-Cox（PSMC1、RAC3、ROBO2、ITGB3），TCGA 訓練，GSE13507 驗證", "4", "GSE13507", ""),
 "39160525": ("include", "immune_checkpoint_gene_signature", "免疫檢查點基因分群後 LASSO-Cox 建 ICG signature，TCGA 訓練，GEO 驗證", "", "GEO", ""),
 "39430822": ("include_conditional", "immune_gene_set_score", "7 個 C7 免疫與 hallmark 基因集的 GSVA 分數 LASSO 模型，為基因集層級而非基因層級；可用 GSVA 加係數部分重現", "7 gene sets", "GEO", "計分方式為 GSVA，需另立類別"),
 "40249571": ("include_conditional", "immune_gene_signature_ML", "免疫相關 exosome 基因 signature，RSF+Enet 十種機器學習組合；若全文提供 Enet 係數可重現，否則部分重現", "", "GSE13507;GSE31684;GSE32894;GSE48276;IMvigor210;GSE91061;GSE78220", "需查全文確認最終模型是否為線性係數"),
 "40893939": ("exclude", "theme_necroptosis", "主題為 necroptosis 基因（排除標準 4）", "5", "GEO", ""),
 "32884943": ("include", "immune_gene_signature", "ImmPort 免疫基因 signature，TCGA 訓練；摘要未給基因數與外部驗證", "", "", "Biomed Res Int 大量撤稿，抽取前先查 retraction 狀態"),
 "33209669": ("include", "immune_gene_signature", "10 個 IRG LASSO-Cox 預後指標，TCGA 訓練，摘要報 AUC 0.711；無外部驗證", "10", "", ""),
 "33465047": ("include", "immune_gene_signature", "12 個 IRG signature，TCGA MIBC 訓練，基因清單在摘要；無外部驗證", "12", "", ""),
 "33962639": ("exclude", "theme_hypoxia", "主題為 hypoxia 基因（排除標準 4）", "7", "GEO", ""),
 "34362387": ("exclude", "theme_ferroptosis", "主題為 ferroptosis 基因（排除標準 4）", "4", "GEO", ""),
 "34976002": ("exclude", "single_gene", "單一基因 SORL1（排除標準 2）", "1", "GSE48075", ""),
 "35023971": ("include_conditional", "immune_hybrid", "autophagy 與免疫基因交集的 6 基因 LASSO-Cox 預後模型，另有 PCA 的 AI-score；只重現 6 基因 Cox 模型", "6", "GEO", "混合主題，請裁定"),
 "35958586": ("include", "immune_gene_signature", "EMT/代謝分群後的免疫相關 DEG 14 基因 LASSO-Cox，TCGA 訓練，GEO 驗證；起點為免疫基因集", "14", "GEO", ""),
 "35966309": ("exclude", "theme_pyroptosis", "主題為 pyroptosis 基因（排除標準 4）", "6", "", ""),
 "36030212": ("include", "immune_gene_signature", "免疫分型後 4 基因 signature（RBP1、OAS1、LRP1、AGER）LASSO，TCGA 訓練，GEO 驗證", "4", "GEO", ""),
 "36158580": ("exclude", "theme_metabolism", "主題為 hexosamine 生合成路徑 5 基因，GSVA 分數（排除標準 4）", "5", "GSE13507", ""),
 "36335813": ("include", "immune_gene_signature", "WGCNA 免疫相關模組 3 基因 RiskScore，TCGA 訓練，GSE13507/GSE48075/GSE32894 驗證", "3", "GSE13507;GSE48075;GSE32894", ""),
 "36387445": ("exclude", "theme_apoptosis", "主題為 apoptosis 基因（排除標準 4）", "17", "GEO", ""),
 "36421685": ("include", "immune_gene_signature", "免疫分型後 9 個預後免疫基因 IRPM，TCGA+GSE13507 聯合分析", "9", "GSE13507", "TCGA 與 GSE13507 聯合篩基因，GSE13507 非完全獨立驗證"),
 "36569221": ("exclude", "theme_pyroptosis", "主題為 pyroptosis 基因（排除標準 4）", "7", "", ""),
 "36814419": ("exclude", "theme_metabolism", "主題為能量代謝基因（排除標準 4）", "13", "", ""),
 "37625906": ("exclude", "not_new_signature", "使用既有 angiogenesis signature 與 TMB 做 ICI 分層，非 TCGA 訓練的新免疫 signature", "", "IMvigor210;UNC-108;ZSHS", "可作為 benchmark 比較用的既有 signature 來源"),
 "38172792": ("exclude", "theme_ferroptosis", "主題為 ferroptosis 基因（排除標準 4）", "", "GEO", ""),
 "38910160": ("include", "immune_checkpoint_gene_signature", "免疫檢查點基因分群後 9 基因模型（uni-Cox、LASSO、SVM、multi-Cox），TCGA 訓練，GEO 驗證", "9", "GEO", ""),
 "39473202": ("exclude", "theme_splicing", "主題為 alternative splicing 事件基因（排除標準 4）", "8", "", ""),
 "39613663": ("exclude", "theme_tumor_antigen", "主題為 mRNA 疫苗腫瘤抗原 signature（排除標準 4）", "14", "", "邊界案例"),
 "40057601": ("include_conditional", "immune_hybrid", "disulfidptosis 相關免疫基因 8 基因 LASSO-Cox，WGCNA 取免疫基因，TCGA 訓練，獨立世代驗證", "8", "獨立世代", "混合主題，請裁定"),
 "40376515": ("exclude", "theme_RBP", "主題為 RNA 結合蛋白基因（排除標準 4）", "9", "GEO", ""),
 "41190221": ("exclude", "theme_metabolism", "主題為鞘脂代謝基因（排除標準 4）", "8", "獨立世代", ""),
 "42585992": ("exclude", "not_transcriptomic", "H&E 影像計算病理 signature，非基因表現模型", "", "多中心", ""),
 "33456631": ("include", "immune_gene_signature", "2 個免疫相關基因（NR2F6、AHNAK）signature，TCGA MIBC 訓練；無外部驗證", "2", "", ""),
 "33711453": ("include", "immune_gene_signature", "8 個 IRG 風險模型，TCGA 訓練；摘要未給基因清單", "8", "", ""),
 "34301456": ("exclude", "not_TCGA_trained", "Decipher 平台既有 Immune190 signature 應用於臨床世代，非 TCGA 訓練的新 signature", "190", "PURE-01;MOL", "可作為既有 signature 比較來源"),
 "35251177": ("exclude", "no_risk_score", "m6A 調控因子分群後找出 PGM1、ENO1 兩個生物標記，未建構多基因 risk score（不符納入標準 4）", "2", "", "J Oncol（Hindawi）撤稿風險"),
 "35725413": ("include", "immune_gene_signature", "蛋白質體學挑出 13 個免疫相關蛋白對應基因後於 TCGA 建 IRPS，E-MTAB-4321 與自有世代驗證", "≤13", "E-MTAB-4321;自有世代", ""),
 "36206128": ("exclude", "single_gene", "單一基因 RB1 突變（排除標準 2）", "1", "ICGC", ""),
 "36263004": ("exclude", "single_gene", "單一基因 GXYLT2（排除標準 2）", "1", "", ""),
 "36873527": ("exclude", "theme_DNA_repair", "主題為 DNA 損傷修復基因（排除標準 4）", "7", "GEO", ""),
 "37301098": ("include", "immune_gene_signature", "FGFR3 突變相關免疫基因 FIPS 模型，TCGA 訓練，GEO 與自有組織晶片驗證", "", "GEO;自有世代", ""),
 "37740848": ("include", "immune_gene_signature", "16 個免疫相關 mRNA 加 1 個 lncRNA signature，TCGA 訓練，基因清單在摘要；lncRNA 在 array 世代可能缺失，適用 20% 缺失規則", "17", "", ""),
 "39507864": ("exclude", "theme_cuproptosis", "主題為 cuproptosis 基因（排除標準 4）", "", "", ""),
 "40183970": ("exclude", "lncRNA", "6 個 lncRNA 模型（排除標準 3），移至 lncRNA 補充清單", "6", "", ""),
 "40442298": ("exclude", "theme_disulfide", "主題為二硫鍵相關基因，十種機器學習 StepCox（排除標準 4）", "", "四個驗證世代", "邊界案例"),
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--date", default="20260920")
    args = ap.parse_args()
    core = list(csv.DictReader(open(os.path.join(LIT, "screening_v1_coreB_20260920.csv"), encoding="utf-8", newline="")))
    missing = [r["pmid"] for r in core if r["pmid"] not in D]
    extra = [p for p in D if p not in {r["pmid"] for r in core}]
    assert not missing and not extra, (missing, extra)
    fields = ["pmid", "year", "first_author", "journal", "title", "doi", "priority_score",
              "claude_decision", "category", "reason", "n_genes", "ext_cohorts", "flag", "user_decision"]
    out = os.path.join(LIT, f"screening_v2_{args.date}.csv")
    order = {"include": 0, "include_conditional": 1, "exclude": 2}
    rows = []
    for r in core:
        d = D[r["pmid"]]
        rows.append({"pmid": r["pmid"], "year": r["year"], "first_author": r["first_author"], "journal": r["journal"],
                     "title": r["title"], "doi": r["doi"], "priority_score": r["priority_score"],
                     "claude_decision": d[0], "category": d[1], "reason": d[2], "n_genes": d[3],
                     "ext_cohorts": d[4], "flag": d[5], "user_decision": ""})
    rows.sort(key=lambda x: (order[x["claude_decision"]], x["category"], x["year"]))
    with open(out, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        w.writerows(rows)
    print(out)
    print(Counter(r["claude_decision"] for r in rows))
    print(Counter(r["category"] for r in rows))


if __name__ == "__main__":
    main()
