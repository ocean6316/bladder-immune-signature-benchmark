# 12b_figures.R — 論文主圖 Figure 1 到 8（設計 v2.1 第六節）
# 只讀前面各步驟的結果檔，不重算統計量；主版 z-score、完整係數、去重複（保留 Tang_2020_32763782）。
#   2026-10-03 依 CSBJ 圖格式規定改版：serif 字型、無格線、面板標籤 (a)(b)、不用灰階填色、面板內標題移到圖說、符號 ≥ 6 pt；
#   新增 Fig 1 研究設計流程圖（期刊建議 Methods 第一節附流程圖），原 Fig 1–8 依序改為 Fig 2–9。
#   Fig 1 研究設計流程圖
#   Fig 2 PRISMA（含可計分、可評估、主分析分母層）
#   Fig 2 Uno C 熱圖：TCGA 灰階分區 + 5 個預後世代；非獨立格遮蔽；標記優於 N2 第 95 百分位與重現；下方列臨床基線與 T-effector
#   Fig 3 pooled 校正 HR forest plot：primary 層（主）、MIBC 層、NMIBC 層（UROMOL）
#   Fig 4 觀察重現數 vs N2 校準的偶然分布；48 種內建設定的觀察 vs 偶然預期
#   Fig 5 ICI response AUC 與 ΔAUC vs T-effector
#   Fig 6 原文報告值 vs 重評（同世代、新世代分面）
#   Fig 7 品質總分 vs 重現世代數；各項與重現的 Spearman
#   Fig 8 核心基因、兩兩相關熱圖（GSE31684）、consensus score
# 用法：Rscript 12b_figures.R <date>
# 輸出：results/figures/Figure<k>_<name>_<date>.pdf 與 .png（300 dpi）
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(ggplot2); library(patchwork); library(ComplexHeatmap); library(circlize); library(grid); library(scales) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"
D <- "20260929"; D2 <- "20261003"; DUP <- "Jiang_2020_32884943"; VR <- "zscore"
# 2026-10-22：環境變數 FIG_STYLE=commsbio → Communications Biology 版（Arial、面板小寫 a, b、輸出 results/figures/commsbio/）；未設定時與原版相同
CB <- identical(Sys.getenv("FIG_STYLE"), "commsbio")
# 2026-11-24：FIG_STYLE=hg → Human Genomics 版（無襯線、面板大寫 A, B 不加括號、Fig 3 列標記圖例改畫符號、Fig 4B 計分版本改白話；輸出 results/figures/hg/）；未設定與 commsbio 時輸出不變
HG <- Sys.getenv("FIG_STYLE") %in% c("hg", "do")
# 2026-11-27：FIG_STYLE=do → Discover Oncology 版：內容同 hg，只把面板改成小寫 a, b（官方規定），輸出 results/figures/do/
DO <- identical(Sys.getenv("FIG_STYLE"), "do")
FDIR <- if (CB) "results/figures/commsbio" else if (DO) "results/figures/do" else if (HG) "results/figures/hg" else "results/figures"
dir.create(FDIR, showWarnings = FALSE, recursive = TRUE)
lab <- function(sid) sub("^(.+)_([0-9]{4})_([0-9]+)$", "\\1 \\2 (\\3)", sid)
coh_lab <- c(GSE31684 = "GSE31684\nMIBC, OS", GSE48075 = "GSE48075\nMIBC, OS", GSE32894 = "GSE32894\nmixed, DSS", GSE13507_all = "GSE13507\nmixed, CSS", UROMOL = "UROMOL\nNMIBC, PFS")
FF <- if (CB || HG) "sans" else "serif"   # sans 在 Windows cairo 對應 Arial；直接寫 "Arial" 會讓 ComplexHeatmap 量錯字寬、左側列標題被裁掉
th <- theme_bw(base_size = 8, base_family = FF) + theme(panel.grid = element_blank(), strip.background = element_rect(fill = "#DEEBF7", colour = NA),
                                                       plot.tag = element_text(face = "bold", size = 10))
update_geom_defaults("text", list(family = FF)); update_geom_defaults("label", list(family = FF))
TAG <- if (CB || DO) plot_annotation(tag_levels = "a") else if (HG) plot_annotation(tag_levels = "A") else plot_annotation(tag_levels = "A", tag_prefix = "(", tag_suffix = ")")   # CSBJ／NC 版大寫 (A)、(B)；Communications Biology 版小寫 a, b
PS <- 2.1   # 符號約 6 pt
hg <- function(old, new) if (HG) new else old   # 2026-11-24：HG 版圖上文字改白話（不出現 H、N、tier、scope-consistent、transportability、core／recovery set）
save2 <- function(p, name, w, h) {
  f <- sprintf("%s/%s_%s", FDIR, name, date)
  ggsave(paste0(f, ".pdf"), p, width = w, height = h, units = "mm", device = cairo_pdf)
  ggsave(paste0(f, ".png"), p, width = w, height = h, units = "mm", dpi = 300, bg = "white")
}
save_grid <- function(fun, name, w, h) {
  f <- sprintf("%s/%s_%s", FDIR, name, date)
  cairo_pdf(paste0(f, ".pdf"), width = w / 25.4, height = h / 25.4); fun(); invisible(dev.off())
  png(paste0(f, ".png"), width = w / 25.4, height = h / 25.4, units = "in", res = 300, bg = "white"); fun(); invisible(dev.off())
}

perf <- fread(sprintf("results/step2_performance_%s.csv", D))[variant == VR]
scope <- fread(sprintf("results/signature_scope_%s.csv", D))
idx <- fread("signatures/signature_index.csv", colClasses = list(character = "pmid"))
pr <- fread("literature/prisma_counts_20260920.csv"); P <- setNames(pr$n, pr$item)
sc <- fread(sprintf("results/step4_signature_calls_%s.csv", D))[variant == VR & signature_id != DUP]

## Figure 1 研究設計 -----------------------------------------------------------
bx <- function(x, y, w, h, txt, fill = "white", face = "plain") list(data.table(x = x, y = y, w = w, h = h, txt = txt, fill = fill, face = face))
D1 <- rbindlist(c(
  bx(0.5, 0.94, 0.80, 0.075, "Systematic search of PubMed (2018–2026): 597 records screened, 64 immune-related prognostic signature papers included", "#DEEBF7"),
  bx(0.5, 0.815, 0.80, 0.09, hg("Extraction and quality control: genes, coefficients, claimed scope, cohort-independence flags\nTiers: complete coefficients 55, approximate 5 · fidelity check in TCGA-BLCA · blinded second extraction", "Extraction and quality control: genes, coefficients, claimed population, cohort-independence flags\nComplete coefficients 55, approximated 5 · fidelity check in TCGA-BLCA · blinded second extraction"), "#DEEBF7"),
  bx(0.5, 0.69, 0.80, 0.07, "Uniform scoring in every cohort: z-score weighted sum (main) or centring only; ≤ 20% missing genes", "#DEEBF7"),
  bx(0.115, 0.53, 0.21, 0.13, "Training cohort\nTCGA-BLCA\n(fidelity and reported\nvs re-evaluated only)", "#FFF7BC"),
  bx(0.37, 0.53, 0.27, 0.13, hg("Scope-consistent independent\nvalidation cohorts\nMIBC: GSE31684, GSE48075\nMixed: GSE32894, GSE13507", "Independent cohorts matching\nthe claimed population\nMIBC: GSE31684, GSE48075\nMixed: GSE32894, GSE13507"), "#FDD0A2"),
  bx(0.625, 0.53, 0.20, 0.13, hg("Transportability\nUROMOL (NMIBC)", "Separate NMIBC cohort\nUROMOL"), "#FDD0A2"),
  bx(0.865, 0.53, 0.24, 0.13, "ICI-treated\nIMvigor210, GSE176307\n\nExploratory\nGSE87304 (no survival)", "#FDD0A2"),
  bx(0.13, 0.25, 0.24, 0.27, hg("Primary (H1, H2)\n\nUno C, adjusted HR per SD\n\nRandom gene-set nulls\nN1, N2 (primary), N3;\n1,000 sets each\n\nThree-criterion reproduction\nrule with chance calibration\n\nPooled stratified Cox", "Primary\n\nUno C, adjusted HR per SD\n\nRandom gene sets\n(three types,\n1,000 sets each)\n\nThree-criterion reproduction\nrule with chance calibration\n\nPooled stratified Cox"), "#C7E9C0", "bold"),
  bx(0.38, 0.25, 0.24, 0.27, hg("Secondary (H3, H4)\n\nICI response AUC versus\nT-effector\n\nIncrement over clinical\nbaseline\n\nReported versus re-evaluated\nperformance\n\nReporting quality", "Secondary\n\nICI response AUC versus\nT-effector\n\nReporting quality\n\nAdditional\n\nIncrement over clinical\nbaseline\n\nReported versus\nre-evaluated performance"), "#C7E9C0", "bold"),   # 2026-11-24 HG 審查 C1：Methods 的 secondary 只有 H3、H4，另兩項改標 Additional
  bx(0.63, 0.25, 0.24, 0.27, hg("Exploratory\n\nScore concordance\n\nCore genes and\nconsensus score\n\nGSE87304 subtypes\nand clinical T stage", "Exploratory\n\nScore concordance\n\nCore genes and\nconsensus score\n\nGSE87304 subtypes\nand clinical T stage\n\nComponent protocol:\nopposing components"), "#C7E9C0", "bold"),   # HG 審查 C1：補成分計畫
  bx(0.875, 0.25, 0.22, 0.27, hg("Robustness\n\n16 one-at-a-time\nsensitivity versions\n\nH1 and H2 robust if\nunchanged in ≥ 80%", "Robustness\n\n16 one-at-a-time\nsensitivity versions\n\nPrimary conclusions robust\nif unchanged in ≥ 80%"), "#C7E9C0", "bold")))
ar1 <- data.table(x = 0.5, y0 = c(0.9025, 0.77), y1 = c(0.86, 0.725))
p0 <- ggplot() + geom_rect(data = D1, aes(xmin = x - w / 2, xmax = x + w / 2, ymin = y - h / 2, ymax = y + h / 2, fill = I(fill)), colour = "black", linewidth = 0.3) +
  geom_text(data = D1, aes(x, y, label = txt), size = 2.3, lineheight = 0.92, family = FF) +
  geom_segment(data = ar1, aes(x = x, xend = x, y = y0, yend = y1), arrow = arrow(length = unit(1.3, "mm"), type = "closed"), linewidth = 0.4) +
  geom_segment(aes(x = 0.5, xend = 0.5, y = 0.655, yend = 0.625), linewidth = 0.4) +
  geom_segment(aes(x = 0.115, xend = 0.865, y = 0.625, yend = 0.625), linewidth = 0.4) +
  geom_segment(aes(x = c(0.115, 0.37, 0.625, 0.865), xend = c(0.115, 0.37, 0.625, 0.865), y = 0.625, yend = 0.595), arrow = arrow(length = unit(1.3, "mm"), type = "closed"), linewidth = 0.4) +
  geom_segment(aes(x = c(0.37, 0.625, 0.865), xend = c(0.37, 0.625, 0.865), y = 0.465, yend = 0.425), linewidth = 0.4) +
  geom_segment(aes(x = 0.13, xend = 0.875, y = 0.425, yend = 0.425), linewidth = 0.4) +
  geom_segment(aes(x = c(0.13, 0.38, 0.63, 0.875), xend = c(0.13, 0.38, 0.63, 0.875), y = 0.425, yend = 0.385), arrow = arrow(length = unit(1.3, "mm"), type = "closed"), linewidth = 0.4) +
  coord_cartesian(xlim = c(0, 1), ylim = c(0.1, 0.99), expand = FALSE) + theme_void(base_family = FF)
save2(p0, "Figure1_study_design", 180, 150)

## Figure 2 PRISMA -----------------------------------------------------------
n_tier <- scope[, .N, by = tier]; nt <- setNames(n_tier$N, n_tier$tier)
n_main_any <- uniqueN(perf[tier == "complete" & signature_id != DUP, signature_id])   # 完整係數去重複
n_judged <- nrow(sc)
stopifnot(P[["final_include_total"]] == nrow(idx))
box <- data.table(
  id = c("id", "r1", "mrna", "strict", "core", "pool", "inc", "gene", "eval", "comp", "main"),
  x = c(0.38, 0.38, 0.38, 0.38, 0.22, 0.50, 0.38, 0.38, 0.38, 0.38, 0.38),
  y = c(0.96, 0.85, 0.74, 0.63, 0.52, 0.52, 0.41, 0.31, 0.21, 0.11, 0.02),
  txt = c(sprintf("Records identified in PubMed\n(from 1 Jan 2018; searched 19 Sep 2026)\nn = %d", P[["records_identified_pubmed"]]),
          sprintf("Records after rule-based screening\nn = %d", P[["round1_remaining"]]),
          sprintf("mRNA signature records\nn = %d", P[["round1_remaining_mRNA"]]),
          sprintf(hg("Immune and model terms in title\n(strict set) n = %d", "Immune and model terms in title\nn = %d"), P[["strictA_mRNA_immune_title_model_title"]]),
          sprintf(hg("Core set\nn = %d", "Immune signature\nnamed in title, n = %d"), P[["coreB_explicit_immune_signature_title"]]),
          sprintf(hg("Recovery set\nn = %d", "Other titles\nn = %d"), P[["round2_pool_screened"]]),
          sprintf(hg("Signatures included for extraction\nn = %d (core %d, recovery %d)", "Signatures included for extraction\nn = %d (named in title %d, other %d)"), P[["final_include_total"]], P[["final_include_from_coreB"]], P[["final_include_from_pool"]]),
          sprintf("Gene list available (scorable)\nn = %d", nrow(idx) - nt[["not_evaluable"]]),
          sprintf("Evaluable signatures\nn = %d", nt[["complete"]] + nt[["approx"]]),
          sprintf(hg("Complete-coefficient tier\nn = %d (%d after removing 1 duplicate)", "Complete coefficients\nn = %d (%d after removing 1 duplicate)"), nt[["complete"]], nt[["complete"]] - 1),
          sprintf(hg("Main analysis (H1, H2 denominator):\n≥ 1 scope-consistent independent cohort\nn = %d", "Main analysis:\n≥ 1 eligible cohort\nn = %d"), n_judged)),
  w = c(0.36, 0.36, 0.36, 0.36, 0.20, 0.20, 0.42, 0.36, 0.36, 0.42, 0.46), h = c(0.075, 0.055, 0.055, 0.06, 0.055, 0.055, 0.06, 0.06, 0.055, 0.06, 0.075))
side <- data.table(
  x = c(0.80, 0.80, 0.80, 0.80, 0.80, 0.80, 0.80, 0.80),
  y = c(0.905, 0.795, 0.685, 0.455, 0.455, 0.26, 0.16, 0.065),
  txt = c(sprintf("Excluded by rule-based filter, n = %d\n(not bladder %d; pan-cancer %d; publication type %d;\nno signature term %d; single-cell focus %d; no immune term %d)",
                  P[["round1_excluded_total"]], P[["round1_excluded_title_not_bladder"]], P[["round1_excluded_pan-cancer_title"]], P[["round1_excluded_pubtype"]],
                  P[["round1_excluded_no_signature_term"]], P[["round1_excluded_scRNA_focus"]], P[["round1_excluded_no_immune_term"]]),
          sprintf("Set aside (non-mRNA): lncRNA %d,\nmethylation %d, miRNA %d", P[["round1_remaining_lncRNA"]], P[["round1_remaining_methylation"]], P[["round1_remaining_miRNA"]]),
          sprintf("Excluded: title without immune\nand model terms, n = %d", P[["round1_remaining_mRNA"]] - P[["strictA_mRNA_immune_title_model_title"]]),
          sprintf(hg("Excluded on title/abstract\ncore %d, recovery %d\n(%d conditional records adjudicated, all retained)", "Excluded on title/abstract\nnamed in title %d, other %d\n(%d conditional records reviewed, all retained)"), P[["round2_coreB_exclude"]], P[["round2_pool_exclude"]], P[["round3_user_decisions_applied"]]),
          "",
          sprintf("Not reproducible, n = %d\n(random survival forest; score computed\nin adjacent normal tissue)", nt[["not_reproducible"]]),
          sprintf(hg("Approximate tier (no coefficients,\nequal-weight scoring), n = %d; sensitivity only", "Approximated (no coefficients,\nequal-weight scoring), n = %d; sensitivity only"), nt[["approx"]]),
          sprintf(hg("No scope-consistent independent cohort\nn = %d", "No eligible cohort\nn = %d"), nt[["complete"]] - 1 - n_judged)),
  w = 0.34, h = c(0.075, 0.05, 0.05, 0.07, 0, 0.065, 0.055, 0.05))
side <- side[txt != ""]
side2 <- data.table(x = 0.80, y = 0.36, txt = sprintf("Full text unavailable, n = %d", nt[["not_evaluable"]]), w = 0.34, h = 0.035)
side <- rbind(side, side2)
B <- function(d) geom_rect(data = d, aes(xmin = x - w / 2, xmax = x + w / 2, ymin = y - h / 2, ymax = y + h / 2), fill = "white", colour = "grey20", linewidth = 0.3)
arr <- arrow(length = unit(1.2, "mm"), type = "closed")
vs <- data.table(x = 0.38, y0 = box$y[c(1, 2, 3, 7, 8, 9, 10)] - box$h[c(1, 2, 3, 7, 8, 9, 10)] / 2, y1 = box$y[c(2, 3, 4, 8, 9, 10, 11)] + box$h[c(2, 3, 4, 8, 9, 10, 11)] / 2)
hs <- data.table(x0 = 0.38, x1 = 0.80 - 0.17, y = c(0.905, 0.795, 0.685, 0.36, 0.26, 0.16, 0.065))
p1 <- ggplot() + B(box) + B(side) +
  geom_text(data = box, aes(x, y, label = txt), size = 2.3, lineheight = 0.9, family = FF) + geom_text(data = side, aes(x, y, label = txt), size = 2.1, lineheight = 0.9, family = FF) +
  geom_segment(data = vs, aes(x = x, xend = x, y = y0, yend = y1), arrow = arr, linewidth = 0.3) +
  geom_segment(data = hs, aes(x = x0, xend = x1, y = y, yend = y), arrow = arr, linewidth = 0.3) +
  # strict → core / recovery → included
  geom_segment(aes(x = 0.38, xend = 0.38, y = 0.60, yend = 0.565), linewidth = 0.3) +
  geom_segment(aes(x = 0.22, xend = 0.50, y = 0.565, yend = 0.565), linewidth = 0.3) +
  geom_segment(aes(x = c(0.22, 0.50), xend = c(0.22, 0.50), y = 0.565, yend = 0.5475), arrow = arr, linewidth = 0.3) +
  geom_segment(aes(x = c(0.22, 0.50), xend = c(0.22, 0.50), y = 0.4925, yend = 0.455), linewidth = 0.3) +
  geom_segment(aes(x = 0.22, xend = 0.50, y = 0.455, yend = 0.455), linewidth = 0.3) +
  geom_segment(aes(x = 0.38, xend = 0.38, y = 0.455, yend = 0.44), arrow = arr, linewidth = 0.3) +
  geom_segment(aes(x = 0.50, xend = 0.80 - 0.17, y = 0.455, yend = 0.455), arrow = arr, linewidth = 0.3) +
  annotate("text", x = 0.02, y = c(0.90, 0.58, 0.31, 0.06), label = c("Identification", "Screening", "Eligibility\n(full text)", "Analysis"),
           angle = 90, size = 2.6, fontface = "bold", colour = "black") +
  coord_cartesian(xlim = c(0, 1), ylim = c(-0.02, 1), expand = FALSE) + theme_void()
save2(p1, "Figure2_PRISMA", 180, 200)

## Figure 3 Uno C 熱圖 --------------------------------------------------------
fid <- fread(sprintf("results/fidelity_check_%s.csv", D))[variant == VR]
s3 <- fread(sprintf("results/step3_null_summary_%s.csv", D))[variant == VR & primary_null == TRUE]
cc <- fread(sprintf("results/step4_combo_calls_%s.csv", D))[variant == VR]
bm <- fread(sprintf("results/step2_cohort_benchmarks_%s.csv", D))
sig_ev <- scope[tier %in% c("complete", "approx") & signature_id != DUP, signature_id]
cohs <- names(coh_lab)
M <- matrix(NA_real_, length(sig_ev), length(cohs), dimnames = list(sig_ev, cohs)); IND <- matrix(FALSE, length(sig_ev), length(cohs), dimnames = dimnames(M)); MK <- matrix("", length(sig_ev), length(cohs), dimnames = dimnames(M))
INL <- matrix(FALSE, length(sig_ev), length(cohs), dimnames = dimnames(M))
for (i in seq_len(nrow(perf))) { r <- perf[i]; if (!r$signature_id %in% sig_ev) next
  M[r$signature_id, r$cohort] <- r$uno_c; IND[r$signature_id, r$cohort] <- r$independence == "independent"; INL[r$signature_id, r$cohort] <- isTRUE(r$in_primary_layer) }
for (i in seq_len(nrow(s3))) { r <- s3[i]; if (r$signature_id %in% sig_ev && r$cohort %in% cohs && isTRUE(r$obs_gt_p95)) MK[r$signature_id, r$cohort] <- "•" }
for (i in seq_len(nrow(cc))) { r <- cc[i]; if (r$signature_id %in% sig_ev && r$status == "reproduced") MK[r$signature_id, r$cohort] <- "★" }
tcga <- matrix(fid$uno_c[match(sig_ev, fid$signature_id)], ncol = 1, dimnames = list(sig_ev, "TCGA\ntraining, OS"))
tier <- scope$tier[match(sig_ev, scope$signature_id)]
Mmask <- M; Mmask[!IND] <- NA
ordv <- apply(Mmask, 1, median, na.rm = TRUE); ordv[is.na(ordv)] <- -1
ro <- order(factor(tier, c("complete", "approx")), -ordv)
M <- M[ro, ]; IND <- IND[ro, ]; MK <- MK[ro, ]; INL <- INL[ro, ]; tcga <- tcga[ro, , drop = FALSE]; tier <- tier[ro]; sig_o <- sig_ev[ro]
Mmask <- Mmask[ro, ]   # 2026-10-13 修正：Mmask 原未隨 ro 重排，底列「Median C, complete tier」用到錯位的列（Source Data 製作時發現）
col_ext <- colorRamp2(c(0.40, 0.50, 0.60, 0.75), c("#2166AC", "#F7F7F7", "#F4A582", "#B2182B"))
col_tc <- colorRamp2(c(0.45, 0.60, 0.75), c("#F2F0F7", "#9E9AC8", "#3F007D"))
cell_ext <- function(j, i, x, y, w, h, fill) {
  if (is.na(M[i, j])) { grid.rect(x, y, w, h, gp = gpar(fill = "white", col = "grey85", lwd = 0.3)); grid.text("NE", x, y, gp = gpar(fontfamily = FF, fontsize = 4, col = "grey55")); return() }
  if (!IND[i, j]) { grid.rect(x, y, w, h, gp = gpar(fill = "white", col = "#BDBDBD", lwd = 0.3))
    grid.lines(unit.c(x - w / 2, x + w / 2), unit.c(y - h / 2, y + h / 2), gp = gpar(col = "black", lwd = 0.5)); return() }
  grid.rect(x, y, w, h, gp = gpar(fill = fill, col = if (INL[i, j]) "grey25" else "white", lwd = if (INL[i, j]) 0.5 else 0.3))
  if (MK[i, j] != "") grid.text(MK[i, j], x, y, gp = gpar(fontfamily = FF, fontsize = if (MK[i, j] == "★") 6 else 7, col = "black"))
}
base_c <- bm$clinical_baseline_uno_c[match(cohs, bm$cohort)]; teff_c <- bm$teff_uno_c[match(cohs, bm$cohort)]
ba <- HeatmapAnnotation(`Clinical baseline C` = anno_text(sprintf("%.2f", base_c), gp = gpar(fontfamily = FF, fontsize = 5.5), rot = 0, just = "center", location = 0.5, height = unit(3, "mm")),
                        `T-effector C` = anno_text(sprintf("%.2f", teff_c), gp = gpar(fontfamily = FF, fontsize = 5.5), rot = 0, just = "center", location = 0.5, height = unit(3, "mm")),
                        `Median signature C` = anno_text(sprintf("%.2f", apply(Mmask[tier == "complete", , drop = FALSE], 2, median, na.rm = TRUE)), gp = gpar(fontfamily = FF, fontsize = 5.5), rot = 0, just = "center", location = 0.5, height = unit(3, "mm")),
                        show_annotation_name = FALSE, gap = unit(0.5, "mm"))
ra <- rowAnnotation(Reproduced = anno_text(ifelse(sig_o %in% sc[status == "reproduced", signature_id], "★", ""), gp = gpar(fontfamily = FF, fontsize = 6)), show_annotation_name = FALSE)
mkl <- function(t) anno_text(t, gp = gpar(fontfamily = FF, fontsize = 5.5, fontface = "italic"), rot = 0, just = "right", location = 1, height = unit(3, "mm"))
ba_tc <- HeatmapAnnotation(l1 = mkl("Clinical baseline C"), l2 = mkl("T-effector C"), l3 = mkl(hg("Median C, complete tier", "Median C, complete coefficients")), show_annotation_name = FALSE, gap = unit(0.5, "mm"))
rl <- paste0(lab(sig_o), ifelse(sig_o %in% sc[status == "reproduced", signature_id], " †", ""), ifelse(tier == "complete" & !sig_o %in% sc$signature_id, " °", ""))
h_tc <- Heatmap(tcga, name = "TCGA Uno C", col = col_tc, cluster_rows = FALSE, cluster_columns = FALSE, row_labels = rl, row_names_side = "left", row_names_gp = gpar(fontfamily = FF, fontsize = 5.5),
                column_names_gp = gpar(fontfamily = FF, fontsize = 5), column_names_rot = 0, column_names_centered = TRUE, width = unit(12, "mm"), bottom_annotation = ba_tc,
                row_split = factor(ifelse(tier == "complete", "Complete coefficients", hg("Approximate", "Approximated")), c("Complete coefficients", hg("Approximate", "Approximated"))),
                row_title_gp = gpar(fontfamily = FF, fontsize = 6.5), column_title = "Training", column_title_gp = gpar(fontfamily = FF, fontsize = 6.5),
                heatmap_legend_param = list(title_gp = gpar(fontfamily = FF, fontsize = 6), labels_gp = gpar(fontfamily = FF, fontsize = 5.5), legend_height = unit(15, "mm")),
                rect_gp = gpar(col = "white", lwd = 0.3))
h_ex <- Heatmap(M, name = "Uno C", col = col_ext, na_col = "white", cluster_rows = FALSE, cluster_columns = FALSE, cell_fun = cell_ext,
                show_row_names = FALSE,
                column_labels = coh_lab[cohs], column_names_gp = gpar(fontfamily = FF, fontsize = 5), column_names_rot = 0, column_names_centered = TRUE,
                width = unit(hg(13, 11) * length(cohs), "mm"), bottom_annotation = ba, column_title = "Independent evaluation cohorts", column_title_gp = gpar(fontfamily = FF, fontsize = 6.5),
                heatmap_legend_param = list(title_gp = gpar(fontfamily = FF, fontsize = 6), labels_gp = gpar(fontfamily = FF, fontsize = 5.5), legend_height = unit(15, "mm")))
lg <- Legend(labels = if (HG) c("Above 95th percentile of random gene sets", "Combination reproduced (all 3 criteria)", "Not independent (used in original paper)", "Not evaluable (> 20% genes missing)", "Eligible cohort (matches claimed population)") else c("> 95th percentile of primary null (N2; N1 for gene-set and approximate)", "Combination reproduced (all 3 criteria)", "Not independent (used in original paper)", "Not evaluable (> 20% genes missing)", "Scope-consistent (primary layer)"),
             graphics = list(function(x, y, w, h) grid.text("•", x, y, gp = gpar(fontfamily = FF, fontsize = 8)), function(x, y, w, h) grid.text("★", x, y, gp = gpar(fontfamily = FF, fontsize = 6)),
                             function(x, y, w, h) { grid.rect(x, y, w, h, gp = gpar(fill = "white", col = "#BDBDBD")); grid.lines(unit.c(x - w / 2, x + w / 2), unit.c(y - h / 2, y + h / 2), gp = gpar(col = "black", lwd = 0.5)) },
                             function(x, y, w, h) { grid.rect(x, y, w, h, gp = gpar(fill = "white", col = "grey85")); grid.text("NE", x, y, gp = gpar(fontfamily = FF, fontsize = 4, col = "grey55")) },
                             function(x, y, w, h) grid.rect(x, y, w * 0.8, h * 0.8, gp = gpar(fill = "#F4A582", col = "grey25", lwd = 0.8))),
             labels_gp = gpar(fontfamily = FF, fontsize = 5.5), title = "Cell marks", title_gp = gpar(fontfamily = FF, fontsize = 6))
lg2 <- if (HG) Legend(labels = c("Signature reproduced in all eligible cohorts", "No eligible cohort (not in the main analysis)"),   # HG：符號畫在圖例方塊內（原版 pch = NA 留下空的灰方塊）
                      graphics = list(function(x, y, w, h) grid.text("†", x, y, gp = gpar(fontfamily = FF, fontsize = 6.5)), function(x, y, w, h) grid.text("°", x, y, gp = gpar(fontfamily = FF, fontsize = 7))),
                      labels_gp = gpar(fontfamily = FF, fontsize = 5.5), title = "Row labels", title_gp = gpar(fontfamily = FF, fontsize = 6)) else
  Legend(labels = c("† signature reproduced in all eligible cohorts", "° no scope-consistent independent cohort (not in H1/H2 denominator)"), type = "points", pch = NA,
              labels_gp = gpar(fontfamily = FF, fontsize = 5.5), title = "Row labels", title_gp = gpar(fontfamily = FF, fontsize = 6))
save_grid(function() draw(h_tc + h_ex, annotation_legend_list = list(lg, lg2), merge_legend = TRUE, ht_gap = unit(2, "mm"), heatmap_legend_side = "right", padding = unit(c(2, 10, 2, 2), "mm")),
          "Figure3_UnoC_heatmap", 180, 230)

## Figure 5 pooled HR forest ----------------------------------------------------
pc <- fread(sprintf("results/step4b_pooled_cox_bh_%s.csv", D))[variant == VR & signature_id != DUP]
lv3 <- if (HG) c(primary = "All eligible cohorts (main)", MIBC = "MIBC cohorts (GSE31684, GSE48075)", NMIBC_UROMOL = "NMIBC (UROMOL, single cohort)") else c(primary = "Primary layer (scope-consistent, main)", MIBC = "MIBC layer (GSE31684, GSE48075)", NMIBC_UROMOL = "NMIBC (UROMOL, single cohort, transportability)")
pc[, layer_l := factor(lv3[layer], lv3)]
o3 <- pc[layer == "primary"][order(hr)]$signature_id; o3 <- c(setdiff(unique(pc$signature_id), o3), o3)
pc[, sig := factor(lab(signature_id), lab(o3))]
pc[, cat := fcase(sig_pos & beats_null95, "HR significant and > null 95th (uncorrected)", sig_pos, "HR significant only", default = "Other")]
pc[, cat := factor(cat, c("HR significant and > null 95th (uncorrected)", "HR significant only", "Other"))]
p3 <- ggplot(pc, aes(hr, sig, colour = cat)) + geom_vline(xintercept = 1, linetype = 2, colour = "grey50", linewidth = 0.3) +
  geom_errorbar(aes(xmin = hr_lo, xmax = hr_hi), width = 0, orientation = "y", linewidth = 0.35) + geom_point(size = PS) +
  geom_point(aes(x = null_hr_p95), shape = 124, colour = "black", size = PS) +
  facet_wrap(~layer_l, nrow = 1) + scale_x_log10(breaks = c(0.5, 0.75, 1, 1.5, 2, 3)) +
  scale_colour_manual(values = c("#B2182B", "#F4A582", "#6BAED6"), name = NULL) +
  labs(x = "Adjusted HR per SD (log scale; stratified by cohort when k > 1); tick = 95th percentile of the same model in random gene sets", y = NULL) + th +
  theme(axis.text.y = element_text(size = 5), legend.position = "bottom")
save2(p3, "Figure5_pooled_forest", 180, 210)

## HG 版合併圖（2026-11-24，改善方案 E）：A Uno C 熱圖 + B pooled HR 森林圖，森林圖以熱圖的列註解畫出，列順序與分組完全一致 --------
if (HG) {
  fl3 <- c("primary", "MIBC", "NMIBC_UROMOL")
  ftitle <- c(primary = "All eligible\ncohorts", MIBC = "MIBC\ncohorts", NMIBC_UROMOL = "UROMOL\n(NMIBC)")
  XL <- c(0.45, 3.4); xt <- c(0.5, 1, 2, 3)
  fcol <- c("#B2182B", "#F4A582", "#6BAED6")
  pcm <- pc[, .(signature_id, layer, hr, hr_lo, hr_hi, null_hr_p95, cat)]
  fa_list <- setNames(lapply(fl3, function(l) anno_empty(which = "row", border = TRUE, width = unit(17, "mm"))), paste0("forest_", fl3))
  fa <- do.call(rowAnnotation, c(fa_list, list(show_annotation_name = FALSE, gap = unit(1.5, "mm"))))   # 標題在 decorate 內畫（anno_empty 的 annotation name 不會顯示）
  lg3 <- Legend(labels = c("HR > 1 (95% CI) and above random 95th percentile", "HR > 1 (95% CI) only", "Other", "95th percentile of random gene sets"),
                graphics = c(lapply(fcol, function(cl) function(x, y, w, h) { grid.segments(x - w * 0.35, y, x + w * 0.35, y, gp = gpar(col = cl, lwd = 0.6)); grid.points(x, y, pch = 16, size = unit(1.1, "mm"), gp = gpar(col = cl)) }),
                             list(function(x, y, w, h) grid.text("|", x, y, gp = gpar(fontfamily = FF, fontsize = 6)))),
                labels_gp = gpar(fontfamily = FF, fontsize = 5.5), title = "Pooled HR per SD", title_gp = gpar(fontfamily = FF, fontsize = 6), ncol = 2)
  draw_fig2 <- function() {
    ht <- draw(h_tc + h_ex + fa, annotation_legend_list = list(lg, lg2, lg3), merge_legend = TRUE, ht_gap = unit(c(2, 2), "mm"),
               heatmap_legend_side = "bottom", annotation_legend_side = "bottom", padding = unit(c(2, 2, 12, 2), "mm"))
    ro <- row_order(ht); if (!is.list(ro)) ro <- list(ro)
    for (l in fl3) for (s in seq_along(ro)) decorate_annotation(paste0("forest_", l), slice = s, {
      ids <- sig_o[ro[[s]]]; n <- length(ids); yy <- n - seq_len(n) + 1
      pushViewport(viewport(xscale = log(XL), yscale = c(0.5, n + 0.5), clip = "on"))
      grid.lines(unit(c(0, 0), "native"), unit(c(0, 1), "npc"), gp = gpar(lty = 2, col = "grey50", lwd = 0.5))
      d <- pcm[layer == l][match(ids, signature_id)]; ok <- !is.na(d$hr)
      if (any(ok)) {
        cl <- fcol[as.integer(d$cat[ok])]
        grid.segments(unit(log(pmax(d$hr_lo[ok], XL[1])), "native"), unit(yy[ok], "native"), unit(log(pmin(d$hr_hi[ok], XL[2])), "native"), unit(yy[ok], "native"), gp = gpar(col = cl, lwd = 0.6))
        grid.points(unit(log(d$hr[ok]), "native"), unit(yy[ok], "native"), pch = 16, size = unit(1.1, "mm"), gp = gpar(col = cl))
        grid.text("|", unit(log(d$null_hr_p95[ok]), "native"), unit(yy[ok], "native"), gp = gpar(fontfamily = FF, fontsize = 5))
      }
      popViewport()
      if (s == length(ro)) {
        pushViewport(viewport(xscale = log(XL)))
        grid.xaxis(at = log(xt), label = xt, gp = gpar(fontfamily = FF, fontsize = 5))
        if (l == "MIBC") grid.text("Pooled HR per SD (log scale)", y = unit(-7, "mm"), gp = gpar(fontfamily = FF, fontsize = 6))
        popViewport()
      }
      if (s == 1) grid.text(ftitle[[l]], y = unit(1, "npc") + unit(1, "mm"), just = "bottom", gp = gpar(fontfamily = FF, fontsize = 6, lineheight = 0.9))
      if (s == 1 && l == "primary") grid.text(if (DO) "b" else "B", x = unit(-1, "mm"), y = unit(1, "npc") + unit(8, "mm"), just = c("left", "bottom"), gp = gpar(fontfamily = FF, fontsize = 10, fontface = "bold"))
    })
    grid.text(if (DO) "a" else "A", x = unit(2, "mm"), y = unit(1, "npc") - unit(2, "mm"), just = c("left", "top"), gp = gpar(fontfamily = FF, fontsize = 10, fontface = "bold"))
  }
  save_grid(draw_fig2, "HG_Figure2_heatmap_forest", 170, 225)
}

## Figure 4 觀察 vs 偶然 --------------------------------------------------------
gr <- fread(sprintf("results/step4_summary_grid_%s.csv", D)); gr[, row := .I]
ch <- fread(sprintf("results/step4_chance_count_%s.csv", D))
mrow <- gr[main == TRUE]
chm <- ch[grid_row == mrow$row]
d4 <- chm[, .N, by = chance_count][, prop := N / sum(N)]
p4a <- ggplot(d4, aes(factor(chance_count, levels = 0:max(3, mrow$n_reproduced)), prop)) + geom_col(fill = "#4393C3", width = 0.7) +
  annotate("segment", x = mrow$n_reproduced + 1, xend = mrow$n_reproduced + 1, y = 0.35, yend = 0.03, arrow = arrow(length = unit(1.5, "mm")), colour = "#B2182B") +
  annotate("text", x = mrow$n_reproduced + 1, y = 0.42, label = sprintf("Observed %d\nP(≥ %d) = %.3f", mrow$n_reproduced, mrow$n_reproduced, mrow$p_chance_ge_obs), size = 2.4, colour = "#B2182B") +
  scale_x_discrete(drop = FALSE) + scale_y_continuous(labels = percent, limits = c(0, 1)) +
  labs(x = "Signatures reproduced in all eligible cohorts", y = hg("Proportion of 1,000 null draws", "Proportion of 1,000 random draws")) + th
gr[, setting := sprintf("%s, C≥%.2f, p%.1f, %s, %s", variant, threshold, 100 * percentile, dup, tiers)]
p4b <- ggplot(gr, aes(chance_expected, n_reproduced, colour = factor(threshold), shape = variant)) + geom_abline(linetype = 2, colour = "grey50", linewidth = 0.3) +
  geom_point(position = position_jitter(width = 0.004, height = 0, seed = 2026), size = PS, alpha = 0.85) + geom_point(data = mrow, colour = "black", shape = 21, size = 3, stroke = 0.6) +
  scale_colour_manual(values = c("0.55" = "#4393C3", "0.6" = "#B2182B", "0.65" = "#6A51A3"), name = "Uno C threshold") +
  scale_shape_manual(values = c(center = 17, zscore = 16), name = "Scoring", labels = if (HG) c(center = "Centring only", zscore = "z-score (main)") else waiver()) +
  labs(x = hg("Expected number reproduced by chance (N2 calibration)", "Expected number reproduced by chance (random gene sets)"), y = "Observed number reproduced") + th +
  theme(legend.key.size = unit(3, "mm"))
p4 <- (p4a | p4b) + TAG
save2(p4, "Figure4_observed_vs_chance", 180, 80)

## Figure 6 ICI -----------------------------------------------------------------
ici <- fread(sprintf("results/step5_ici_%s.csv", D))[variant == VR & main == TRUE & signature_id != DUP]
tb <- fread(sprintf("results/step5_teff_benchmark_%s.csv", D))
o5 <- ici[, .(m = max(auc)), by = signature_id][order(m)]$signature_id
border5 <- ici[resp_assoc == TRUE & auc_lo < 0.501, unique(signature_id)]
l5 <- function(x) paste0(lab(x), ifelse(x %in% border5, " †", ""))
ici[, sig := factor(l5(signature_id), l5(o5))][, cohort := factor(cohort, c("IMvigor210", "GSE176307"))]
ici[, cat := factor(fcase(resp_assoc, "AUC lower bound > 0.5", reverse, "AUC upper bound < 0.5 (reverse)", default = "Not associated"), c("AUC lower bound > 0.5", "AUC upper bound < 0.5 (reverse)", "Not associated"))]
tb[, cohort := factor(cohort, levels(ici$cohort))]
p5a <- ggplot(ici, aes(auc, sig, colour = cat)) +
  geom_rect(data = tb, aes(xmin = teff_lo, xmax = teff_hi, ymin = -Inf, ymax = Inf), inherit.aes = FALSE, fill = "#FDDBC7", alpha = 0.5) +
  geom_vline(data = tb, aes(xintercept = teff_auc), colour = "#D6604D", linewidth = 0.4) + geom_vline(xintercept = 0.5, linetype = 2, colour = "grey50", linewidth = 0.3) +
  geom_errorbar(aes(xmin = auc_lo, xmax = auc_hi), width = 0, orientation = "y", linewidth = 0.35) + geom_point(size = PS) +
  facet_wrap(~cohort, nrow = 1) + scale_colour_manual(values = c("#2166AC", "#B2182B", "#9ECAE1"), name = NULL, drop = FALSE) +
  labs(x = "Response AUC (red line and band: T-effector AUC and 95% CI)", y = NULL) + th + theme(axis.text.y = element_text(size = 5), legend.position = "bottom")
p5b <- ggplot(ici, aes(dauc_vs_teff, sig)) + geom_vline(xintercept = 0, linetype = 2, colour = "grey50", linewidth = 0.3) +
  geom_errorbar(aes(xmin = dauc_lo, xmax = dauc_hi), width = 0, orientation = "y", linewidth = 0.35, colour = "#4292C6") + geom_point(size = PS, colour = "#08306B") +
  facet_wrap(~cohort, nrow = 1) + scale_x_continuous(breaks = c(-0.4, -0.2, 0, 0.2)) + labs(x = "ΔAUC versus T-effector (paired DeLong)", y = NULL) + th +
  theme(axis.text.y = element_blank(), axis.ticks.y = element_blank())
p5 <- (p5a | p5b) + plot_layout(widths = c(1.15, 1)) + TAG
save2(p5, "Figure6_ICI_AUC", 180, 170)

## Figure 7 原文報告值 vs 重評 ----------------------------------------------------
s7 <- fread(sprintf("results/step7_pairs_%s.csv", D))[variant == VR & main == TRUE & signature_id != DUP]
fl <- c(A_same_cohort.train = "A. Same cohort: TCGA training", A_same_cohort.validation = "A. Same cohort: original validation cohort",
        B_new_cohort.train = "B. New cohort vs reported training value", B_new_cohort.external_median = "B. New cohort vs reported external median")
s7[, facet := factor(fl[paste(group, source, sep = ".")], fl)]
s7[, metric_l := factor(fcase(metric == "c_index", "C-index", metric == "auc_1y", "1-year AUC", metric == "auc_2y", "2-year AUC", metric == "auc_3y", "3-year AUC", metric == "auc_5y", "5-year AUC"),
                        c("C-index", "1-year AUC", "2-year AUC", "3-year AUC", "5-year AUC"))]
ann <- s7[, .(lab = sprintf("pairs %d, signatures %d\nmedian (reported − re-evaluated) %.3f\nre-evaluated lower %.0f%%", .N, uniqueN(signature_id), median(diff), 100 * mean(diff > 0))), by = facet]
p6 <- ggplot(s7, aes(reported, reeval, colour = metric_l)) + geom_abline(linetype = 2, colour = "grey40", linewidth = 0.3) +
  geom_point(size = PS, alpha = 0.6) + geom_text(data = ann, aes(x = hg(0.42, 0.51), y = hg(0.97, 0.89), label = lab), inherit.aes = FALSE, hjust = 0, vjust = 1, size = 2.2) +
  facet_wrap(~facet, nrow = 2) + coord_equal(xlim = hg(c(0.4, 1), c(0.5, 0.95)), ylim = hg(c(0.2, 1), c(0.2, 0.9))) +
  scale_colour_manual(values = c("C-index" = "black", "1-year AUC" = "#E69F00", "2-year AUC" = "#CC79A7", "3-year AUC" = "#0072B2", "5-year AUC" = "#009E73"), name = NULL) +
  labs(x = "Value reported in the original paper", y = "Value re-evaluated in this study") + th + theme(legend.position = "bottom")
save2(p6, "Figure7_reported_vs_reeval", 170, 185)

## Figure 8 品質 vs 重現 -----------------------------------------------------------
fin <- fread("signatures/quality_scores_final_20261008.csv")   # 2026-10-08 起品質分數改用兩位作者人工裁定（08h）
d7 <- merge(sc[, .(signature_id, n_cohorts, n_reproduced)], fin[, .(signature_id, q2, q3, q4, q5, q6, q7)], by = "signature_id")
d7[, total := q2 + q3 + q4 + q5 + q6 + q7]
qm <- fread("results/step8_quality_vs_reproduction_20261008.csv")[scores == "final" & variant == VR & outcome == "n_reproduced" & subset == "all"]
stopifnot(nrow(d7) == qm$n)
p7a <- ggplot(d7, aes(total, n_reproduced)) + geom_count(aes(size = after_stat(n)), colour = "#2166AC", alpha = 0.8) + scale_size_area(max_size = 6, breaks = c(1, 2, 5, 10, 15), name = "Signatures") +
  annotate("text", x = min(d7$total), y = max(d7$n_reproduced) + 0.35, hjust = 0, size = 2.4, label = sprintf(hg("Spearman ρ = %.2f, p = %.2f (n = %d)\nH4 threshold ρ ≥ 0.35 not met", "Spearman ρ = %.2f, p = %.2f (n = %d)\nhypothesised ρ ≥ 0.35 not reached"), qm$rho, qm$p, qm$n)) +
  scale_x_continuous(breaks = 0:6) + scale_y_continuous(breaks = 0:3, limits = c(-0.2, max(d7$n_reproduced) + 0.6)) +
  labs(x = hg("Reporting-quality total score (q2–q7)", "Reporting-quality total score (six items)"), y = "Reproduced cohorts") + th
qi <- fread("results/step8_quality_items_20261008.csv")[scores == "final" & variant == VR]
il <- c(q2 = "q2 Expression unit", q3 = "q3 Cut-off prespecified", q4 = "q4 External validation", q5 = "q5 Multivariable", q6 = "q6 Code public", q7 = "q7 ICI cohort tested")
if (HG) il <- sub("^q[0-9] ", "", il)
qi[, item_l := factor(il[item], rev(il))]
p7b <- ggplot(qi, aes(rho, item_l)) + geom_vline(xintercept = 0, colour = "grey50", linewidth = 0.3) +
  geom_col(width = 0.6, fill = "#6BAED6") + geom_text(aes(label = sprintf("%d yes; BH p %.2f", n_yes, p_bh), x = 0.3), hjust = 0, size = 2.1) +
  scale_x_continuous(limits = c(-0.4, 0.62), breaks = c(-0.3, -0.15, 0, 0.15)) + labs(x = "Spearman ρ with reproduced cohorts", y = NULL) + th
p7 <- (p7a | p7b) + TAG
save2(p7, "Figure8_quality_vs_reproduction", 180, 75)

## Figure 9 核心基因、一致性、consensus -------------------------------------------
cg <- fread(sprintf("results/step9_core_genes_%s.csv", D2))[n_sig >= 3][order(-n_sig, gene)]
cg[, gene := factor(gene, rev(gene))][, direction := factor(fifelse(direction %in% c("risk", "protective"), direction, "mixed"), c("risk", "protective", "mixed"))]
p8a <- ggplot(cg, aes(n_sig, gene, fill = direction)) + geom_col(width = 0.7) + geom_point(aes(x = expected), shape = 124, size = PS, colour = "black") +
  scale_fill_manual(values = c(risk = "#B2182B", protective = "#2166AC", mixed = "#BCBDDC"), name = "Direction") +
  labs(x = "Signatures containing the gene
(tick = expected from starting pools)", y = NULL) + th + theme(axis.text.y = element_text(size = 5), legend.position = "bottom")
pcn <- fread(sprintf("results/step9_pair_concordance_%s.csv", D2))[cohort == "GSE31684"]
pcn <- pcn[!sig_a %in% DUP & !sig_b %in% DUP]
ss <- sort(unique(c(pcn$sig_a, pcn$sig_b)))
R <- matrix(1, length(ss), length(ss), dimnames = list(ss, ss))
R[cbind(pcn$sig_a, pcn$sig_b)] <- pcn$rho; R[cbind(pcn$sig_b, pcn$sig_a)] <- pcn$rho
hc <- hclust(as.dist(1 - R), "average"); oo <- ss[hc$order]
dR <- data.table(a = factor(rep(oo, each = length(oo)), oo), b = factor(rep(oo, times = length(oo)), oo))
dR[, rho := R[cbind(as.character(a), as.character(b))]]
cs9 <- fread(sprintf("results/step9_concordance_summary_%s.csv", D2))[cohort == "GSE31684" & set == "all_pairs"]
p8b <- ggplot(dR, aes(a, b, fill = rho)) + geom_raster() + scale_fill_gradient2(low = "#2166AC", mid = "white", high = "#B2182B", limits = c(-1, 1), name = "Spearman ρ") +
  coord_equal() + labs(x = NULL, y = NULL) +
  th + theme(axis.text = element_blank(), axis.ticks = element_blank(), panel.grid = element_blank(), legend.key.size = unit(3, "mm"))
cons <- fread(sprintf("results/step9_consensus_%s.csv", D2))[cohort != "TCGA"]
ind <- perf[tier == "complete" & independence == "independent" & signature_id != DUP & cohort %in% cons$cohort]
ind[, cohort_l := factor(sub("\n.*", "", coh_lab[cohort]), sub("\n.*", "", coh_lab))]; cons[, cohort_l := factor(sub("\n.*", "", coh_lab[cohort]), sub("\n.*", "", coh_lab))]
cons[, st := c(reproduced = "Reproduced", partial = "Partial", not_reproduced = "Not reproduced")[status]][cohort == "UROMOL", st := hg("Not judged (transportability)", "Not judged (NMIBC cohort)")]
cons[, st := factor(st, c("Reproduced", "Partial", "Not reproduced", hg("Not judged (transportability)", "Not judged (NMIBC cohort)")))]
p8c <- ggplot(ind, aes(cohort_l, uno_c)) + geom_hline(yintercept = c(0.5, 0.6), linetype = c(1, 2), colour = "grey60", linewidth = 0.3) +
  geom_boxplot(outlier.shape = NA, width = 0.55, fill = "#DEEBF7", linewidth = 0.3) + geom_jitter(width = 0.12, size = 1.2, colour = "#4292C6") +
  geom_point(data = cons, aes(colour = st), shape = 18, size = 3.5) + scale_colour_manual(values = setNames(c("#B2182B", "#F4A582", "#2166AC", "#6A51A3"), levels(cons$st)), name = "Consensus score") +
  guides(colour = guide_legend(nrow = 2)) +
  labs(x = NULL, y = "Uno C") + th +
  theme(legend.position = "bottom", axis.text.x = element_text(size = 6))
p8 <- (p8a | (p8b / p8c)) + plot_layout(widths = c(0.8, 1.2)) + TAG
save2(p8, "Figure9_coregenes_concordance", 180, 200)

cat("figures written:", length(list.files(FDIR, pattern = paste0(date, "\\.pdf$"))), "\n")
cat("Fig1 counts: evaluable", nt[["complete"]] + nt[["approx"]], "complete", nt[["complete"]], "judged", n_judged, "\n")
