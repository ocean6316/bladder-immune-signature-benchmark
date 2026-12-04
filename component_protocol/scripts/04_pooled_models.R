# 路線 F Step F2：pooled 三模型（M0／M1／M2）、「內含對立」判定、TCGA 描述（凍結計畫 v4 2.1、3.4、3.5、4.2、4.3；附錄 B 04）
# 用法：Rscript --encoding=UTF-8 scripts/04_pooled_models.R <cancer: bladder|kidney> <out_date> [score_date=20261103]
# 本腳本是本路線第一支讀存活欄位的腳本。執行前核對凍結清單 md5（世代物件、合格世代表、層表）；03 的分數檔不在凍結清單，其 md5 記入 inputs 檔。
# 讀：凍結世代物件的 clin（只取終點、時間、分期；只讀訓練世代與保留世代，不讀 ICI 世代）、03 的分數 rds 與計分紀錄、合格世代表、層表。
# 分母：合格世代表 pooled_m2_estimable = 1 者；每個 signature 的 pooled 世代 = 合格世代 ∩ 03 狀態 ok（3.4 逐世代退出）；
#       EPV 規則以實際配適事件數重套（事件 ≥ 10 ×（K + k）），不達者記不可估計並列出（凍結分母若因此改變會在主控台明示）。
# 輸出：results/step4_models_<cancer>_<date>.csv        signature × 模型 × 項：β、每標準差 HR 與 95% 區間、p、可估計
#       results/step4_pairs_<cancer>_<date>.csv         signature × 成分對：M2 方向與顯著、r、VIF、共線、第 1／3／4 項、被追蹤、M1 欄位、次型
#       results/step4_summary_<cancer>_<date>.csv       每 signature 一列：分母欄位、LRT、M0 HR、pooled Uno C、整體訊號、對立判定、次型、整體訊號分層格
#       results/step4_unoc_by_cohort_<cancer>_<date>.csv 逐世代 Uno C（τ、bootstrap 區間）、Harrell C
#       results/step4_tcga_<cancer>_<date>.csv          TCGA 描述（同三模型；不進任何分母）
#       results/step4_inputs_<cancer>_<date>.csv        輸入檔 md5
set.seed(2026)
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; odate <- args[2]; sdate <- if (length(args) >= 3) args[3] else "20261103"
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R")
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_models.R")
cfg <- rf_cfg(cancer)
lay_file <- file.path(RF, "results", sprintf("step1_layers_%s_%s.csv", cancer, RF_FREEZE_DATE))
elig_file <- file.path(RF, "results", sprintf("step1_eligible_cohorts_%s.csv", RF_FREEZE_DATE))
sc_file <- file.path(RF, "data/processed", sprintf("step2_component_scores_%s_%s.rds", cancer, sdate))
log_file <- file.path(RF, "results", sprintf("step2_scoring_log_%s_%s.csv", cancer, sdate))
rf_md5_check(c(cfg$cohorts, elig_file, lay_file))
out <- function(stem) file.path(RF, "results", sprintf("%s_%s_%s.csv", stem, cancer, odate))
fwrite(data.table(file = c(cfg$cohorts, elig_file, lay_file, sc_file, log_file), md5 = unname(tools::md5sum(c(cfg$cohorts, elig_file, lay_file, sc_file, log_file)))), out("step4_inputs"))

## 層 A 有效子集（計畫 3.3，凍結後不變）
VALID_A <- list(bladder = c("Tang_2020_32763782", "Yan_2024_38789872", "Zhang_2022_36421685"),
                kidney = c("Cao_2022_35739510", "Du_2024_38904744", "Feng_2021_34712244", "He_2022_35122734", "Hua_2022_35936012", "Yao_2023_37484396", "Zhang_2022_36292781"))[[cancer]]

## 存活：只讀訓練世代與保留世代
co <- readRDS(cfg$cohorts)
surv_cohorts <- c(cfg$train, cfg$holdout)
SURV <- setNames(lapply(surv_cohorts, function(cn) rf_surv_cohort(cancer, cn, co)), surv_cohorts)
rm(co); invisible(gc())
cat("\n=== 存活資料（n、事件、分期二元變項分布）===\n")
print(rbindlist(lapply(surv_cohorts, function(cn) { s <- SURV[[cn]]; data.table(cohort = cn, endpoint = RF_SURV_DEF[[cancer]][[cn]]$ep[1], stage_var = RF_SURV_DEF[[cancer]][[cn]]$stage_name,
  n = nrow(s), events = sum(s$e), stage1 = sum(s$stage == 1, na.rm = TRUE), stage0 = sum(s$stage == 0, na.rm = TRUE), stage_na = sum(is.na(s$stage)), published_events = if (cn %in% names(cfg$events)) cfg$events[[cn]] else NA_integer_) })))

## 分數與分母
SC <- readRDS(sc_file); LOG <- fread(log_file); lay <- fread(lay_file)
elig <- fread(elig_file); elig <- elig[cancer == cfg$cancer & pooled_m2_estimable == 1]
rf_lg(cancer, "| 分母 signature:", nrow(elig), "| 層 A:", sum(elig$layer == "A"), "| 層 B:", sum(elig$layer == "B"))

models <- list(); pairs <- list(); summ <- list(); unoc <- list(); tcga <- list()
for (r in seq_len(nrow(elig))) {
  sid <- elig$signature_id[r]; B <- SC[[sid]]; comps <- B$comps; K <- length(comps)
  ec <- strsplit(elig$eligible_cohorts[r], ";")[[1]]
  cs <- ec[sapply(ec, function(cn) LOG[signature_id == sid & cohort == cn, status] == "ok")]
  k <- length(cs)
  base <- data.table(signature_id = sid, layer = elig$layer[r], valid_subset = sid %in% VALID_A, K = K, comps = paste(comps, collapse = ";"), named = paste(B$named, collapse = ";"),
                     eligible_cohorts = elig$eligible_cohorts[r], cohorts = paste(cs, collapse = ";"), k = k, k_frozen = elig$k[r])
  if (k == 0) { summ[[sid]] <- cbind(base, data.table(n = 0L, events = 0L, epv_required = 10 * (K + k), epv_ok = FALSE, estimable = FALSE, note = "no evaluable cohort (3.4 planned exit)")); next }
  P <- rf_pool_data(B$df, SURV, cs, comps); d <- P$d
  epv_req <- 10 * (K + k); epv_ok <- sum(d$e) >= epv_req
  R <- rf_models(d, comps, P$covs)
  estimable <- epv_ok && R$M0$ok && R$M2$ok
  J <- rf_judge(R, comps)
  ## 模型表
  mt <- rbind(cbind(model = "M0", R$M0$tab), cbind(model = "M1", R$M1), cbind(model = "M2", R$M2$tab))
  models[[sid]] <- data.table(signature_id = sid, layer = elig$layer[r], K = K, k = k, mt, n = R$n, events = R$events, warn = fifelse(mt$model == "M0", R$M0$warn, fifelse(mt$model == "M2", R$M2$warn, "")))
  if (!is.null(J$pairs)) pairs[[sid]] <- data.table(signature_id = sid, layer = elig$layer[r], K = K, k = k, J$pairs, lrt_p = R$lrt_p)
  ## Uno C 逐世代與合併（S；τ 世代內第 90 百分位）
  uc <- rbindlist(lapply(cs, function(cn) { x <- d[cohort == cn]; u <- rf_uno_boot(x$t, x$e, x$S); data.table(signature_id = sid, cohort = cn, n = nrow(x), events = sum(x$e), t(u)) }))
  unoc[[sid]] <- uc
  pc <- rf_pool_c(uc$uno_c, uc$uno_lo, uc$uno_hi)
  m0 <- R$M0$tab
  overall <- isTRUE(m0$hr_lo > 1) && isTRUE(pc$pooled_c >= 0.60)
  summ[[sid]] <- cbind(base, data.table(n = R$n, events = R$events, epv_required = epv_req, epv_ok = epv_ok, estimable = estimable,
    m0_ok = R$M0$ok, m2_ok = R$M2$ok, m0_warn = R$M0$warn, m2_warn = R$M2$warn,
    m0_hr_sd = m0$hr_sd, m0_hr_lo = m0$hr_lo, m0_hr_hi = m0$hr_hi, m0_p = m0$p, lrt = R$lrt, lrt_df = R$lrt_df, lrt_p = R$lrt_p,
    pc, overall_signal = overall, max_abs_r_within = max(abs(R$r_within[upper.tri(R$r_within)])), max_vif = max(R$vif), zph_M0 = R$zph_M0, zph_M0_S = R$zph_M0_S, zph_M2 = R$zph_M2, zph_M2_comp_min = R$zph_M2_comp_min,
    n_pairs_item1 = J$n_item1, n_pairs_qualifying = J$n_qual, opposing = if (estimable) J$opposing else NA, tracked_pair = J$tracked, subtype = J$subtype,
    signal_cell = if (!estimable) NA_character_ else if (J$opposing & !overall) "opposing_no_signal" else if (J$opposing & overall) "opposing_with_signal" else if (overall) "no_opposing_with_signal" else "no_opposing_no_signal",
    partial_opposing = if (estimable) J$partial_opposing else NA, opposing_nocollin = if (estimable) J$opposing_nocollin else NA, note = ""))
  ## TCGA 描述（只在 03 狀態 ok 時）
  if (LOG[signature_id == sid & cohort == cfg$train, status] == "ok") {
    Pt <- rf_pool_data(B$df, SURV, cfg$train, comps); Rt <- rf_models(Pt$d, comps, Pt$covs); Jt <- rf_judge(Rt, comps)
    ut <- rf_uno_boot(Pt$d$t, Pt$d$e, Pt$d$S)
    tt <- rbind(cbind(model = "M0", Rt$M0$tab), cbind(model = "M1", Rt$M1), cbind(model = "M2", Rt$M2$tab))
    tcga[[sid]] <- data.table(signature_id = sid, layer = elig$layer[r], K = K, tt, n = Rt$n, events = Rt$events, lrt_p = Rt$lrt_p, uno_c = ut[["uno_c"]], uno_lo = ut[["uno_lo"]], uno_hi = ut[["uno_hi"]],
                         tcga_opposing_desc = if (Rt$M0$ok && Rt$M2$ok) Jt$opposing else NA, tcga_tracked = Jt$tracked, tcga_subtype = Jt$subtype)
  }
  rf_lg(sprintf("%-28s K=%d k=%d n=%d ev=%d est=%s opp=%s", sid, K, k, R$n, R$events, estimable, if (estimable) J$opposing else NA))
}
MODELS <- rbindlist(models, fill = TRUE); PAIRS <- rbindlist(pairs, fill = TRUE); SUMM <- rbindlist(summ, fill = TRUE); UNOC <- rbindlist(unoc, fill = TRUE); TCGA <- rbindlist(tcga, fill = TRUE)
fwrite(MODELS, out("step4_models")); fwrite(PAIRS, out("step4_pairs")); fwrite(SUMM, out("step4_summary")); fwrite(UNOC, out("step4_unoc_by_cohort")); fwrite(TCGA, out("step4_tcga"))

options(width = 220)
cat("\n=== 分母核對：凍結 k 與實際 k、EPV、可估計 ===\n")
print(SUMM[, .(signature_id, layer, K, k_frozen, k, events, epv_required, epv_ok, m0_ok, m2_ok, estimable)][k != k_frozen | !estimable])
PLAN_DENOM <- c(bladder = 27, kidney = 35)[[cancer]]
cat(sprintf("合格世代表可估計 %d；03 後無可評世代（計畫 3.4 已載明退出）%d；本步可估計 %d；計畫 4.9 分母 %d → %s；k 與凍結不同 %d（實際可評世代）\n",
            nrow(SUMM), sum(SUMM$k == 0), sum(SUMM$estimable), PLAN_DENOM, if (sum(SUMM$estimable) == PLAN_DENOM) "一致" else "不一致（需登記）", sum(SUMM$k != SUMM$k_frozen & SUMM$k > 0)))
if (any(!SUMM$estimable & SUMM$k > 0)) cat("注意：有 signature 在實際配適下不可估計，凍結分母將改變，需登記\n")
cat("\n=== 主判定（可估計者）：內含對立、次型、整體訊號分層 ===\n")
E <- SUMM[estimable == TRUE]
print(E[, .(n = .N, opposing = sum(opposing), a_summation = sum(subtype == "a_summation", na.rm = TRUE), b_masking = sum(subtype == "b_masking", na.rm = TRUE),
            overall_signal = sum(overall_signal), lrt_p_lt05 = sum(lrt_p < 0.05, na.rm = TRUE), any_item1 = sum(n_pairs_item1 > 0), collinear_flagged = sum(max_abs_r_within > 0.7 | max_vif > 5)), by = layer][order(layer)])
print(E[, .N, by = .(layer, signal_cell)][order(layer, signal_cell)])
cat("層 A 有效子集：\n"); print(E[valid_subset == TRUE, .(signature_id, K, k, opposing, tracked_pair, subtype, overall_signal, lrt_p = signif(lrt_p, 3))])
cat("\n敏感度欄位：6.13 部分對立", sum(E$partial_opposing), "| 6.14 不排共線", sum(E$opposing_nocollin), "\n")
cat("\n=== 被判對立者 ===\n"); print(E[opposing == TRUE, .(signature_id, layer, K, k, tracked_pair, subtype, m0_hr_sd = round(m0_hr_sd, 3), pooled_c = round(pooled_c, 3), lrt_p = signif(lrt_p, 3), max_abs_r_within = round(max_abs_r_within, 2))])
cat("\n=== pooled Uno C、M0 HR 分布 ===\n"); print(E[, .(pooled_c_median = round(median(pooled_c), 3), pooled_c_ge60 = sum(pooled_c >= 0.6), m0_hr_lo_gt1 = sum(m0_hr_lo > 1), m0_hr_hi_lt1 = sum(m0_hr_hi < 1), zph_M2_global_lt05 = sum(zph_M2 < 0.05, na.rm = TRUE), zph_M2_comp_lt05 = sum(zph_M2_comp_min < 0.05, na.rm = TRUE), zph_M0_S_lt05 = sum(zph_M0_S < 0.05, na.rm = TRUE))])
cat("\n=== TCGA 描述（不進分母）===\n")
if (nrow(TCGA)) { Tsum <- unique(TCGA[, .(signature_id, layer, tcga_opposing_desc, tcga_subtype)]); print(Tsum[, .(n = .N, opposing_desc = sum(tcga_opposing_desc, na.rm = TRUE)), by = layer])
  cmp <- merge(Tsum, E[, .(signature_id, opposing)], by = "signature_id"); print(cmp[, .N, by = .(tcga_opposing_desc, pooled_opposing = opposing)]) }
rf_lg("done:", cancer)
