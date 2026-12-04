# -*- coding: utf-8 -*-
"""
路線 C 補漏池篩選：嚴格 A（159）扣除核心 B（65）的 94 篇，Claude 逐篇讀標題摘要。
目的：補回標題沒用「immune-related signature」等字眼、但本質為免疫基因集起點的 signature。
標準同研究計畫 v2 第五節；輸出 literature/screening_pool_<date>.csv。
執行：python scripts/03_screen_pool_decisions.py [--date 20260920]
"""
import argparse
import csv
import os
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
LIT = os.path.join(os.path.dirname(HERE), "literature")

# pmid: (decision, category, reason, n_genes, ext_cohorts, flag)
D = {
 # ---- 補回：免疫基因集起點 ----
 "33937319": ("include", "immune_gene_pair", "ImmPort 免疫基因對 IRGP signature，LASSO-Cox；訓練集為 TCGA+GSE13507+GSE31684 合併", "", "ICI microarray", "訓練集合併 GEO，GSE13507 與 GSE31684 不能算獨立驗證"),
 "32096345": ("include", "immune_gene_signature", "免疫浸潤分群後 DEG 的 9 基因 TIM signature，LASSO-Cox，TCGA MIBC 訓練，IMvigor210 驗證", "9", "IMvigor210", ""),
 "33048468": ("include", "immune_gene_signature", "ImmPort 免疫基因 6 基因 LASSO-Cox，TCGA 訓練，GSE13507 驗證，基因清單在摘要", "6", "GSE13507", ""),
 "33323544": ("include", "immune_gene_signature", "TP53 突變狀態相關免疫基因 IPM，LASSO，TCGA MIBC 訓練，GEO 驗證", "", "GEO", ""),
 "33391264": ("include", "immune_gene_signature", "TP53 相關差異表現免疫基因 3 基因 TIPS（ORM1、PTHLH、CTSE），TCGA MIBC 訓練，GEO 驗證", "3", "GEO", ""),
 "34899849": ("include", "immune_gene_pair", "ImmPort 45 組免疫基因對 signature，TCGA MIBC 訓練，GEO 與 IMvigor210 驗證", "45 pairs", "GEO;IMvigor210", ""),
 "32570217": ("include", "immune_gene_signature", "免疫功能相關基因 IFRG 16 基因風險分數，TCGA 訓練，基因清單在摘要；無外部驗證", "16", "", ""),
 "32763782": ("include", "immune_gene_signature", "10 個免疫系統基因公式，TCGA 訓練，GSE13507 與 GSE32894 驗證，基因清單在摘要", "10", "GSE13507;GSE32894", ""),
 "34530089": ("include", "immune_gene_signature", "ImmPort 差異表現免疫基因 15 hub 基因 LASSO-Cox，TCGA 訓練；僅內部驗證", "15", "", ""),
 "35251120": ("include", "immune_gene_signature", "ImmPort 交集 DEG 的 5 基因模型（AHNAK、OAS1、NGF、PPY、SCG2），TCGA 訓練", "5", "", ""),
 "36978709": ("include", "immune_gene_signature", "luminal/basal 分型差異表現免疫基因 IPS，TCGA 訓練，四個 GEO 驗證", "", "GSE32894;GSE31684;GSE13507;GSE48277", ""),
 "38229504": ("include", "immune_gene_signature", "免疫細胞浸潤 WGCNA 模組 4 基因 LASSO-Cox，TCGA 訓練", "4", "", "中文期刊（浙江大學學報醫學版），全文需中文閱讀"),
 "36685901": ("include", "immune_gene_signature", "IFN-γ 相關 signature，TCGA 訓練，IMvigor210 等四個 ICI 世代與湘雅世代驗證", "", "IMvigor210;Xiangya", "摘要未給基因數與建模方法，需查全文"),
 "36973645": ("include", "immune_cell_related", "腫瘤浸潤淋巴球相關基因 5 hub 基因模型，TCGA 訓練，GEO 驗證", "5", "GEO", ""),
 "37578544": ("include", "immune_cell_related", "CIBERSORT CD8+ T 細胞相關基因 LASSO-Cox 模型，TCGA 訓練，外部與真實世界 ICI 世代驗證", "", "GEO;真實世界", ""),
 "41337795": ("include", "immune_cell_related", "NK 細胞相關 8 基因多變項 Cox，TCGA 訓練", "8", "", ""),
 "38789872": ("include", "immune_cell_related", "T 細胞增殖調控基因 13 基因 LASSO-Cox，TCGA 訓練，兩個 GEO 與 IMvigor210 驗證", "13", "GEO;IMvigor210", ""),
 "37244876": ("include", "immune_cell_related", "單細胞 T 細胞標記基因 7 基因 signature，TCGA 訓練，GEO 驗證，IMvigor210 分析", "7", "GEO;IMvigor210", ""),
 "40662745": ("include", "immune_cell_related", "骨髓細胞分化相關 6 基因 LASSO-Cox，TCGA 訓練，GEO 驗證", "6", "GEO", ""),
 "36527532": ("include", "immune_cell_related", "B 細胞衰老相關基因，LASSO+RF 篩選後 2 基因多變項 Cox（GNG11、ID1），TCGA 訓練，三個 GEO 與 IMvigor210 驗證", "2", "GEO x3;IMvigor210", ""),
 "37423913": ("include", "immune_cell_related", "巨噬細胞衰老相關 3 基因 Cox，TCGA 訓練，三個 GEO 與 IMvigor210 驗證", "3", "GEO x3;IMvigor210", ""),
 "38848880": ("include", "immune_gene_pair", "B 細胞耗竭相關 4 組基因對 signature，TCGA 訓練，四個 GEO 與 IMvigor210 驗證", "4 pairs", "GSE5287;GSE13507;GSE31684;GSE32894;IMvigor210", ""),
 "37379131": ("include", "immune_gene_pair", "B 細胞相關 5 組基因對 signature，TCGA 訓練，三個 GEO 與兩個 ICI 世代驗證", "5 pairs", "GEO x3;ICI x2", ""),
 "35280438": ("include", "immune_gene_pair", "免疫衰老相關 8 組基因對 signature，TCGA 訓練，GSE13507、GSE32894 與 IMvigor210 驗證", "8 pairs", "GSE13507;GSE32894;IMvigor210", ""),
 # ---- 補回（條件）：免疫微環境相關基因起點 ----
 "34112144": ("include_conditional", "TME_derived", "ESTIMATE 免疫/基質分數 WGCNA 模組 7 基因 LASSO-Cox，TCGA 訓練，基因清單在摘要", "7", "", "起點為 TME 模組而非免疫基因集"),
 "35299749": ("include_conditional", "TME_derived", "TME 相關基因 NMF 分型後 8 基因 LASSO，TCGA 訓練，基因清單在摘要", "8", "", "起點為 TME 相關基因"),
 "36147509": ("include_conditional", "TME_derived", "TME 相關基因 10 基因 LASSO-Cox，TCGA 訓練，mUC ICI 世代驗證，基因清單在摘要", "10", "mUC ICI", "起點為 TME 相關基因"),
 "35646934": ("include_conditional", "TME_derived", "ImmuneScore 高低分群 DEG 的 2 基因 LASSO-Cox（CD96、IBSP），TCGA 訓練", "2", "", "起點為 ESTIMATE 免疫分數"),
 "37965307": ("include_conditional", "TME_derived", "MSigDB TME 相關基因 LASSO-Cox signature，TCGA 訓練，GEO 與 IMvigor210 等 ICI 世代驗證", "", "GEO;IMvigor210;GSE111636;GSE176307", "起點為 TME 基因集"),
 "35309900": ("include_conditional", "inflammatory_response", "發炎反應相關基因 7 基因 LASSO-Cox，TCGA 訓練，GSE32894 驗證，基因清單在摘要", "7", "GSE32894", "發炎反應基因集是否算免疫基因集，請裁定"),
 "38216619": ("include_conditional", "inflammatory_response", "發炎相關 6 基因 LASSO-Cox，TCGA 訓練，基因清單在摘要", "6", "", "發炎反應基因集是否算免疫基因集，請裁定"),
 "37063886": ("include_conditional", "immune_cell_related_ML", "免疫細胞浸潤相關 mRNA，101 種機器學習組合建 IRS，TCGA 訓練，八個 GEO 與 13 個 ICI 世代驗證", "", "GEO x8;ICI x13", "需查全文確認最終模型是否有線性係數"),
 # ---- 排除：非免疫主題（排除標準 4）----
 "36506302": ("exclude", "theme_cuproptosis", "cuproptosis 基因 signature", "", "", ""),
 "36620542": ("exclude", "theme_copper", "銅相關基因 14 基因 signature", "14", "GEO", ""),
 "34484235": ("exclude", "theme_hypoxia", "hypoxia 基因 risk score", "", "GEO x2;Xiangya", ""),
 "34765313": ("exclude", "theme_hypoxia", "hypoxia 基因模型", "", "GSE32894", ""),
 "34975891": ("exclude", "theme_TGFb", "TGF-β 路徑基因 risk score", "", "GEO;Xiangya", ""),
 "35174161": ("exclude", "theme_TNF_not_reproducible", "TNF 家族分群 DEG 22 基因，最終採隨機存活森林模型，無線性係數", "22", "GSE13507;GSE32894;Xiangya", "邊界案例：TNF 家族屬免疫，但 RSF 模型不可重現"),
 "37747262": ("exclude", "not_TCGA_trained", "補體凝血路徑 signature 以 IMvigor210 訓練，TCGA 僅作陰性對照", "", "IMvigor210", ""),
 "35559013": ("exclude", "not_TCGA_trained", "同源重組相關 signature 以 IMvigor210 訓練", "6", "IMvigor210", ""),
 "37124622": ("exclude", "not_TCGA_trained", "RNA 修飾 writers 模型以 meta-GEO 訓練，TCGA 僅驗證", "14", "meta-GEO", ""),
 "39033098": ("exclude", "not_TCGA_trained", "腫瘤特異 T 細胞 signature 由單細胞與 ICI 世代建構，TCGA 僅作相關性分析", "5", "ICI x3", "邊界案例：主題為免疫但非 TCGA 訓練"),
 "38023241": ("exclude", "theme_ICD", "免疫原性細胞死亡基因 signature（細胞死亡主題）", "", "GEO", "邊界案例：ICD 屬細胞死亡主題"),
 "39697740": ("exclude", "theme_ICD", "免疫原性細胞死亡 7 基因 LASSO", "7", "GEO", "邊界案例"),
 "37593621": ("exclude", "theme_ICD", "免疫原性細胞死亡分型 DEG 的 LASSO 模型", "", "外部", "邊界案例"),
 "40330458": ("exclude", "theme_ICD", "免疫原性細胞死亡多組學 ICDRS 8 基因", "8", "GSE13507", "邊界案例"),
 "35127296": ("exclude", "theme_general_DEG", "RRA 整合 DEG 的 8-mRNA signature，起點非免疫基因集，摘要自稱免疫相關", "8", "GSE13507;IMvigor210", "邊界案例：自稱 immune-related 但起點為一般 DEG"),
 "40696737": ("exclude", "theme_general_DEG", "TCGA DEG 的 7 基因 LASSO，起點非免疫基因集", "7", "GSE13507", "邊界案例"),
 "34708131": ("exclude", "theme_general_DEG", "5 基因模型起點未述明為免疫基因集，主要探討 TNFRSF14", "5", "GSE13507;GSE32894;IMvigor210", "邊界案例：基因偏免疫但建構起點不明"),
 "36225190": ("exclude", "theme_general_DEG", "WGCNA 與多資料庫 DEG 的 8 基因模型，標題 TME 但起點非免疫基因集", "8", "", ""),
 "39151107": ("exclude", "theme_general_DEG", "單細胞腫瘤 vs 正常 DEG 的 8 基因模型，起點非免疫基因集", "8", "GSE31684;GSE13507;GSE32894", ""),
 "34093942": ("exclude", "no_risk_score", "ESTIMATE 分群後找 9 個預後基因，未建構加權 risk score", "9", "GSE13507", ""),
 "40012053": ("exclude", "no_risk_score", "免疫蛋白酶體三個次單元高低表現，非多基因 risk score", "3", "IMvigor210;CQUCH", ""),
 "34104539": ("exclude", "no_risk_score", "TLS signature 免疫分型六類，非 risk score 模型", "", "", ""),
 "40959568": ("exclude", "single_gene", "主軸為單一基因 FAM174B，機器學習免疫 signature 為附帶", "1", "IMvigor210", ""),
 "39769061": ("exclude", "not_human_training", "小鼠 Gstt2 模型衍生 11 基因，非 TCGA 訓練", "11", "", ""),
 "36777726": ("exclude", "lncRNA", "鉑類抗藥相關 lncRNA 模型", "8", "", ""),
 "36902193": ("exclude", "theme_stemness", "幹性相關 signature", "", "IMvigor210", ""),
 "37588995": ("exclude", "theme_GPCR", "G 蛋白偶聯受體基因 15 基因", "15", "GSE160693", ""),
 "37818187": ("exclude", "theme_glycosylation", "醣基化基因 risk score", "", "多個", ""),
 "39095785": ("exclude", "theme_glycosylation", "醣基轉移酶 risk score", "", "GSE48075;Xiangya", ""),
 "39100839": ("exclude", "theme_ITH", "腫瘤內異質性機器學習 signature", "", "多個", ""),
 "39280688": ("exclude", "theme_platelet", "血小板相關機器學習 signature", "", "多個", ""),
 "37214475": ("exclude", "theme_platelet", "血小板 risk score", "", "GSE32894;Xiangya", ""),
 "39363008": ("exclude", "theme_PCD", "程序性細胞死亡 15 型 signature", "", "多個", ""),
 "39382729": ("exclude", "theme_basement_membrane", "基底膜基因機器學習 signature", "", "多個", ""),
 "42295562": ("exclude", "theme_basement_membrane", "基底膜 7 mRNA signature，終點為復發", "7", "GEO", ""),
 "41533176": ("exclude", "theme_basement_membrane", "轉移-基底膜 6 基因模型", "6", "GEO", ""),
 "41252049": ("exclude", "theme_mitochondria", "粒線體相關 6 基因", "6", "GEO", ""),
 "42436798": ("exclude", "theme_mitophagy", "粒線體自噬 5 基因", "5", "GSE32894;GSE31684", ""),
 "39692922": ("exclude", "theme_metabolism", "脂質代謝 8 基因", "8", "GEO", ""),
 "39867879": ("exclude", "theme_metabolism", "醣解 18 基因，訓練集為 TCGA+GEO 合併", "18", "IMvigor210;GSE32894;GSE48276;GSE48075", ""),
 "37676513": ("exclude", "theme_metabolism", "葉酸代謝 3 基因", "3", "GEO x3;IMvigor210", ""),
 "36911676": ("exclude", "theme_metabolism", "麩醯胺代謝 8 基因 GMII", "8", "多個", ""),
 "40735323": ("exclude", "theme_lactylation", "乳酸化 9 基因", "9", "GSE13507", ""),
 "41507856": ("exclude", "theme_palmitoylation", "棕櫚醯化 9 基因", "9", "GSE13507", ""),
 "40767885": ("exclude", "theme_collagen", "膠原蛋白基因 nomogram", "8", "GEO", ""),
 "39503984": ("exclude", "theme_CAF", "CAF 相關 5 基因", "5", "E-MTAB-4321", ""),
 "39216004": ("exclude", "theme_CAF", "晝夜節律分群後纖維母細胞 5 基因", "5", "GEO", ""),
 "41634289": ("exclude", "theme_CAF", "單細胞纖維母細胞標記基因模型", "", "", ""),
 "36312898": ("exclude", "theme_CAF", "纖維母細胞血清反應 CRS 模型", "", "", ""),
 "38429911": ("exclude", "theme_endothelial", "內皮細胞相關 ECPI", "", "GEO", ""),
 "39664392": ("exclude", "theme_anoikis", "anoikis 3 基因", "3", "", ""),
 "38341586": ("exclude", "theme_anoikis", "anoikis 4 基因 Ascore", "4", "IMvigor210;Gulou", ""),
 "39744172": ("exclude", "theme_HPV", "HPV 相關 13 基因", "13", "GEO", ""),
 "38735911": ("exclude", "theme_cell_cycle", "細胞週期 3 基因", "3", "GEO", ""),
 "38481865": ("exclude", "theme_aging", "老化相關 5 基因", "5", "", ""),
 "40642086": ("exclude", "theme_senescence", "衰老相關 SIM，起點為真實世界 ICI 定序 DEG", "", "三個", ""),
 "35004850": ("exclude", "theme_UPR", "未折疊蛋白反應 12 基因", "12", "三個", ""),
 "35243106": ("exclude", "theme_splicing", "選擇性剪接事件 7 事件 signature", "7", "", ""),
 "34862329": ("exclude", "theme_circadian", "晝夜節律基因對 signature", "", "GSE32894;IMvigor210", ""),
 "40016750": ("exclude", "theme_E3_ligase", "E3 泛素連接酶相關模型", "", "", ""),
 "42440183": ("exclude", "theme_epithelial_plasticity", "上皮可塑性 Ridge 模型", "", "GSE32894;GSE13507", ""),
 "41162406": ("exclude", "theme_coagulation", "凝血相關基因診斷與預後 signature", "", "", ""),
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--date", default="20260920")
    args = ap.parse_args()
    core = {r["pmid"] for r in csv.DictReader(open(os.path.join(LIT, "screening_v1_coreB_20260920.csv"), encoding="utf-8", newline=""))}
    pool = [r for r in csv.DictReader(open(os.path.join(LIT, "screening_v1_strictA_20260920.csv"), encoding="utf-8", newline="")) if r["pmid"] not in core]
    missing = [r["pmid"] for r in pool if r["pmid"] not in D]
    extra = [p for p in D if p not in {r["pmid"] for r in pool}]
    assert not missing and not extra, (missing, extra)
    fields = ["pmid", "year", "first_author", "journal", "title", "doi", "priority_score",
              "claude_decision", "category", "reason", "n_genes", "ext_cohorts", "flag", "user_decision"]
    order = {"include": 0, "include_conditional": 1, "exclude": 2}
    rows = []
    for r in pool:
        d = D[r["pmid"]]
        rows.append({"pmid": r["pmid"], "year": r["year"], "first_author": r["first_author"], "journal": r["journal"],
                     "title": r["title"], "doi": r["doi"], "priority_score": r["priority_score"],
                     "claude_decision": d[0], "category": d[1], "reason": d[2], "n_genes": d[3],
                     "ext_cohorts": d[4], "flag": d[5], "user_decision": ""})
    rows.sort(key=lambda x: (order[x["claude_decision"]], x["category"], x["year"]))
    out = os.path.join(LIT, f"screening_pool_{args.date}.csv")
    with open(out, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        w.writerows(rows)
    print(out, len(rows))
    print(Counter(r["claude_decision"] for r in rows))
    print(Counter(r["category"] for r in rows if r["claude_decision"] != "exclude"))


if __name__ == "__main__":
    main()
