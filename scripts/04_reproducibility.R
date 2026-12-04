# 04_reproducibility.R — Step 4 重現判定（設計 v2.1 Step 4）
# 單一組合（signature × 範圍一致且 independent 的世代）判定「重現」需同時滿足：
#   1. Uno C ≥ 0.60；2. 校正 HR per SD > 1 且 95% CI 下限 > 1；3. Uno C 高於主要空分布（N2；基因集 Yi 2022 為 N1）第 95 百分位。
# 「部分」：滿足 1 或 2 之一但非全部；「未重現」：1 與 2 皆未滿足；「反向」旗標：Uno C 低於主要空分布第 5 百分位。
# signature 層級：合格世代全部重現 =「重現」；部分世代重現 =「部分」；皆未重現 =「未重現」；無合格世代 =「無法判定」（不進分母）。
# 重複 signature（使用者 2026-09-29 決定選項 A）：Jiang 2020（32884943）與 Tang 2020（32763782）相同，主分析只保留 Tang 2020
#   （發表較早；旗標取兩篇聯集，GSE13507、GSE32894 因 Tang 2020 原文用過而非獨立），當 2 個計為敏感度。
# 判定校準：同一規則套到主要空分布每一組（同組 ID 跨世代），得「偶然重現」個數分布，與觀察數比較。
# 多重性：主要空分布經驗 p 值，每世代 × 計分版本 × 空分布一個 family（排除重複者後）做 BH。
# 同時輸出敏感度格（門檻 0.55/0.65、第 97.5 百分位、center 版、重複當 2 個、含近似計分層），Step 11 彙整。
# 用法：Rscript 04_reproducibility.R <date>
# 輸出：results/step4_combo_calls_<date>.csv、step4_signature_calls_<date>.csv、step4_summary_grid_<date>.csv、step4_chance_count_<date>.csv
set.seed(2026)
suppressPackageStartupMessages(library(data.table))
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
DUP_DROP <- "Jiang_2020_32884943"; DUP_KEEP <- "Tang_2020_32763782"

perf <- fread(sprintf("results/step2_performance_%s.csv", date), colClasses = list(character = "pmid"))
s3 <- fread(sprintf("results/step3_null_summary_%s.csv", date))
nd <- readRDS(sprintf("results/random_null_distributions_%s.rds", date))
NSET <- nd$meta$NSET; info <- nd$info
stopifnot(isTRUE(all.equal(perf[signature_id == DUP_DROP, uno_c], perf[signature_id == DUP_KEEP, uno_c])))

## 組合表：範圍一致層且 independent（complete 為主分析；approx 為敏感度）
base <- perf[independence == "independent" & in_primary_layer == TRUE & tier %in% c("complete", "approx")]
prim <- s3[primary_null == TRUE, .(signature_id, cohort, variant, null, p05, p95, p975, emp_p)]
base <- merge(base, prim, by = c("signature_id", "cohort", "variant"), all.x = TRUE)
stopifnot(!anyNA(base$p95))

call_combo <- function(d, thr, pctcol) {
  d <- copy(d)
  d[, c1 := uno_c >= thr][, c2 := !is.na(hr_lo) & hr_sd > 1 & hr_lo > 1][, c3 := uno_c > get(pctcol)]
  d[, status := fifelse(c1 & c2 & c3, "reproduced", fifelse(c1 | c2, "partial", "not_reproduced"))]
  d[, reverse := uno_c < p05]
  d
}
call_sig <- function(d) d[, .(n_cohorts = .N, cohorts = paste(cohort, collapse = ";"), n_reproduced = sum(status == "reproduced"),
                             n_partial = sum(status == "partial"), n_reverse = sum(reverse), tier = tier[1], scope_claim = scope_claim[1],
                             status = fifelse(all(status == "reproduced"), "reproduced", fifelse(any(status == "reproduced"), "partial", "not_reproduced"))),
                         by = .(signature_id, variant)]

## 偶然分布：同一規則套到主要空分布各組
chance_all <- function(sid, variant, cohorts, thr, pct) {
  inf <- info[[sid]]
  pv <- lapply(cohorts, function(cn) { r <- nd$null[[paste(sid, cn, variant, inf$primary, sep = "|")]]
    p <- r$C >= thr & r$C > quantile(r$C, pct, na.rm = TRUE) & r$hr_lo > 1; p[is.na(p)] <- FALSE; p })
  list(all = Reduce(`&`, pv), by = setNames(sapply(pv, mean), cohorts))
}

grid <- CJ(variant = c("zscore", "center"), threshold = c(0.55, 0.60, 0.65), percentile = c(0.95, 0.975),
           dup = c("merge", "keep"), tiers = c("complete", "complete+approx"))
grid[, main := variant == "zscore" & threshold == 0.60 & percentile == 0.95 & dup == "merge" & tiers == "complete"]
summ <- list(); cnts <- list(); main_combo <- NULL; main_sig <- NULL
for (gi in seq_len(nrow(grid))) {
  G <- grid[gi]
  d <- base[variant == G$variant & (tier == "complete" | G$tiers == "complete+approx")]
  if (G$dup == "merge") d <- d[signature_id != DUP_DROP]
  d <- call_combo(d, G$threshold, if (G$percentile == 0.95) "p95" else "p975")
  sg <- call_sig(d)
  ch <- lapply(sg$signature_id, function(sid) chance_all(sid, G$variant, d[signature_id == sid, cohort], G$threshold, G$percentile))
  am <- sapply(ch, `[[`, "all")                     # NSET × n_sig
  null_count <- rowSums(am); obs <- sum(sg$status == "reproduced")
  exp_combo <- sum(unlist(lapply(ch, `[[`, "by")))
  summ[[gi]] <- cbind(G, data.table(n_sig_judged = nrow(sg), n_reproduced = obs, n_partial = sum(sg$status == "partial"), n_not = sum(sg$status == "not_reproduced"),
    prop_reproduced = obs / nrow(sg), H1_supported = obs / nrow(sg) < 0.5,
    chance_expected = mean(null_count), chance_q95 = quantile(null_count, .95), chance_max = max(null_count), p_chance_ge_obs = mean(null_count >= obs),
    n_combo = nrow(d), n_combo_reproduced = sum(d$status == "reproduced"), combo_chance_expected = exp_combo,
    n_combo_partial = sum(d$status == "partial"), n_combo_reverse = sum(d$reverse)))
  cnts[[gi]] <- data.table(grid_row = gi, variant = G$variant, threshold = G$threshold, percentile = G$percentile, dup = G$dup, tiers = G$tiers,
                           set_index = seq_len(NSET), chance_count = null_count)
  if (G$threshold == 0.60 & G$percentile == 0.95 & G$dup == "merge" & G$tiers == "complete") {
    d[, combo_chance := mapply(function(sid, cn) ch[[match(sid, sg$signature_id)]]$by[[cn]], signature_id, cohort)]
    sg[, chance_all_cohorts := sapply(ch, function(x) mean(x$all))]
    main_combo <- rbind(main_combo, d); main_sig <- rbind(main_sig, sg)
  }
}
summ <- rbindlist(summ); cnts <- rbindlist(cnts)

## 多重性：排除重複者後，每世代 × 版本 × 空分布一個 family 做 BH
s3d <- s3[signature_id != DUP_DROP]
s3d[, emp_p_bh_dedup := p.adjust(emp_p, "BH"), by = .(cohort, variant, null)]
main_combo <- merge(main_combo, s3d[, .(signature_id, cohort, variant, null, emp_p_bh_dedup)], by = c("signature_id", "cohort", "variant", "null"), all.x = TRUE)
bh <- main_combo[, .(n_combo = .N, n_gt_p95 = sum(c3), n_bh05 = sum(emp_p_bh_dedup < 0.05), bh_signatures = paste(signature_id[emp_p_bh_dedup < 0.05], collapse = ";")), by = .(variant, cohort)]

keep_cols <- c("signature_id", "pmid", "variant", "cohort", "layer", "endpoint", "n", "events", "uno_c", "uno_lo", "uno_hi", "hr_sd", "hr_lo", "hr_hi", "covariates",
               "scope_claim", "tier", "null", "p05", "p95", "p975", "emp_p", "emp_p_bh_dedup", "c1", "c2", "c3", "status", "reverse", "combo_chance")
setcolorder(main_combo, keep_cols); main_combo <- main_combo[, ..keep_cols]; setorder(main_combo, variant, signature_id, cohort)
setorder(main_sig, variant, signature_id)
fwrite(main_combo, sprintf("results/step4_combo_calls_%s.csv", date))
fwrite(main_sig, sprintf("results/step4_signature_calls_%s.csv", date))
fwrite(summ, sprintf("results/step4_summary_grid_%s.csv", date))
fwrite(cnts, sprintf("results/step4_chance_count_%s.csv", date))
fwrite(bh, sprintf("results/step4_bh_%s.csv", date))

options(width = 220)
cat("\n=== main setting (zscore, 0.60, p95, merge, complete) and center ===\n")
print(summ[threshold == 0.60 & percentile == 0.95 & dup == "merge" & tiers == "complete"], digits = 3)
cat("\n=== combo status by cohort (complete, merge, 0.60, p95) ===\n")
print(dcast(main_combo, variant + cohort ~ status, fun.aggregate = length, value.var = "signature_id"))
cat("\n=== reproduced / partial signatures ===\n")
print(main_sig[status != "not_reproduced", .(variant, signature_id, n_cohorts, cohorts, n_reproduced, status, chance_all_cohorts)])
cat("\n=== reproduced combos ===\n")
print(main_combo[status == "reproduced", .(variant, signature_id, cohort, uno_c = round(uno_c, 3), p95 = round(p95, 3), hr = round(hr_sd, 2), hr_lo = round(hr_lo, 2))])
cat("\n=== reverse combos ===\n"); print(main_combo[reverse == TRUE, .(variant, signature_id, cohort, uno_c = round(uno_c, 3), p05 = round(p05, 3))])
cat("\n=== BH ===\n"); print(bh)
cat("\n=== sensitivity grid (zscore) ===\n")
print(summ[variant == "zscore", .(threshold, percentile, dup, tiers, n_sig_judged, n_reproduced, prop = round(prop_reproduced, 3), chance_expected = round(chance_expected, 3), p_chance_ge_obs)])
log("saved")
