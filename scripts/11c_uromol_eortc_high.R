# 11c_uromol_eortc_high.R — Step 11「UROMOL 只取 EORTC 高風險」（NMIBC 可轉用性層，不屬 H1、H2 分母；描述性，不做空分布）
# 對 UROMOL 旗標 independent 的完整係數 signature（去重複），在 EORTC 高風險子集計算 Uno C 與校正 HR（共變項依 lib_step2 UROMOL 定義，
#   EORTC 在子集內為常數會自動移除；EPV < 10 只留 T1），與全體 UROMOL 的 Step 2 結果並列。
# 輸出：results/step11_uromol_eortc_high_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"
source("scripts/lib_step2.R")
co <- readRDS("data/processed/cohorts_norm_v3.rds"); SC <- readRDS("results/scores_20260929.rds")
perf <- fread("results/step2_performance_20260929.csv")[variant == "zscore" & cohort == "UROMOL" & independence == "independent" & tier == "complete" & signature_id != "Jiang_2020_32884943"]
g <- get_cohort("UROMOL", co); hi <- g$cl$EORTC == 1
t <- g$t[hi]; e <- g$e[hi]; X <- g$def$covs(g$cl)[hi, , drop = FALSE]; samp <- g$cl$sample[hi]
cat("EORTC high: n", sum(hi), "events", sum(e), "| all UROMOL events", sum(g$e), "\n")
res <- rbindlist(lapply(perf$signature_id, function(sid) { s <- SC[[sid]]$UROMOL; sco <- s$score[match(samp, s$sample)]; z <- as.numeric(scale(sco))
  h <- adj_hr(t, e, z, X, g$def$single)
  data.table(signature_id = sid, n = length(t), events = sum(e), uno_c_high = uno_c(t, e, z), hr_high = h$hr, hr_lo_high = h$lo, covariates = h$note) }))
res <- merge(res, perf[, .(signature_id, uno_c_all = uno_c, hr_all = hr_sd, hr_lo_all = hr_lo)], by = "signature_id")
fwrite(res, sprintf("results/step11_uromol_eortc_high_%s.csv", date))
print(res[, .(n_sig = .N, med_uno_all = median(uno_c_all), med_uno_high = median(uno_c_high), n_C060_all = sum(uno_c_all >= 0.6), n_C060_high = sum(uno_c_high >= 0.6),
              n_hr_sig_all = sum(hr_lo_all > 1, na.rm = TRUE), n_hr_sig_high = sum(hr_lo_high > 1, na.rm = TRUE), n_both_high = sum(uno_c_high >= 0.6 & hr_lo_high > 1, na.rm = TRUE))], digits = 3)
