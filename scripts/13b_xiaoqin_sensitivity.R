# 13b_xiaoqin_sensitivity.R — 第二抽取發現：Xiaoqin_2024_37740848 的 17 個係數在原文 Fig 4C 可讀（第一次抽取未讀圖，列近似計分層）。
# 依使用者決定（2026-10-03）：主分析不動，另以圖讀係數把它當完整係數 signature，重算 Step 2 到 4 作為敏感度。
#   計分：z-score 加權線性（缺失基因貢獻 0，同 Step 1）；指標：Uno C、Harrell C、校正 HR（lib_step2）；
#   空分布：N2（Step 3 同組 k = 17 隨機基因，套用本 signature 係數的隨機排列，遮蔽與缺失數相同的基因）1000 組；
#   判定：Step 4 三條件；範圍：原文宣稱全 BLCA → GSE31684、GSE48075、GSE32894、GSE13507（旗標皆 independent）；UROMOL 只描述。
#   H1 影響：分母 51 → 52，重現數依本 signature 判定加減。
# 用法：Rscript 13b_xiaoqin_sensitivity.R <date>
# 輸出：results/step13b_xiaoqin_sensitivity_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"
source("scripts/lib_step2.R"); source("scripts/lib_step3.R")
co <- readRDS("data/processed/cohorts_norm_v3.rds")
nd <- readRDS("results/random_null_distributions_20260929.rds")
SETS <- nd$sets; UNI <- nd$uni_weights; U <- nd$meta$universe; NSET <- nd$meta$NSET
x <- fread("signatures/second_extraction/batch3_20261003.csv", encoding = "UTF-8")[pmid == 37740848]
coef <- setNames(as.numeric(gsub("\u2212", "-", x$coefficient)), x$term)
k <- length(coef); stopifnot(k == 17)
st <- SETS$lin[[as.character(k)]]
if (is.null(st$perm)) { st$perm <- t(replicate(NSET, sample(k))) }   # k = 17 原只用於 N1/N3 時沒有排列表，則以 seed 2026 補抽

res <- rbindlist(lapply(c("GSE31684", "GSE48075", "GSE32894", "GSE13507_all", "UROMOL"), function(cn) {
  c0 <- build_cohort_data(cn, co, U); exf <- co[[c0$src]]$expr
  pres <- names(coef) %in% rownames(exf); m <- sum(!pres)
  if (mean(!pres) > 0.20) return(data.table(cohort = cn, status = "not_evaluable_missing", n_missing = m))
  mm <- as.matrix(exf[names(coef)[pres], , drop = FALSE]); z <- (mm - rowMeans(mm)) / apply(mm, 1, sd)
  sco <- colSums(z * coef[pres])[c0$samples]; zs <- as.numeric(scale(sco))
  h <- adj_hr(c0$t, c0$e, zs, c0$X, c0$single)
  W <- mask_w(matrix(coef[st$perm], nrow = NSET), st$mo, m)
  S <- lin_scores(c0$tZ$zscore, st$genes, W)
  nullc <- apply(S, 2, function(v) if (sd(v) > 0) uno_c(c0$t, c0$e, v) else NA_real_)
  uc <- uno_c(c0$t, c0$e, zs)
  data.table(cohort = cn, status = "ok", n = length(c0$t), events = sum(c0$e), n_missing = m, uno_c = uc, harrell_c = har_c(c0$t, c0$e, zs),
             hr_sd = h$hr, hr_lo = h$lo, hr_hi = h$hi, covariates = h$note, null_p05 = quantile(nullc, .05, na.rm = TRUE), null_p95 = quantile(nullc, .95, na.rm = TRUE),
             pct_rank = mean(nullc < uc, na.rm = TRUE), c1 = uc >= 0.60, c2 = !is.na(h$lo) & h$hr > 1 & h$lo > 1, c3 = uc > quantile(nullc, .95, na.rm = TRUE))
}), fill = TRUE)
res[, call := fifelse(c1 & c2 & c3, "reproduced", fifelse(c1 | c2, "partial", "not_reproduced"))]
res[, scope_consistent := cohort != "UROMOL"]
old <- fread("results/step2_performance_20260929.csv")[signature_id == "Xiaoqin_2024_37740848" & variant == "zscore", .(cohort, uno_c_equal_weight = uno_c, hr_equal_weight = hr_sd)]
res <- merge(res, old, by = "cohort", all.x = TRUE)
sig_call <- with(res[scope_consistent == TRUE & status == "ok"], if (all(call == "reproduced")) "reproduced" else if (any(call == "reproduced")) "partial" else "not_reproduced")
res[, signature_call := sig_call]
fwrite(res, sprintf("results/step13b_xiaoqin_sensitivity_%s.csv", date))
print(res[, .(cohort, n, events, n_missing, uno_c = round(uno_c, 3), uno_eq = round(uno_c_equal_weight, 3), hr = round(hr_sd, 2), hr_lo = round(hr_lo, 2), p95 = round(null_p95, 3), pct = round(pct_rank, 3), call)])
cat("signature call:", sig_call, "| H1 with Xiaoqin as complete tier:", 2 + (sig_call == "reproduced"), "/ 52 =", round((2 + (sig_call == "reproduced")) / 52, 3), "\n")
