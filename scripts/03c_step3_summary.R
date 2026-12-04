# 03c_step3_summary.R — Step 3 結果彙總（供逐步報告用；不做 Step 4 判定）
# 輸入：results/step3_null_summary_<date><tag>.csv、step3_calibration_<date><tag>.csv、step3_chance_count_<date><tag>.csv
# 輸出：results/step3_report_tables_<date><tag>.csv（長表：table、group、指標）與螢幕摘要
set.seed(2026)
suppressPackageStartupMessages(library(data.table))
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"; tag <- if (length(args) > 1) args[2] else ""
s <- fread(sprintf("results/step3_null_summary_%s%s.csv", date, tag))
cal <- fread(sprintf("results/step3_calibration_%s%s.csv", date, tag))
cnt <- fread(sprintf("results/step3_chance_count_%s%s.csv", date, tag))
out <- list()

## A. 每世代 × 空分布：隨機組第 50/95 百分位中位數、signature 高於第 95 百分位數（全部 / 主分析合格格）
A <- s[, .(n = .N, med_p50 = median(p50), med_p95 = median(p95), n_gt_p95 = sum(obs_gt_p95), n_gt_p975 = sum(obs_gt_p975), n_lt_p05 = sum(obs_lt_p05),
           n_bh05 = sum(emp_p_bh < 0.05), n_elig = sum(eligible_main), n_elig_gt_p95 = sum(obs_gt_p95 & eligible_main),
           n_elig_bh05 = sum(emp_p_bh < 0.05 & eligible_main)), by = .(variant, null, cohort)]
out$A <- A

## B. signature 層級（主分析合格：complete 且 independent 且範圍一致；主要空分布 N2，基因集 N1）
e <- s[eligible_main == TRUE]
sig_level <- function(d, col) d[, .(n_cohorts = .N, n_beat = sum(get(col))), by = .(variant, signature_id)][
  , .(n_sig = .N, beat_all = sum(n_beat == n_cohorts), beat_some = sum(n_beat > 0 & n_beat < n_cohorts), beat_none = sum(n_beat == 0)), by = variant]
B <- rbind(
  cbind(null = "primary(N2)", pct = "p95", sig_level(e[primary_null == TRUE], "obs_gt_p95")),
  cbind(null = "primary(N2)", pct = "p975", sig_level(e[primary_null == TRUE], "obs_gt_p975")),
  cbind(null = "N1", pct = "p95", sig_level(e[null == "N1"], "obs_gt_p95")),
  cbind(null = "N3", pct = "p95", sig_level(e[null == "N3"], "obs_gt_p95")))
out$B <- B

## C. 通過主要空分布的 signature 清單（zscore）與 center 版是否一致
C <- dcast(e[primary_null == TRUE], signature_id + cohort ~ variant, value.var = c("obs_uno_c", "p95", "obs_gt_p95"))
C <- C[obs_gt_p95_zscore | obs_gt_p95_center]
out$C <- C

## D. 反向（低於主要空分布第 5 百分位）
out$D <- s[primary_null == TRUE & obs_lt_p05 == TRUE, .(variant, signature_id, cohort, obs_uno_c, p05, eligible_main)]

## E. 判定校準：Step 4 完整規則套到主要空分布的偶然率
E <- cal[tier == "complete" & n_eligible_cohorts > 0, .(n_sig = .N, expected_chance_count = sum(chance_all_eligible),
         median_rate = median(chance_all_eligible), max_rate = max(chance_all_eligible)), by = .(variant, threshold, percentile)]
Ecnt <- cnt[, .(null_mean = mean(chance_count), null_q95 = quantile(chance_count, .95), null_q99 = quantile(chance_count, .99), null_max = max(chance_count),
                p_ge1 = mean(chance_count >= 1), p_ge2 = mean(chance_count >= 2)), by = .(variant, threshold, percentile)]
out$E <- merge(E, Ecnt, by = c("variant", "threshold", "percentile"))

## F. 單一世代的偶然重現率（主分析合格格，thr 0.60、p95）：由 chance_by_cohort 解析
cb <- cal[threshold == 0.60 & percentile == 0.95 & tier == "complete", .(variant, signature_id, k, eligible_cohorts, chance_by_cohort)]
cb <- cb[, { x <- strsplit(strsplit(chance_by_cohort, ";")[[1]], "="); .(cohort = sapply(x, `[`, 1), rate = as.numeric(sapply(x, `[`, 2))) }, by = .(variant, signature_id, k, eligible_cohorts)]
cb <- cb[mapply(function(c, el) c %in% strsplit(el, ";")[[1]], cohort, eligible_cohorts)]
out$F <- cb[, .(n = .N, mean_rate = mean(rate), median_rate = median(rate), max_rate = max(rate)), by = .(variant, cohort)]

res <- rbindlist(lapply(names(out), function(nm) { d <- copy(out[[nm]]); d[, table := nm]; d }), fill = TRUE)
fwrite(res, sprintf("results/step3_report_tables_%s%s.csv", date, tag))
options(width = 200)
for (nm in names(out)) { cat("\n=== ", nm, " ===\n"); print(out[[nm]], digits = 3) }
