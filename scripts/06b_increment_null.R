# 06b_increment_null.R — Step 6 補充：ΔC 的隨機組校準（非預先指定；依獨立審查建議，2026-09-29）
# 目的：ΔC ≥ 0.02 與 LRT 在小世代中容易偶然達到；以 Step 3 同組 ID 的主要空分布隨機組（N2；基因集為 N1），
#       在同一條文基線（step6_spec）上計算模型 1 的 ΔC 與 LRT，得到：
#       1. 每個組合觀察 ΔC 在隨機組 ΔC 分布中的百分位與經驗 p；
#       2. 每個世代「有增量」（ΔC ≥ 0.02 且 BH < 0.05）的偶然個數分布：對第 i 組隨機組，取該世代所有 signature 的第 i 組，
#          做與觀察值相同的 BH，數有增量的個數；1000 次得分布，與觀察個數比較。
# 只做 z-score 版；世代：primary 層合格組合與 UROMOL（NMIBC）。
# 用法：Rscript 06b_increment_null.R <date> <NCORE>
# 輸出：results/step6b_increment_null_combo_<date>.csv、step6b_increment_null_count_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix); library(parallel) })
rc <- "C:/專案/PDL1_manuscript/路線C_benchmark_20260919"; setwd(rc)
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"; NCORE <- if (length(args) > 1) as.integer(args[2]) else 8L
logm <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
source("scripts/lib_step2.R"); source("scripts/lib_step3.R")

co <- readRDS("data/processed/cohorts_norm_v3.rds")
inc <- fread(sprintf("results/step6_increment_%s.csv", date))[base == "step6_spec" & variant == "zscore"]
slog <- fread(sprintf("results/scoring_log_%s.csv", date))
SC <- readRDS(sprintf("results/scores_%s.rds", date))
nd <- readRDS(sprintf("results/random_null_distributions_%s.rds", date))
SETS <- nd$sets; UNI <- nd$uni_weights; info <- nd$info; U <- nd$meta$universe; NSET <- nd$meta$NSET

spec_X <- list(
  GSE31684 = function(cl) data.frame(stage = factor(cl$stage)),
  GSE48075 = function(cl) data.frame(stage = factor(cl$stage)),
  GSE32894 = function(cl) data.frame(T2plus = as.numeric(mk_T3(cl$Tstage) == "T2plus"), G3 = as.numeric(cl$grade == "G3")),
  GSE13507_all = function(cl) { T3 <- mk_T3(cl$Tstage); data.frame(T1 = as.numeric(T3 == "T1"), T2plus = as.numeric(T3 == "T2plus"), high = as.numeric(cl$grade == "high")) },
  UROMOL = function(cl) data.frame(T1 = as.numeric(cl$Tstage == "T1"), high = as.numeric(cl$grade == "high grade"), EORTC = cl$EORTC))
cohorts <- unique(inc$cohort)
need_full <- any(sapply(info[unique(inc$signature_id)], function(x) x$type == "gene_set"))
CD <- lapply(setNames(cohorts, cohorts), function(cn) { x <- build_cohort_data(cn, co, U, need_full); x$Xb <- spec_X[[cn]](x$cl); x })
rm(co); invisible(gc())

run_combo <- function(k) {
  r <- inc[k]; inf <- info[[r$signature_id]]; c0 <- CD[[r$cohort]]
  s <- SC[[r$signature_id]][[c0$src]]; sco <- s$score[match(c0$samples, s$sample)]; ok <- !is.na(sco)
  m <- slog[signature_id == r$signature_id & cohort == c0$src, n_missing]
  S <- null_scores(inf, inf$primary, c0, "zscore", m)[ok, , drop = FALSE]
  d <- data.frame(t = c0$t[ok], e = c0$e[ok], c0$Xb[ok, , drop = FALSE]); cc <- complete.cases(d); d <- d[cc, ]; S <- S[cc, , drop = FALSE]
  f0 <- coxph(Surv(t, e) ~ ., data = d); C0 <- uno_c(d$t, d$e, predict(f0, type = "lp")); ll0 <- f0$loglik[2]
  out <- t(vapply(seq_len(NSET), function(i) { v <- S[, i]; if (sd(v) == 0) return(c(NA_real_, NA_real_))
    d$z <- as.numeric(scale(v)); f1 <- tryCatch(coxph(Surv(t, e) ~ ., data = d), error = function(err) NULL)
    if (is.null(f1)) return(c(NA_real_, NA_real_))
    c(uno_c(d$t, d$e, predict(f1, type = "lp")) - C0, pchisq(2 * (f1$loglik[2] - ll0), 1, lower.tail = FALSE)) }, numeric(2)))
  list(k = k, C0 = C0, dC = out[, 1], p = out[, 2])
}
cl <- makeCluster(NCORE, outfile = "")
tmpf <- file.path(tempdir(), "step6b_env.rds")
saveRDS(list(inc = inc, info = info, CD = CD, SC = SC, slog = slog, SETS = SETS, UNI = UNI, U = U, NSET = NSET), tmpf)
clusterExport(cl, c("tmpf", "rc", "run_combo"))
clusterEvalQ(cl, { suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix) }); setwd(rc)
  source("scripts/lib_step2.R"); source("scripts/lib_step3.R"); list2env(readRDS(tmpf), globalenv()); NULL })
R <- parLapplyLB(cl, seq_len(nrow(inc)), run_combo)
stopCluster(cl); unlink(tmpf)
chk <- max(abs(sapply(R, `[[`, "C0") - inc$c0)); logm("model 0 C vs step6: max |diff|", signif(chk, 3)); stopifnot(chk < 1e-8)

cb <- rbindlist(lapply(R, function(x) { r <- inc[x$k]; ok <- !is.na(x$dC)
  data.table(signature_id = r$signature_id, cohort = r$cohort, layer_role = r$layer_role, obs_dC = r$dC, obs_p = r$lrt_p, increment = r$increment,
             null_n = sum(ok), null_dC_p50 = median(x$dC[ok]), null_dC_p95 = quantile(x$dC[ok], .95), pct_rank = mean(x$dC[ok] < r$dC),
             emp_p_dC = (1 + sum(x$dC[ok] >= r$dC)) / (1 + sum(ok)), null_rate_dC002_raw05 = mean(x$dC[ok] >= 0.02 & x$p[ok] < 0.05)) }))
fwrite(cb, sprintf("results/step6b_increment_null_combo_%s.csv", date))

## 每世代偶然「有增量」個數（同組 ID、同 BH）
cnt <- rbindlist(lapply(split(seq_along(R), paste(inc$cohort, inc$layer_role)), function(ix) {
  dCm <- sapply(R[ix], `[[`, "dC"); pm <- sapply(R[ix], `[[`, "p")      # NSET × n_sig
  nc <- vapply(seq_len(NSET), function(i) { p <- pm[i, ]; ok <- !is.na(p); sum(dCm[i, ok] >= 0.02 & p.adjust(p[ok], "BH") < 0.05) }, numeric(1))
  n02 <- rowSums(dCm >= 0.02, na.rm = TRUE)
  data.table(cohort = inc$cohort[ix[1]], layer_role = inc$layer_role[ix[1]], set_index = seq_len(NSET), n_sig = length(ix), chance_increment = nc, chance_dC_ge_002 = n02,
             obs_increment = sum(inc$increment[ix]), obs_dC_ge_002 = sum(inc$dC[ix] >= 0.02))
}))
fwrite(cnt, sprintf("results/step6b_increment_null_count_%s.csv", date))

options(width = 200)
cat("\n=== per cohort: observed vs chance ===\n")
print(cnt[, .(n_sig = n_sig[1], obs_increment = obs_increment[1], chance_mean = round(mean(chance_increment), 2), chance_q95 = quantile(chance_increment, .95),
              p_chance_ge_obs = mean(chance_increment >= obs_increment[1]),
              obs_dC_ge_002 = obs_dC_ge_002[1], chance_dC002_mean = round(mean(chance_dC_ge_002), 1), chance_dC002_q95 = quantile(chance_dC_ge_002, .95)), by = .(cohort, layer_role)])
tot <- cnt[layer_role == "primary", .(chance = sum(chance_increment), obs = sum(obs_increment[1])), by = set_index]
cat("\nprimary layer total: observed", sum(unique(cnt[layer_role == "primary", .(cohort, obs_increment)])$obs_increment), "| chance mean", round(mean(tot$chance), 2),
    "| P(chance >= observed)", mean(tot$chance >= sum(unique(cnt[layer_role == "primary", .(cohort, obs_increment)])$obs_increment)), "\n")
cat("\n=== combos with increment: observed dC vs random ===\n")
print(cb[increment == TRUE, .(cohort, signature_id, obs_dC = round(obs_dC, 3), null_p50 = round(null_dC_p50, 3), null_p95 = round(null_dC_p95, 3), emp_p_dC = round(emp_p_dC, 3), null_rate = round(null_rate_dC002_raw05, 3))])
cat("\nnull dC median by cohort:\n"); print(cb[, .(med_null_p50 = round(median(null_dC_p50), 3), med_null_p95 = round(median(null_dC_p95), 3), med_rate = round(median(null_rate_dC002_raw05), 3)), by = cohort])
logm("saved")
