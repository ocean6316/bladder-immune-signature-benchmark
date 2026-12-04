# 02a_fidelity_check.R — Step 2a TCGA 實作忠實度檢查（設計 v2.1 Step 2a）
# 每個 signature 在 TCGA（OS）重算 Uno C、Harrell C（bootstrap 95% CI）、tdAUC 12/36/60 月，
# 對照抽取表解析出的原文訓練世代報告值；判準：Uno C < 0.55，或重算值低於原文同指標報告值超過 0.10。
# 輸入：results/scores_<date>.rds、scores_<date>_center.rds、results/reported_train_metrics_parsed_<date>.csv、signatures/signature_index.csv
# 輸出：results/fidelity_check_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(timeROC) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"
B <- if (length(args) > 1) as.integer(args[2]) else 1000
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")

co <- readRDS("data/processed/cohorts_norm_v3.rds")
idx <- fread("signatures/signature_index.csv", encoding = "UTF-8", colClasses = list(character = "pmid"))
rep <- fread(sprintf("results/reported_train_metrics_parsed_%s.csv", date), colClasses = "character")
cl <- co$TCGA$clin

uno_c <- function(t, e, s) concordance(Surv(t, e) ~ s, timewt = "n/G2", reverse = TRUE)$concordance
har_c <- function(t, e, s) concordance(Surv(t, e) ~ s, reverse = TRUE)$concordance
boot_ci <- function(t, e, s, f) { v <- replicate(B, { i <- sample(length(t), replace = TRUE); tryCatch(f(t[i], e[i], s[i]), error = function(err) NA) }); quantile(v, c(.025, .975), na.rm = TRUE) }
tdauc <- function(t, e, s) { tm <- c(12, 36, 60); ok <- tm < max(t); out <- rep(NA_real_, 3)
  if (any(ok)) { r <- tryCatch(timeROC(t, e, s, cause = 1, times = tm[ok], iid = FALSE), error = function(err) NULL)
    if (!is.null(r)) { a <- r$AUC; nm <- sub("^t=", "", names(a)); out[ok] <- as.numeric(a[match(as.character(tm[ok]), nm)]) } }
  out }

run <- function(variant) {
  sc <- readRDS(sprintf("results/scores_%s%s.rds", date, if (variant == "center") "_center" else ""))
  res <- list()
  for (sid in names(sc)) {
    s <- sc[[sid]][["TCGA"]]; if (is.null(s)) next
    d <- data.frame(sample = s$sample, score = s$score); d <- merge(d, cl[, c("sample", "OS", "OS.time")], by = "sample")
    d <- d[!is.na(d$OS.time) & d$OS.time > 0 & !is.na(d$OS), ]; if (nrow(d) < 20) next
    t <- d$OS.time; e <- d$OS; z <- as.numeric(scale(d$score))
    uc <- uno_c(t, e, z); hc <- har_c(t, e, z); ci <- boot_ci(t, e, z, uno_c); au <- tdauc(t, e, z)
    res[[sid]] <- data.table(signature_id = sid, variant = variant, n = nrow(d), events = sum(e), uno_c = uc, uno_lo = ci[1], uno_hi = ci[2], harrell_c = hc, auc12 = au[1], auc36 = au[2], auc60 = au[3])
    log(variant, sid, "UnoC", round(uc, 3))
  }
  rbindlist(res)
}
out <- rbind(run("zscore"), run("center"))
out <- merge(out, idx[, .(signature_id, pmid, score_type, extraction_status)], by = "signature_id", all.x = TRUE)
out <- merge(out, rep, by = "pmid", all.x = TRUE)
num <- function(x) suppressWarnings(as.numeric(x))
out[, rep_c := num(rep_cindex)]; out[, rep_a1 := num(rep_auc1)]; out[, rep_a3 := num(rep_auc3)]; out[, rep_a5 := num(rep_auc5)]; out[, rep_as := num(rep_auc_single)]
out[, gap_c := rep_c - harrell_c]                                    # 原文 C 多為 Harrell 型
out[, gap_auc := rowMeans(cbind(rep_a1 - auc12, rep_a3 - auc36, rep_a5 - auc60), na.rm = TRUE)]
out[is.nan(gap_auc), gap_auc := NA_real_]
out[is.na(gap_auc) & !is.na(rep_as), gap_auc := rep_as - rowMeans(cbind(auc12, auc36, auc60), na.rm = TRUE)]
out[, flag_lowC := uno_c < 0.55]
out[, flag_gap := (!is.na(gap_c) & gap_c > 0.10) | (!is.na(gap_auc) & gap_auc > 0.10)]
out[, fidelity_flag := flag_lowC | flag_gap]
out[, tier := fifelse(score_type %in% c("weighted_linear", "gene_pair", "gene_set") & !extraction_status %in% c("partial_no_coef"), "complete", "approx")]
setcolorder(out, c("signature_id", "pmid", "variant", "tier", "score_type", "n", "events", "uno_c", "uno_lo", "uno_hi", "harrell_c", "auc12", "auc36", "auc60", "rep_cindex", "rep_auc1", "rep_auc3", "rep_auc5", "rep_auc_single", "gap_c", "gap_auc", "flag_lowC", "flag_gap", "fidelity_flag"))
fwrite(out, sprintf("results/fidelity_check_%s.csv", date))
z <- out[variant == "zscore"]
cat("\n=== zscore: n =", nrow(z), " median UnoC", round(median(z$uno_c), 3), " flags lowC", sum(z$flag_lowC), " gap", sum(z$flag_gap, na.rm = TRUE), " any", sum(z$fidelity_flag, na.rm = TRUE), "\n")
print(z[fidelity_flag == TRUE, .(signature_id, tier, uno_c = round(uno_c, 3), harrell_c = round(harrell_c, 3), rep_cindex, rep_auc1, rep_auc3, rep_auc5, gap_c = round(gap_c, 3), gap_auc = round(gap_auc, 3))])
log("saved")
