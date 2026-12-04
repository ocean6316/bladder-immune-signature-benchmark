# 02_evaluate.R
# 每個 signature x 世代的預後與預測評估、benchmark、隨機 signature 對照、可重現性判定。
# 輸入：data/processed/cohorts_norm_v3.rds、results/scores_<date>.rds、signatures/signature_index.csv
# 輸出：results/eval_prognostic_<date>.csv   每 signature x 世代：C-index(95%CI)、tdAUC 12/36/60、HR per SD 校正版、logrank p、n、events
#       results/eval_ici_<date>.csv          IMvigor210、GSE176307：response AUC(95%CI)、OS HR per SD（IMvigor210 校正 IC、TMB）
#       results/eval_benchmark_<date>.csv    stage-only、T-effector、TMB、PD-L1 IC 的同指標
#       results/eval_random_<date>.csv       每 signature x 世代：隨機 signature C-index 分布（第 50/95 百分位）、signature 百分位排名
#       results/eval_reproducibility_<date>.csv  可重現判定與總分
#       results/eval_increment_<date>.csv    signature+stage vs stage-only 的 C-index 增幅與 LRT
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(timeROC); library(pROC) })
rc <- "C:/專案/PDL1_manuscript/路線C_benchmark_20260919"; setwd(rc)
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260920"
N_RANDOM <- if (length(args) > 1) as.integer(args[2]) else 1000
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")

co <- readRDS("data/processed/cohorts_norm_v3.rds")
sc <- readRDS(sprintf("results/scores_%s.rds", date))
idx <- fread("signatures/signature_index.csv", encoding = "UTF-8")
teff <- c("CD8A","GZMA","GZMB","IFNG","CXCL9","CXCL10","PRF1","TBX21")
zs <- function(m) { m <- as.matrix(m); (m - rowMeans(m)) / apply(m, 1, sd) }

## endpoint per cohort（主 endpoint）
endpoint <- list(TCGA = c("OS", "OS.time"), GSE13507 = c("OS", "OS.time"), GSE31684 = c("OS", "OS.time"),
                 GSE32894 = c("DSS", "DSS.time"), GSE48075 = c("OS", "OS.time"), UROMOL = c("PFS", "PFS.time"),
                 GSE87304 = c("OS", "OS.time"), IMvigor210 = c("OS", "OS.time"), GSE176307 = c("OS", "OS.time"))
prog_cohorts <- c("GSE13507", "GSE31684", "GSE32894", "GSE48075", "UROMOL", "GSE87304")
ici_cohorts <- c("IMvigor210", "GSE176307")

surv_df <- function(cn, score) {
  cl <- co[[cn]]$clin; ep <- endpoint[[cn]]
  d <- data.frame(sample = cl$sample, time = cl[[ep[2]]], event = cl[[ep[1]]],
                  age = if ("age" %in% names(cl)) cl$age else NA, sex = if ("sex" %in% names(cl)) cl$sex else NA,
                  stage = if ("stage" %in% names(cl)) cl$stage else NA, stringsAsFactors = FALSE)
  d$score <- score[match(d$sample, names(score))]
  d <- d[!is.na(d$time) & d$time > 0 & !is.na(d$event) & !is.na(d$score), ]
  d$z <- as.numeric(scale(d$score)); d
}

cindex_ci <- function(d, B = 1000) {
  f <- coxph(Surv(time, event) ~ z, data = d)
  c0 <- concordance(f)$concordance
  if (nrow(d) < 30) return(c(c0, NA, NA))
  bs <- replicate(B, { i <- sample(nrow(d), replace = TRUE); tryCatch(concordance(coxph(Surv(time, event) ~ z, data = d[i, ]))$concordance, error = function(e) NA) })
  c(c0, quantile(bs, c(0.025, 0.975), na.rm = TRUE))
}
tdauc <- function(d) {
  out <- rep(NA, 3); tm <- c(12, 36, 60); ok <- tm < max(d$time)
  if (any(ok)) { r <- tryCatch(timeROC(d$time, d$event, d$z, cause = 1, times = tm[ok], iid = FALSE), error = function(e) NULL)
    if (!is.null(r)) { a <- r$AUC; nm <- sub("^t=", "", names(a)); out[ok] <- as.numeric(a[match(as.character(tm[ok]), nm)]) } }
  out
}
adj_hr <- function(d) {
  covs <- c("z", if (sum(!is.na(d$age)) > 20) "age", if (length(unique(na.omit(d$sex))) == 2) "sex",
            if (length(unique(na.omit(d$stage))) >= 2) "I(stage %in% c('III','IV'))")
  f <- tryCatch(coxph(as.formula(paste("Surv(time, event) ~", paste(covs, collapse = " + "))), data = d), error = function(e) NULL)
  if (is.null(f)) return(c(NA, NA, NA, NA))
  s <- summary(f); c(s$conf.int["z", c(1, 3, 4)], s$coefficients["z", 5])
}
eval_prog <- function(d) {
  ci <- cindex_ci(d); au <- tdauc(d); hr <- adj_hr(d)
  grp <- d$z > median(d$z); lr <- tryCatch(survdiff(Surv(time, event) ~ grp, data = d)$pvalue, error = function(e) NA)
  data.table(n = nrow(d), events = sum(d$event), cindex = ci[1], cindex_lo = ci[2], cindex_hi = ci[3],
             auc12 = au[1], auc36 = au[2], auc60 = au[3], hr_sd = hr[1], hr_lo = hr[2], hr_hi = hr[3], hr_p = hr[4], logrank_p = lr)
}

## ---------- 1. 預後評估 ----------
log("prognostic evaluation")
prog <- list()
for (sid in names(sc)) for (cn in intersect(names(sc[[sid]]), c("TCGA", prog_cohorts, ici_cohorts))) {
  s <- sc[[sid]][[cn]]; score <- setNames(s$score, s$sample)
  d <- surv_df(cn, score); if (nrow(d) < 20 || sum(d$event) < 5) next
  prog[[length(prog) + 1]] <- cbind(data.table(signature_id = sid, cohort = cn, endpoint = endpoint[[cn]][1]), eval_prog(d))
}
prog <- rbindlist(prog); fwrite(prog, sprintf("results/eval_prognostic_%s.csv", date))

## ---------- 2. ICI 評估 ----------
log("ICI evaluation")
ici <- list()
for (sid in names(sc)) for (cn in intersect(names(sc[[sid]]), ici_cohorts)) {
  s <- sc[[sid]][[cn]]; score <- setNames(s$score, s$sample); cl <- co[[cn]]$clin
  resp <- cl$responder; sco <- score[match(cl$sample, names(score))]; ok <- !is.na(resp) & !is.na(sco)
  r <- tryCatch(roc(resp[ok], sco[ok], quiet = TRUE), error = function(e) NULL)
  auc_v <- if (is.null(r)) c(NA, NA, NA) else as.numeric(ci.auc(r))[c(2, 1, 3)]
  d <- surv_df(cn, score)
  if (cn == "IMvigor210") { d$IC <- cl$IC[match(d$sample, cl$sample)]; d$TMB <- cl$TMB[match(d$sample, cl$sample)]
    f <- tryCatch(coxph(Surv(time, event) ~ z + IC + log1p(TMB), data = d), error = function(e) NULL) } else {
    d$tmb <- cl$tmb[match(d$sample, cl$sample)]
    f <- tryCatch(coxph(Surv(time, event) ~ z + log1p(tmb), data = d), error = function(e) NULL) }
  hr <- if (is.null(f)) c(NA, NA, NA, NA) else c(summary(f)$conf.int["z", c(1, 3, 4)], summary(f)$coefficients["z", 5])
  ici[[length(ici) + 1]] <- data.table(signature_id = sid, cohort = cn, n_resp = sum(ok), auc = auc_v[1], auc_lo = auc_v[2], auc_hi = auc_v[3],
                                       os_hr_sd_adj = hr[1], os_hr_lo = hr[2], os_hr_hi = hr[3], os_hr_p = hr[4])
}
ici <- rbindlist(ici); fwrite(ici, sprintf("results/eval_ici_%s.csv", date))

## ---------- 3. Benchmark ----------
log("benchmarks")
bm <- list()
for (cn in c("TCGA", prog_cohorts, ici_cohorts)) {
  cl <- co[[cn]]$clin; ex <- co[[cn]]$expr
  te <- colMeans(zs(ex[intersect(teff, rownames(ex)), , drop = FALSE])); names(te) <- colnames(ex)
  d <- surv_df(cn, te); if (nrow(d) >= 20 && sum(d$event) >= 5) bm[[length(bm) + 1]] <- cbind(data.table(benchmark = "T-effector", cohort = cn), eval_prog(d))
  if (length(unique(na.omit(cl$stage))) >= 2) {
    d2 <- surv_df(cn, setNames(as.numeric(cl$stage %in% c("III", "IV")), cl$sample))
    if (nrow(d2) >= 20 && sum(d2$event) >= 5) bm[[length(bm) + 1]] <- cbind(data.table(benchmark = "stage_III_IV", cohort = cn), eval_prog(d2)) }
  if (cn %in% ici_cohorts) {
    tmb <- if (cn == "IMvigor210") cl$TMB else cl$tmb
    d3 <- surv_df(cn, setNames(log1p(tmb), cl$sample)); if (sum(!is.na(tmb)) > 20) bm[[length(bm) + 1]] <- cbind(data.table(benchmark = "TMB", cohort = cn), eval_prog(d3))
    resp <- cl$responder; ok <- !is.na(resp)
    for (nm in c("T-effector", "TMB")) { v <- if (nm == "T-effector") te[cl$sample] else tmb; ok2 <- ok & !is.na(v)
      r <- roc(resp[ok2], v[ok2], quiet = TRUE); bm[[length(bm) + 1]] <- data.table(benchmark = paste0(nm, "_response"), cohort = cn, n = sum(ok2), auc = as.numeric(auc(r))) }
  }
}
bm <- rbindlist(bm, fill = TRUE); fwrite(bm, sprintf("results/eval_benchmark_%s.csv", date))

## ---------- 4. 隨機 signature 對照 ----------
log("random signature null, N =", N_RANDOM)
uni <- fread("data/processed/gene_universe.csv")
pool <- uni$gene_symbol[uni$n_cohorts == length(co)]   # 九世代皆可測
rnd <- list()
sizes <- sort(unique(idx$n_genes[idx$signature_id %in% names(sc)]))
sizes <- sizes[!is.na(sizes) & sizes > 0]
null_c <- list()
for (k in sizes) {
  log("  k =", k)
  for (cn in c("TCGA", prog_cohorts, ici_cohorts)) {
    ex <- co[[cn]]$expr; ex <- ex[intersect(pool, rownames(ex)), , drop = FALSE]
    ex <- ex[apply(ex, 1, function(v) all(is.finite(v)) && sd(v) > 0), , drop = FALSE]; z <- zs(ex)
    cl <- co[[cn]]$clin; ep <- endpoint[[cn]]
    t <- cl[[ep[2]]]; e <- cl[[ep[1]]]; ok <- !is.na(t) & t > 0 & !is.na(e) & cl$sample %in% colnames(z); if (sum(ok) < 20 || sum(e[ok]) < 5) next
    zz <- z[, cl$sample[ok], drop = FALSE]; t <- t[ok]; e <- e[ok]
    cs <- replicate(N_RANDOM, {
      g <- sample(nrow(zz), min(k, nrow(zz))); w <- sample(c(-1, 1), length(g), replace = TRUE)
      s <- colSums(zz[g, , drop = FALSE] * w)
      tryCatch(concordance(Surv(t, e) ~ s)$concordance, error = function(err) NA_real_)
    })
    cs <- cs[!is.na(cs)]; if (length(cs) < 10) next
    cs <- pmax(cs, 1 - cs)   # 方向無關：取 max(C, 1-C)，與 signature 同樣處理
    null_c[[paste(k, cn)]] <- cs
    rnd[[length(rnd) + 1]] <- data.table(k = k, cohort = cn, null_p50 = median(cs), null_p95 = quantile(cs, 0.95), null_p05 = quantile(cs, 0.05))
  }
}
rnd <- rbindlist(rnd)
prog[, cindex_dir := pmax(cindex, 1 - cindex)]
prog <- merge(prog, idx[, .(signature_id, n_genes)], by = "signature_id", all.x = TRUE)
prog[, `:=`(null_p95 = NA_real_, pct_rank = NA_real_)]
for (i in seq_len(nrow(prog))) { key <- paste(prog$n_genes[i], prog$cohort[i]); cs <- null_c[[key]]
  if (!is.null(cs)) { prog$null_p95[i] <- quantile(cs, 0.95); prog$pct_rank[i] <- mean(cs < prog$cindex_dir[i]) } }
prog[, beats_random := !is.na(pct_rank) & pct_rank >= 0.95]
fwrite(rnd, sprintf("results/eval_random_null_%s.csv", date))
fwrite(prog, sprintf("results/eval_prognostic_%s.csv", date))
saveRDS(null_c, sprintf("results/random_null_distributions_%s.rds", date))

## ---------- 5. 可重現性判定 ----------
log("reproducibility")
rep <- prog[cohort %in% prog_cohorts]
rep[, reproduced := cindex >= 0.60 & !is.na(hr_lo) & (hr_lo > 1 | hr_hi < 1)]
rep[, partial := !reproduced & (cindex >= 0.60 | (!is.na(hr_lo) & (hr_lo > 1 | hr_hi < 1)))]
rep[, mibc := cohort %in% c("GSE31684", "GSE48075", "GSE87304")]
summ <- rep[, .(n_cohorts_evaluable = .N, n_reproduced = sum(reproduced), n_partial = sum(partial),
                n_reproduced_mibc = sum(reproduced & mibc), n_reproduced_nmibc = sum(reproduced & !mibc),
                n_beats_random = sum(beats_random, na.rm = TRUE), median_cindex = median(cindex_dir)), by = signature_id]
fwrite(summ, sprintf("results/eval_reproducibility_%s.csv", date))

## ---------- 6. 增量價值 ----------
log("incremental value over stage")
inc <- list()
for (sid in names(sc)) for (cn in intersect(names(sc[[sid]]), c("TCGA", prog_cohorts))) {
  s <- sc[[sid]][[cn]]; d <- surv_df(cn, setNames(s$score, s$sample)); d <- d[!is.na(d$stage), ]
  if (nrow(d) < 30 || length(unique(d$stage)) < 2) next
  f0 <- coxph(Surv(time, event) ~ I(stage %in% c("III","IV")), data = d); f1 <- coxph(Surv(time, event) ~ I(stage %in% c("III","IV")) + z, data = d)
  inc[[length(inc) + 1]] <- data.table(signature_id = sid, cohort = cn, c_stage = concordance(f0)$concordance, c_stage_sig = concordance(f1)$concordance,
                                       delta_c = concordance(f1)$concordance - concordance(f0)$concordance, lrt_p = anova(f0, f1)$`Pr(>|Chi|)`[2])
}
inc <- rbindlist(inc); inc[, lrt_q := p.adjust(lrt_p, "BH")]
fwrite(inc, sprintf("results/eval_increment_%s.csv", date))
log("done")
