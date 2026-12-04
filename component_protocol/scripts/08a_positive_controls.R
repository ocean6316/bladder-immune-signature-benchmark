# 路線 F 08a：方法陽性對照（凍結計畫 v4 4.8；附錄 B 08a）
# 用法：Rscript --encoding=UTF-8 scripts/08a_positive_controls.R <out_date>
# 只用膀胱 IMvigor210（原始世代可得者）。豁免 2.4、3.3、3.4 的基因數與成分數規則，成分依原文定義；結果明標 validated、不進任何分母。
# 對照一：Demirciler 2026 IJMS（PMID 42941720）CD16/IL-15/IL-15RA 複合分數：S = FCGR3A、IL15、IL15RA 的 z 平均（原文 4.2 連續版）；
#         成分 = 原文 NK（細胞毒性淋巴球）子分數 NCR1、KLRD1、NKG7、GNLY、PRF1、KLRF1 與巨噬細胞子分數 CD68、CD163、CSF1R、MRC1（原文 4.3：log2 表現量平均）；
#         依 4.3 全部項目（第 1、3、4 項）判定並分次型。原文模型以試驗世代（platinum 前治療有無）為 strata，本腳本相同。
# 對照二：Mariathasan 2018（PMID 29443960）pan-F-TBRS（19 基因，IMvigor210CoreBiologies human_gene_signatures 的 gene19）對 tGE8（8 基因，同一物件的 CD 8 T effector）：
#         無原文整體分數 S，只判第 1、4 項（對立成分對且無共線），不判第 3 項；成分分數 = 基因 z 的等權平均。
# 世代訊號：TMB 每標準差 HR（原文 HR 0.75）、ECOG >= 1 的 HR。
# 存活：IMvigor210 OS（月）。模型與判定沿用 lib_routeF_models（stratified Cox、Efron、每標準差 HR、|r|>0.7 或 VIF>5 為共線可疑）；
#       主模型無校正變項（IMvigor210 無分期；3.5 只校正分期），另報 ECOG 校正版、成分 z 平均版（原文亦有此敏感度）、只含 platinum 前治療世代版（原文亦有）。
# 輸出：results/step8a_models_bladder_<date>.csv、step8a_pairs_bladder_<date>.csv、step8a_summary_bladder_<date>.csv、step8a_cohort_signal_bladder_<date>.csv、step8a_inputs_bladder_<date>.csv
set.seed(2026)
args <- commandArgs(trailingOnly = TRUE); odate <- args[1]
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R")
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_models.R")
cfg <- rf_cfg("bladder"); rf_md5_check(cfg$cohorts)
out <- function(stem) file.path(RF, "results", sprintf("%s_bladder_%s.csv", stem, odate))
fwrite(data.table(file = cfg$cohorts, md5 = unname(tools::md5sum(cfg$cohorts))), out("step8a_inputs"))

## 基因集（原文定義）
GS <- list(
  ijms_composite = c("FCGR3A", "IL15", "IL15RA"),
  NK = c("NCR1", "KLRD1", "NKG7", "GNLY", "PRF1", "KLRF1"),
  macrophage = c("CD68", "CD163", "CSF1R", "MRC1"),
  panF_TBRS = c("ACTA2", "ACTG2", "ADAM12", "ADAM19", "CNN1", "COL4A1", "CTGF", "CTPS1", "FAM101B", "FSTL3", "HSPB1", "IGFBP3", "PXDC1", "SEMA7A", "SH3PXD2A", "TAGLN", "TGFBI", "TNS1", "TPM1"),
  tGE8 = c("CD8A", "GZMA", "GZMB", "IFNG", "CXCL9", "CXCL10", "PRF1", "TBX21"))

## IMvigor210（只讀 OS、OS.time、platinum、ECOG、TMB）
co <- readRDS(cfg$cohorts); x <- co[["IMvigor210"]]; rm(co); invisible(gc())
E <- as.matrix(x$expr); rownames(E) <- toupper(rownames(E)); cl <- as.data.table(x$clin)
miss <- setdiff(unlist(GS), rownames(E)); if (length(miss)) stop("IMvigor210 missing genes: ", paste(miss, collapse = ","))
rf_lg("IMvigor210 expr", nrow(E), "x", ncol(E), "| all control genes measurable")
Z <- rf_zrow(E[unique(unlist(GS)), ])
cl[, cohort := fifelse(platinum == "Y", "platinum_pretreated", "platinum_naive")]
cl[, ecog1 := as.numeric(as.integer(ECOG) >= 1)]
cat("\n=== strata and clinical variables ===\n"); print(cl[, .N, by = .(cohort, platinum)]); print(table(ECOG = cl$ECOG, useNA = "ifany")); cat("TMB non-NA:", sum(!is.na(cl$TMB)), "\n")
base <- data.table(sample = cl$sample, cohort = cl$cohort, t = as.numeric(cl$OS.time), e = as.numeric(cl$OS), ecog1 = cl$ecog1, TMB = cl$TMB)
base <- base[!is.na(t) & t > 0 & !is.na(e)]
cat("OS usable:", nrow(base), "events:", sum(base$e), "\n")

mean_log <- function(g) colMeans(E[g, , drop = FALSE])
mean_z <- function(g) colMeans(Z[g, , drop = FALSE])
add <- function(d, nm, v) { d[[nm]] <- unname(v[d$sample]); d }

## 共用：三模型 + 判定 → 長表、成分對表、摘要列
run_pc <- function(control, variant, d, comps, covs, judge_items) {
  d <- d[complete.cases(d[, c("t", "e", "S", comps, covs), with = FALSE])]
  d[, cohort := factor(cohort)]
  R <- rf_models(d, comps, covs); J <- rf_judge(R, comps)
  full <- judge_items == "1,3,4"
  mt <- rbind(cbind(model = "M0", R$M0$tab), cbind(model = "M1", R$M1), cbind(model = "M2", R$M2$tab))
  models <- data.table(control = control, variant = variant, mt, n = R$n, events = R$events)
  pr <- J$pairs; pairs <- data.table(control = control, variant = variant, pr, lrt_p = R$lrt_p)
  summ <- data.table(control = control, variant = variant, judged_items = judge_items, comps = paste(comps, collapse = ";"),
    covariates = if (length(covs)) paste(covs, collapse = ";") else "none (strata only)", n = R$n, events = R$events,
    m0_hr_sd = if (full) R$M0$tab$hr_sd else NA_real_, m0_hr_lo = if (full) R$M0$tab$hr_lo else NA_real_, m0_hr_hi = if (full) R$M0$tab$hr_hi else NA_real_, m0_p = if (full) R$M0$tab$p else NA_real_,
    m1_hr_i = pr$m1_hr_i, m1_sig_i = pr$m1_sig_i, m1_hr_j = pr$m1_hr_j, m1_sig_j = pr$m1_sig_j,
    m2_hr_i = pr$hr_i, m2_lo_i = R$M2$tab[term == comps[1], hr_lo], m2_hi_i = R$M2$tab[term == comps[1], hr_hi],
    m2_hr_j = pr$hr_j, m2_lo_j = R$M2$tab[term == comps[2], hr_lo], m2_hi_j = R$M2$tab[term == comps[2], hr_hi],
    lrt = if (full) R$lrt else NA_real_, lrt_p = if (full) R$lrt_p else NA_real_,
    r_within = pr$r_within, vif_max = max(R$vif), collinear = pr$collinear,
    item1_opposing_pair = pr$item1, item3_lrt = if (full) pr$item3 else NA, item4_no_collinearity = pr$item4,
    verdict = if (full) fifelse(J$opposing, "opposing (items 1,3,4 met)", "not opposing") else fifelse(pr$item1 & pr$item4, "opposing component pair (items 1,4 met)", "no opposing component pair"),
    subtype = if (full) J$subtype else NA_character_,
    zph_M2 = R$zph_M2, zph_M2_comp_min = R$zph_M2_comp_min, m0_ok = R$M0$ok, m2_ok = R$M2$ok, status = "validated; not in any denominator")
  list(models = models, pairs = pairs, summ = summ)
}

res <- list()
## 對照一：IJMS 2026
d1 <- copy(base); d1 <- add(d1, "S", mean_z(GS$ijms_composite)); d1 <- add(d1, "NK", mean_log(GS$NK)); d1 <- add(d1, "macrophage", mean_log(GS$macrophage))
res$ijms_primary <- run_pc("IJMS2026_CD16_IL15_IL15RA", "primary: components mean log-expression, strata platinum cohort, no covariates", d1, c("NK", "macrophage"), character(0), "1,3,4")
res$ijms_ecog <- run_pc("IJMS2026_CD16_IL15_IL15RA", "ECOG-adjusted (ECOG >= 1)", d1, c("NK", "macrophage"), "ecog1", "1,3,4")
d1z <- copy(base); d1z <- add(d1z, "S", mean_z(GS$ijms_composite)); d1z <- add(d1z, "NK", mean_z(GS$NK)); d1z <- add(d1z, "macrophage", mean_z(GS$macrophage))
res$ijms_z <- run_pc("IJMS2026_CD16_IL15_IL15RA", "components as mean gene z (original sensitivity)", d1z, c("NK", "macrophage"), character(0), "1,3,4")
res$ijms_pre <- run_pc("IJMS2026_CD16_IL15_IL15RA", "platinum-pretreated cohort only", d1[cohort == "platinum_pretreated"], c("NK", "macrophage"), character(0), "1,3,4")
## 對照二：Mariathasan 2018（S 只是讓三模型程式跑通的佔位，取兩成分之和；M0 與第 3 項不報）
d2 <- copy(base); d2 <- add(d2, "panF_TBRS", mean_z(GS$panF_TBRS)); d2 <- add(d2, "tGE8", mean_z(GS$tGE8)); d2[, S := panF_TBRS + tGE8]
res$mari_primary <- run_pc("Mariathasan2018_panFTBRS_vs_tGE8", "primary: components mean gene z, strata platinum cohort, no covariates", d2, c("panF_TBRS", "tGE8"), character(0), "1,4")
res$mari_ecog <- run_pc("Mariathasan2018_panFTBRS_vs_tGE8", "ECOG-adjusted (ECOG >= 1)", d2, c("panF_TBRS", "tGE8"), "ecog1", "1,4")
res$mari_pre <- run_pc("Mariathasan2018_panFTBRS_vs_tGE8", "platinum-pretreated cohort only", d2[cohort == "platinum_pretreated"], c("panF_TBRS", "tGE8"), character(0), "1,4")

MODELS <- rbindlist(lapply(res, `[[`, "models")); PAIRS <- rbindlist(lapply(res, `[[`, "pairs")); SUMM <- rbindlist(lapply(res, `[[`, "summ"))
MODELS <- MODELS[!(grepl("^Mariathasan", control) & model == "M0")]   # 佔位 S 的 M0 不報
fwrite(MODELS, out("step8a_models")); fwrite(PAIRS, out("step8a_pairs")); fwrite(SUMM, out("step8a_summary"))

## 世代訊號：TMB 每標準差、ECOG >= 1（strata platinum cohort）
sig_row <- function(nm, dd, term) {
  dd <- dd[complete.cases(dd[, c("t", "e", term), with = FALSE])]; dd[, cohort := factor(cohort)]
  tb <- rf_fit(dd, term, character(0))$tab
  data.table(signal = nm, term = term, n = nrow(dd), events = sum(dd$e), hr_sd = tb$hr_sd, hr_lo = tb$hr_lo, hr_hi = tb$hr_hi, p = tb$p, hr_per_unit = exp(tb$beta),
             note = if (term == "ecog1") "binary; hr_per_unit is ECOG >= 1 vs 0" else "hr_sd per SD; hr_per_unit per mutation/Mb")
}
CS <- rbind(sig_row("TMB (mutations per Mb)", base, "TMB"), sig_row("ECOG performance status", base, "ecog1"))
fwrite(CS, out("step8a_cohort_signal"))

cat("\n=== cohort signal ===\n"); print(CS[, .(signal, n, events, hr_sd = round(hr_sd, 3), hr_lo = round(hr_lo, 3), hr_hi = round(hr_hi, 3), p = signif(p, 3), hr_per_unit = round(hr_per_unit, 3))])
cat("\n=== positive-control summary ===\n")
print(SUMM[, .(control, variant, n, events, m0_hr = round(m0_hr_sd, 3), m0_p = signif(m0_p, 3), m1_i = round(m1_hr_i, 3), m1_j = round(m1_hr_j, 3),
  m2_i = round(m2_hr_i, 3), m2_lo_i = round(m2_lo_i, 3), m2_hi_i = round(m2_hi_i, 3), m2_j = round(m2_hr_j, 3), m2_lo_j = round(m2_lo_j, 3), m2_hi_j = round(m2_hi_j, 3),
  lrt_p = signif(lrt_p, 3), r = round(r_within, 3), vif = round(vif_max, 2), item1_opposing_pair, item3_lrt, item4_no_collinearity, verdict, subtype)])
rf_lg("08a done")
