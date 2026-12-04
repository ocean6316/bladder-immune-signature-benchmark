# 11a_sensitivity_regen.R — Step 11 需要重新產生空分布或觀察值的敏感度版本（設計 v2.1 Step 11）
# 以 Step 3 同組 ID 的主要空分布隨機組（lib_step3 重建；N2，基因集為 N1）計算：
#   A. Harrell C 版：範圍一致層（不論獨立性）完整係數組合的隨機組 Harrell C 第 95 百分位（z-score）。
#   B. GSE13507 改用 OS：GSE13507 全部組合的觀察 Uno C、Harrell C、校正 HR（共變項同 CSS 定義）與隨機組 Uno C 第 95 百分位。
#   C. 缺失門檻 30%：缺失 20% 到 30% 而在主分析不可評估的組合，重新計分（z-score 加權線性，缺失基因貢獻 0）並計算觀察值與隨機組第 95 百分位。
#   D. meta-PCNA 殘差化版的觀察校正 HR（殘差化分數；Uno C 與第 95 百分位沿用 Step 3 metapcna 輸出）。
# 用法：Rscript 11a_sensitivity_regen.R <date> <NCORE>
# 輸出：results/step11_regen_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix); library(parallel) })
rc <- "C:/專案/PDL1_manuscript/路線C_benchmark_20260919"; setwd(rc)
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"; NCORE <- if (length(args) > 1) as.integer(args[2]) else 8L
logm <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
source("scripts/lib_step2.R"); source("scripts/lib_step3.R")
D3 <- "20260929"
cohort_def$GSE13507_OS <- modifyList(cohort_def$GSE13507_all, list(ep = c("OS", "OS.time")))
co <- readRDS("data/processed/cohorts_norm_v3.rds")
perf <- fread(sprintf("results/step2_performance_%s.csv", D3))[variant == "zscore"]
scope <- fread(sprintf("results/signature_scope_%s.csv", D3))
slog <- fread(sprintf("results/scoring_log_%s.csv", D3))
flags <- fread("signatures/cohort_overlap_flags_20260929.csv", colClasses = list(character = "pmid"))
SC <- readRDS(sprintf("results/scores_%s.rds", D3))
nd <- readRDS(sprintf("results/random_null_distributions_%s.rds", D3))
SETS <- nd$sets; UNI <- nd$uni_weights; info <- nd$info; U <- nd$meta$universe; NSET <- nd$meta$NSET
mpg <- fread(sprintf("results/metapcna_genes_mapped_%s.csv", D3))$symbol

cohorts <- c("GSE31684", "GSE48075", "GSE32894", "GSE13507_all", "GSE13507_OS")
CD <- lapply(setNames(cohorts, cohorts), function(cn) build_cohort_data(cn, co, U, need_full = TRUE))
for (cn in cohorts) { ex <- co[[CD[[cn]]$src]]$expr; mg <- intersect(mpg, rownames(ex)); mm <- as.matrix(ex[mg, ]); mm <- mm[apply(mm, 1, sd) > 0, ]
  CD[[cn]]$pc <- apply((mm - rowMeans(mm)) / apply(mm, 1, sd), 2, median)[CD[[cn]]$samples]; CD[[cn]]$expr_full <- ex }
rm(co); invisible(gc())

## C. 缺失 20% 到 30% 的組合：重新計分
num <- function(x) suppressWarnings(as.numeric(x))
rescore <- function(sid, cn) {
  pm <- sub(".*_", "", sid); f <- list.files("signatures", pattern = paste0("^", pm, "_.*\\.csv$"), full.names = TRUE)[1]
  g <- fread(f, encoding = "UTF-8", colClasses = "character"); g <- g[!is.na(gene_symbol) & gene_symbol != ""]
  ex <- CD[[cn]]$expr_full; pres <- g$gene_symbol %in% rownames(ex); cf <- num(g$coefficient); cf[is.na(cf)] <- 0
  m <- as.matrix(ex[g$gene_symbol[pres], , drop = FALSE]); z <- (m - rowMeans(m)) / apply(m, 1, sd)
  s <- colSums(z * cf[pres]); list(score = s[CD[[cn]]$samples], n_missing = sum(!pres), frac = mean(!pres))
}
miss30 <- slog[cohort %in% c("GSE31684", "GSE48075", "GSE32894", "GSE13507") & status == "not_evaluable_missing" & frac_missing > 0.20 & frac_missing <= 0.30]
miss30[, cn := fifelse(cohort == "GSE13507", "GSE13507_all", cohort)]
logm("missing 20-30% combos:", nrow(miss30), paste(miss30$signature_id, miss30$cohort, collapse = "; "))

tasks <- list()
for (i in seq_len(nrow(perf))) { r <- perf[i]
  if (r$tier == "complete" && isTRUE(r$in_primary_layer) && r$cohort %in% cohorts) tasks[[length(tasks) + 1]] <- list(type = "harrell", sid = r$signature_id, cn = r$cohort)
  if (r$tier %in% c("complete", "approx") && r$cohort == "GSE13507_all") tasks[[length(tasks) + 1]] <- list(type = "os13507", sid = r$signature_id, cn = "GSE13507_OS")
  if (r$tier == "complete" && isTRUE(r$in_primary_layer) && r$cohort %in% cohorts) tasks[[length(tasks) + 1]] <- list(type = "metapcna_hr", sid = r$signature_id, cn = r$cohort) }
for (i in seq_len(nrow(miss30))) tasks[[length(tasks) + 1]] <- list(type = "miss30", sid = miss30$signature_id[i], cn = miss30$cn[i])
logm("tasks:", length(tasks))

run <- function(tk) {
  c0 <- CD[[tk$cn]]; inf <- info[[tk$sid]]
  if (tk$type == "miss30") { rs <- rescore(tk$sid, tk$cn); sco <- rs$score; m <- rs$n_missing }
  else { s <- SC[[tk$sid]][[c0$src]]; sco <- s$score[match(c0$samples, s$sample)]; m <- slog[signature_id == tk$sid & cohort == c0$src, n_missing] }
  ok <- !is.na(sco); t <- c0$t[ok]; e <- c0$e[ok]; X <- c0$X[ok, , drop = FALSE]
  if (tk$type == "metapcna_hr") { Q <- qr(cbind(1, c0$pc[ok])); r <- qr.resid(Q, sco[ok]); h <- adj_hr(t, e, as.numeric(scale(r)), X, c0$single)
    return(data.table(type = tk$type, signature_id = tk$sid, cohort = tk$cn, hr_sd = h$hr, hr_lo = h$lo, hr_hi = h$hi)) }
  z <- as.numeric(scale(sco[ok])); h <- adj_hr(t, e, z, X, c0$single)
  S <- null_scores(inf, inf$primary, c0, "zscore", m)[ok, , drop = FALSE]
  f <- if (tk$type == "harrell") har_c else uno_c
  nullv <- apply(S, 2, function(v) if (sd(v) > 0) f(t, e, v) else NA_real_)
  data.table(type = tk$type, signature_id = tk$sid, cohort = tk$cn, n = length(t), events = sum(e), n_missing = m,
             uno_c = uno_c(t, e, z), harrell_c = har_c(t, e, z), hr_sd = h$hr, hr_lo = h$lo, hr_hi = h$hi,
             null_p05 = quantile(nullv, .05, na.rm = TRUE), null_p95 = quantile(nullv, .95, na.rm = TRUE), null_p975 = quantile(nullv, .975, na.rm = TRUE))
}
cl <- makeCluster(NCORE); tmpf <- file.path(tempdir(), "step11_env.rds")
saveRDS(list(CD = CD, SC = SC, slog = slog, info = info, SETS = SETS, UNI = UNI, U = U, NSET = NSET, cohort_def = cohort_def), tmpf)
clusterExport(cl, c("tmpf", "rc", "run", "rescore", "num"))
clusterEvalQ(cl, { suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix) }); setwd(rc)
  source("scripts/lib_step2.R"); source("scripts/lib_step3.R"); list2env(readRDS(tmpf), globalenv()); NULL })
R <- rbindlist(parLapplyLB(cl, tasks, run), fill = TRUE); stopCluster(cl); unlink(tmpf)
R <- merge(R, unique(perf[, .(signature_id, tier, scope_claim)]), by = "signature_id", all.x = TRUE)
R[, pmid := sub(".*_", "", signature_id)]
R[, src := fifelse(grepl("^GSE13507", cohort), "GSE13507", cohort)]
R <- merge(R, flags[, .(pmid, src = cohort, independence)], by = c("pmid", "src"), all.x = TRUE)
fwrite(R, sprintf("results/step11_regen_%s.csv", date))
print(R[, .N, by = type])
print(R[type == "miss30"], digits = 3)
print(R[type == "os13507", .(n = .N, med_uno = median(uno_c), med_p95 = median(null_p95), n_hr_sig = sum(hr_lo > 1, na.rm = TRUE))])
logm("saved")
