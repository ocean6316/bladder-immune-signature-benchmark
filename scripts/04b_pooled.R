# 04b_pooled.R — Step 4b 跨世代整合（設計 v2.1 Step 4b）
# 主：one-stage stratified Cox。合併範圍一致且 independent 的世代個體資料（事件 < 20 者不納入），以世代為 strata，
#     score 在各世代內標準化；score 效應跨世代共用。校正變項取年齡、性別、分期二元，因定義與可得性因世代而異
#     （MIBC 世代為 stage III/IV、混合世代為 T2+、UROMOL 為 T1；GSE48075 無性別），採「世代特定係數」（變項 × 世代交互作用）。
#     層：primary = 該 signature 全部範圍一致獨立世代（MIBC 範圍者為 MIBC 層；全 BLCA 範圍者為 MIBC + 混合）；
#         MIBC = 其中的 GSE31684、GSE48075；NMIBC = UROMOL（transportability，單一世代，不稱 pooled）。不做含 NMIBC 的全部層合併。
# pooled 空分布（H2 次要）：以 Step 3 同組 ID 的主要空分布隨機組（N2；基因集為 N1）在各世代計分，跑同一個 stratified Cox，
#     得 pooled log HR 的空分布；報告第 95 百分位與經驗 p。隨機組分數以 lib_step3.R 重建，並與 Step 3 rds 的 Uno C 比對。
# 次：各世代 logit(Uno C)，SE 由 Step 2 bootstrap 95% CI 反推（(logit(hi) − logit(lo)) / 3.92）；k ≥ 3 用 REML + HKSJ（metafor），
#     k = 2 只報固定效應合併並標示，k = 1 只報該世代。只做 zscore 版（center 版 Step 2 未做 bootstrap）。
# 重複 signature 依使用者決定（選項 A）排除 Jiang_2020_32884943。
# 用法：Rscript 04b_pooled.R <date> <NCORE>
# 輸出：results/step4b_pooled_cox_<date>.csv、step4b_meta_logitC_<date>.csv、step4b_pooled_null_<date>.rds
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix); library(parallel) })
rc <- "C:/專案/PDL1_manuscript/路線C_benchmark_20260919"; setwd(rc)
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"; NCORE <- if (length(args) > 1) as.integer(args[2]) else 8L
logm <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
source("scripts/lib_step2.R"); source("scripts/lib_step3.R")
DUP_DROP <- "Jiang_2020_32884943"

co <- readRDS("data/processed/cohorts_norm_v3.rds")
perf <- fread(sprintf("results/step2_performance_%s.csv", date), colClasses = list(character = "pmid"))[signature_id != DUP_DROP]
slog <- list(zscore = fread(sprintf("results/scoring_log_%s.csv", date)), center = fread(sprintf("results/scoring_log_%s_center.csv", date)))
SC <- list(zscore = readRDS(sprintf("results/scores_%s.rds", date)), center = readRDS(sprintf("results/scores_%s_center.rds", date)))
nd <- readRDS(sprintf("results/random_null_distributions_%s.rds", date))
SETS <- nd$sets; UNI <- nd$uni_weights; info <- nd$info; U <- nd$meta$universe; NSET <- nd$meta$NSET

cohorts <- c("GSE31684", "GSE48075", "GSE32894", "GSE13507_all", "UROMOL")
need_full <- any(sapply(info, function(x) x$type == "gene_set"))
CD <- lapply(setNames(cohorts, cohorts), function(cn) build_cohort_data(cn, co, U, need_full))
rm(co); invisible(gc())
stage_bin <- c(GSE31684 = "stage34", GSE48075 = "stage34", GSE32894 = "T2plus", GSE13507_all = "T2plus", UROMOL = "T1")
for (cn in cohorts) { X <- CD[[cn]]$X; CD[[cn]]$Xc <- data.frame(age = X$age, sex = if ("sex" %in% names(X)) as.numeric(factor(X$sex)) - 1 else NA_real_, stage = X[[stage_bin[cn]]]) }
logm("cohorts ready; events:", paste(cohorts, sapply(CD, function(x) sum(x$e)), collapse = " "))

## 層定義
layers <- rbindlist(lapply(unique(perf$signature_id), function(sid) {
  p <- perf[signature_id == sid & variant == "zscore"]
  if (p$tier[1] != "complete") return(NULL)
  prim <- p[eligible_main == TRUE, cohort]; prim <- prim[vapply(prim, function(cn) sum(CD[[cn]]$e) >= 20, logical(1))]
  nm <- p[cohort == "UROMOL" & independence == "independent", cohort]
  rbindlist(list(data.table(signature_id = sid, layer = "primary", cohorts = list(prim)),
                 data.table(signature_id = sid, layer = "MIBC", cohorts = list(intersect(prim, c("GSE31684", "GSE48075")))),
                 data.table(signature_id = sid, layer = "NMIBC_UROMOL", cohorts = list(nm))))
}))
layers <- layers[lengths(cohorts) > 0]
logm("signatures:", uniqueN(layers$signature_id), "| layer rows:", nrow(layers))

## stratified Cox：score 共用效應，共變項世代特定
strat_cox <- function(dl) {
  d <- rbindlist(lapply(names(dl), function(cn) { x <- dl[[cn]]; data.table(t = x$t, e = x$e, z = x$z, cohort = cn, age = x$Xc$age, sex = x$Xc$sex, stage = x$Xc$stage) }))
  covs <- list()
  for (cn in names(dl)) for (v in c("age", "sex", "stage")) {
    vv <- d[cohort == cn, get(v)]
    if (all(is.na(vv)) || length(unique(na.omit(vv))) < 2) next
    nm <- paste(v, cn, sep = "_"); d[, (nm) := fifelse(cohort == cn, get(v), 0)]; covs[[length(covs) + 1]] <- nm
  }
  d <- d[complete.cases(d[, c("t", "e", "z", unlist(covs)), with = FALSE])]
  f <- as.formula(paste("Surv(t, e) ~ z +", paste(c(unlist(covs), "strata(cohort)"), collapse = " + ")))
  fit <- tryCatch(coxph(f, data = d), error = function(err) NULL)
  if (is.null(fit)) return(c(loghr = NA, se = NA, n = nrow(d), events = sum(d$e)))
  c(loghr = unname(coef(fit)["z"]), se = unname(sqrt(vcov(fit)["z", "z"])), n = nrow(d), events = sum(d$e))
}

## 單一 task：signature × variant，全部層（觀察值 + pooled 空分布）
run_task <- function(task) {
  sid <- task$sid; variant <- task$variant; inf <- info[[sid]]; t0 <- Sys.time()
  L <- layers[signature_id == sid]; allc <- unique(unlist(L$cohorts))
  obs_d <- list(); nul_S <- list(); chk <- c()
  for (cn in allc) {
    c0 <- CD[[cn]]; s <- SC[[variant]][[sid]][[c0$src]]
    sco <- s$score[match(c0$samples, s$sample)]; ok <- !is.na(sco)
    obs_d[[cn]] <- list(t = c0$t[ok], e = c0$e[ok], z = as.numeric(scale(sco[ok])), Xc = c0$Xc[ok, , drop = FALSE])
    m <- slog[[variant]][signature_id == sid & cohort == c0$src, n_missing]
    S <- null_scores(inf, inf$primary, c0, variant, m)[ok, , drop = FALSE]
    # 與 Step 3 rds 比對：前 20 組隨機組的 Uno C 必須相同
    ref <- nd$null[[paste(sid, cn, variant, inf$primary, sep = "|")]]$C[1:20]
    re <- apply(S[, 1:20, drop = FALSE], 2, function(v) if (sd(v) > 0) uno_c(obs_d[[cn]]$t, obs_d[[cn]]$e, v) else NA_real_)
    chk <- c(chk, max(abs(re - ref), na.rm = TRUE))
    nul_S[[cn]] <- S
  }
  out <- list()
  for (li in seq_len(nrow(L))) {
    cs <- L$cohorts[[li]]; ob <- strat_cox(obs_d[cs])
    nl <- vapply(seq_len(NSET), function(i) {
      dl <- lapply(setNames(cs, cs), function(cn) { v <- nul_S[[cn]][, i]; x <- obs_d[[cn]]; x$z <- if (sd(v) > 0) as.numeric(scale(v)) else rep(NA_real_, length(v)); x })
      if (any(sapply(dl, function(x) anyNA(x$z)))) return(NA_real_)
      strat_cox(dl)[["loghr"]] }, numeric(1))
    out[[li]] <- list(signature_id = sid, variant = variant, layer = L$layer[li], cohorts = paste(cs, collapse = ";"), k = length(cs),
                      obs = ob, null_loghr = nl)
  }
  cat(format(Sys.time(), "%H:%M:%S"), "task", sid, variant, "done in", round(as.numeric(difftime(Sys.time(), t0, units = "secs"))), "s | max |dC| vs Step 3:", signif(max(chk), 3), "\n")
  list(res = out, chk = max(chk))
}

tasks <- c(lapply(unique(layers$signature_id), function(s) list(sid = s, variant = "zscore")), lapply(unique(layers$signature_id), function(s) list(sid = s, variant = "center")))
tasks <- tasks[order(-sapply(tasks, function(tk) info[[tk$sid]]$type == "gene_set"))]
tmpf <- file.path(tempdir(), "step4b_env.rds")
saveRDS(list(CD = CD, SC = SC, slog = slog, nd = nd, SETS = SETS, UNI = UNI, info = info, U = U, NSET = NSET, layers = layers), tmpf)
cl <- makeCluster(NCORE, outfile = "")
clusterExport(cl, c("tmpf", "rc", "strat_cox", "run_task"))
clusterEvalQ(cl, { suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix) }); setwd(rc)
  source("scripts/lib_step2.R"); source("scripts/lib_step3.R"); list2env(readRDS(tmpf), globalenv()); NULL })
R <- parLapplyLB(cl, tasks, run_task)
stopCluster(cl); unlink(tmpf)
maxchk <- max(sapply(R, `[[`, "chk")); logm("random-set rebuild vs Step 3 rds: max |dC|", signif(maxchk, 3)); stopifnot(maxchk < 1e-8)
R <- unlist(lapply(R, `[[`, "res"), recursive = FALSE)

pc <- rbindlist(lapply(R, function(r) { nl <- r$null_loghr[!is.na(r$null_loghr)]; o <- r$obs
  data.table(signature_id = r$signature_id, variant = r$variant, layer = r$layer, cohorts = r$cohorts, k = r$k, n = o[["n"]], events = o[["events"]],
             hr = exp(o[["loghr"]]), hr_lo = exp(o[["loghr"]] - 1.96 * o[["se"]]), hr_hi = exp(o[["loghr"]] + 1.96 * o[["se"]]),
             p = 2 * pnorm(-abs(o[["loghr"]] / o[["se"]])), null_n = length(nl), null_hr_p50 = exp(median(nl)), null_hr_p95 = exp(quantile(nl, .95)),
             null_emp_p = (1 + sum(nl >= o[["loghr"]])) / (1 + length(nl))) }))
pc[, sig_pos := hr_lo > 1][, beats_null95 := hr > null_hr_p95]
pc <- merge(pc, unique(perf[, .(signature_id, scope_claim)]), by = "signature_id")
setorder(pc, variant, layer, -hr_lo)
fwrite(pc, sprintf("results/step4b_pooled_cox_%s.csv", date))
saveRDS(R, sprintf("results/step4b_pooled_null_%s.rds", date))

## 次：REML + HKSJ on logit(Uno C)（zscore）
lg <- function(x) log(x / (1 - x))
ma <- rbindlist(lapply(split(layers[layer != "NMIBC_UROMOL"], by = c("signature_id", "layer")), function(L) {
  d <- perf[signature_id == L$signature_id & variant == "zscore" & cohort %in% L$cohorts[[1]]]
  d[, yi := lg(uno_c)][, sei := (lg(uno_hi) - lg(uno_lo)) / 3.92]
  k <- nrow(d); base <- data.table(signature_id = L$signature_id, layer = L$layer, cohorts = paste(d$cohort, collapse = ";"), k = k)
  if (k == 1) return(cbind(base, method = "single", C = d$uno_c, C_lo = d$uno_lo, C_hi = d$uno_hi, tau2 = NA_real_, I2 = NA_real_))
  f <- if (k == 2) metafor::rma(yi, sei = sei, data = d, method = "FE") else metafor::rma(yi, sei = sei, data = d, method = "REML", test = "knha")
  ilg <- function(x) 1 / (1 + exp(-x))
  cbind(base, method = if (k == 2) "FE (k=2, tau2 not estimated)" else "REML+HKSJ", C = ilg(f$b[1]), C_lo = ilg(f$ci.lb), C_hi = ilg(f$ci.ub),
        tau2 = if (k == 2) NA_real_ else f$tau2, I2 = if (k == 2) NA_real_ else f$I2)
}))
setorder(ma, layer, -C_lo)
fwrite(ma, sprintf("results/step4b_meta_logitC_%s.csv", date))

options(width = 220)
cat("\n=== pooled stratified Cox, primary layer: summary ===\n")
print(pc[layer == "primary", .(n_sig = .N, k1 = sum(k == 1), n_sig_pos = sum(sig_pos), n_beats_null95 = sum(beats_null95), n_both = sum(sig_pos & beats_null95),
                               med_hr = round(median(hr), 3)), by = variant])
cat("\n=== pooled, MIBC and NMIBC layers ===\n")
print(pc[layer != "primary", .(n_sig = .N, n_sig_pos = sum(sig_pos), n_beats_null95 = sum(beats_null95), n_both = sum(sig_pos & beats_null95), med_hr = round(median(hr), 3)), by = .(variant, layer)])
cat("\n=== top 10 primary (zscore) by lower CI ===\n")
print(pc[variant == "zscore" & layer == "primary"][1:10, .(signature_id, k, cohorts, events, hr = round(hr, 2), hr_lo = round(hr_lo, 2), hr_hi = round(hr_hi, 2), null_hr_p95 = round(null_hr_p95, 2), null_emp_p = round(null_emp_p, 3))])
cat("\n=== meta logit C (zscore) summary ===\n")
print(ma[, .(n = .N, med_C = round(median(C), 3), n_Clo_gt_050 = sum(C_lo > 0.5), n_C_ge_060 = sum(C >= 0.60)), by = .(layer, method)])
print(ma[layer == "primary"][1:10])
logm("saved")
