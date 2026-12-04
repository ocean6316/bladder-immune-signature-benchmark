# 路線 F 凍結前：pooled 框架對「內含對立」的操作特性模擬（計畫 v3 4.8 (c)、4.9）
# 用法：Rscript --encoding=UTF-8 scripts/02h_power_simulation.R <cancer> <attribution tag> <out_date> [NREP=200]
# 只用真實表現量算成分分數；結局全部模擬（不讀任何臨床／存活欄位）。
# 情境：S0 無訊號（只有分期）；S1 整體分數有訊號、無對立（HR 1.5 per SD）；S2 注入對立對 HR 1.3 per SD（一正一負）；S3 注入 HR 1.5。
# 每個可套用且可估計的 signature 在其合格世代（step1_eligible_cohorts）上：分期為世代特定係數（log 2）；事件數以行政型截斷固定為各世代已公開事件數。
# 判準同計畫 4.3：第 1 項（M2 中一對方向相反且各自區間不含 1）、第 3 項（M2 對 M0 概似比 p < 0.05）、第 4 項（該對 |r| ≤ 0.7 且 VIF ≤ 5）；次型 (a)(b) 以 M1 判。
# 輸出：results/step1_sim_per_signature_<cancer>_<date>.csv（每 signature 每情境的判定率）、results/step1_sim_panel_<cancer>_<date>.csv（面板層級：零假設第 95 百分位、各注入比例的偵測力與可偵測超額數）
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival) })
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; tag <- args[2]; odate <- args[3]; NREP <- if (length(args) >= 4) as.integer(args[4]) else 200L
base <- "C:/專案/PDL1_manuscript"; rf <- file.path(base, "路線F_成分抵銷_20261103")
cfg <- switch(cancer,
  bladder = list(root = file.path(base, "路線C_benchmark_20260919"), cohorts = "data/processed/cohorts_norm_v3.rds",
                 events = c(GSE31684 = 65, GSE48075 = 45, GSE32894 = 25, GSE13507 = 32)),
  kidney  = list(root = file.path(base, "companion_project"), cohorts = "data/processed/cohorts_norm_v2.rds",
                 events = c(RECA = 30, EMTAB1980 = 23, CPTAC = 32)))
lg <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "
")
out <- function(stem) file.path(rf, "results", sprintf("%s_%s_%s.csv", stem, cancer, odate))
co <- readRDS(file.path(cfg$root, cfg$cohorts))
EX <- lapply(co[names(cfg$events)], function(x) { m <- as.matrix(x$expr); rownames(m) <- toupper(rownames(m)); m }); rm(co); invisible(gc())
lg(cancer, "| 只保留 expr；結局全部模擬")
zrow <- function(m) { s <- apply(m, 1, sd); m <- m[is.finite(s) & s > 0, , drop = FALSE]; (m - rowMeans(m)) / apply(m, 1, sd) }
Z <- lapply(EX, zrow); rm(EX); invisible(gc())

att <- fread(file.path(rf, "data/processed", sprintf("gene_attribution_%s_%s.csv", cancer, tag)), colClasses = list(character = "pmid"))
att[, gene_used := toupper(gene_used)]
named_classes <- c("lymphoid", "myeloid", "stromal", "endothelial", "proliferation", "tumor_epithelial")
comp_v2 <- function(d) { d <- copy(d); d[, comp := ifelse(attribution %in% named_classes, attribution, "residual")]
  cnt <- d[, .N, by = comp]; small <- cnt[comp != "residual" & N < 2, comp]; d[comp %in% small, comp := "residual"]; d }
elig <- fread(file.path(rf, "results", sprintf("step1_eligible_cohorts_%s.csv", odate))); elig <- elig[elig$cancer == cancer & elig$pooled_m2_estimable == 1]
lg("signatures:", nrow(elig))

## 成分分數（pooled 資料框）：基因層 z，C_k = Σ coef z / Σ|coef|，S = Σ w_k C_k（恆等，保證 M0 ⊂ M2）
build <- function(sid, cohorts) {
  d <- comp_v2(att[signature_id == sid & !is.na(coefficient)])
  comps <- unique(d$comp); named <- setdiff(comps, "residual")
  rows <- list()
  for (cn in cohorts) {
    Zc <- Z[[cn]]; C <- list(); w <- c(); ok <- TRUE
    for (k in comps) {
      g <- d[comp == k & gene_used %in% rownames(Zc)]
      need <- if (k == "residual") 1 else 2
      if (nrow(g) < need) { ok <- FALSE; break }
      wk <- sum(abs(g$coefficient)); C[[k]] <- colSums(Zc[g$gene_used, , drop = FALSE] * g$coefficient) / wk; w[k] <- wk
    }
    if (!ok) next
    df <- as.data.table(C); df[, cohort := cn]; df[, S := Reduce(`+`, lapply(comps, function(k) w[k] * C[[k]]))]
    rows[[cn]] <- df
  }
  if (!length(rows)) return(NULL)
  list(df = rbindlist(rows, fill = TRUE), comps = comps, named = named)
}
fit_cox <- function(f, data) tryCatch(coxph(f, data = data, ties = "efron"), error = function(e) NULL)
bad <- function(m) is.null(m) || any(!is.finite(coef(m))) || any(abs(coef(m)) >= 5) || any(sqrt(diag(vcov(m))) >= 5)
judge <- function(df, comps, pair_hint) {
  # 回傳 list(opp, lrt_p, pair, subtype, collin)
  comps_av <- comps[sapply(comps, function(k) sd(df[[k]]) > 0)]
  if (length(comps_av) < 2) return(list(opp = NA, lrt_p = NA, subtype = NA, est = FALSE))
  stage_terms <- paste(grep("^stage_", names(df), value = TRUE), collapse = " + ")
  m0 <- fit_cox(as.formula(paste("Surv(time, event) ~ S +", stage_terms, "+ strata(cohort)")), df)
  m2 <- fit_cox(as.formula(paste("Surv(time, event) ~", paste(comps_av, collapse = " + "), "+", stage_terms, "+ strata(cohort)")), df)
  if (bad(m0) || bad(m2)) return(list(opp = NA, lrt_p = NA, subtype = NA, est = FALSE))
  lrt_p <- pchisq(2 * (m2$loglik[2] - m0$loglik[2]), df = length(comps_av) - 1, lower.tail = FALSE)
  b <- coef(m2)[comps_av]; se <- sqrt(diag(vcov(m2)))[comps_av]; lo <- b - 1.96 * se; hi <- b + 1.96 * se
  sig <- (lo > 0) | (hi < 0)
  opp <- FALSE; subtype <- NA_character_; best <- -Inf
  # 共線：成分對相關與 VIF（以世代內置中後的成分計）
  X <- as.matrix(df[, ..comps_av]); X <- apply(X, 2, function(v) v - ave(v, df$cohort))
  R <- suppressWarnings(cor(X)); vif <- tryCatch(diag(solve(R)), error = function(e) rep(Inf, length(comps_av)))
  for (i in seq_along(comps_av)) for (j in seq_along(comps_av)) if (i < j && sig[i] && sig[j] && sign(b[i]) != sign(b[j])) {
    if (abs(R[i, j]) > 0.7 || vif[i] > 5 || vif[j] > 5) next
    opp <- TRUE; prod <- abs(b[i] * b[j])
    if (prod > best) { best <- prod
      m1i <- fit_cox(as.formula(paste("Surv(time, event) ~", comps_av[i], "+", stage_terms, "+ strata(cohort)")), df)
      m1j <- fit_cox(as.formula(paste("Surv(time, event) ~", comps_av[j], "+", stage_terms, "+ strata(cohort)")), df)
      s1 <- function(m, k) { if (bad(m)) return(c(NA, NA)); bb <- coef(m)[k]; ss <- sqrt(diag(vcov(m)))[k]; c(bb, (bb - 1.96 * ss > 0) | (bb + 1.96 * ss < 0)) }
      a <- s1(m1i, comps_av[i]); bb <- s1(m1j, comps_av[j])
      subtype <- if (isTRUE(a[2] == 1) && isTRUE(bb[2] == 1) && sign(a[1]) != sign(bb[1])) "a" else "b" }
  }
  list(opp = opp && lrt_p < 0.05, lrt_p = lrt_p, subtype = subtype, est = TRUE)
}
simulate_outcome <- function(df, lp) {
  df <- copy(df); df[, lp := lp]
  df[, time := rexp(.N, rate = exp(lp))]
  df[, event := 0L]
  for (cn in unique(df$cohort)) { e <- cfg$events[[cn]]; idx <- which(df$cohort == cn); tt <- df$time[idx]
    cut <- sort(tt)[min(e, length(tt))]; ev <- tt <= cut; df$event[idx] <- as.integer(ev); df$time[idx] <- pmin(tt, cut) }
  df
}
res <- list()
for (r in seq_len(nrow(elig))) {
  sid <- elig$signature_id[r]; cohorts <- strsplit(elig$eligible_cohorts[r], ";")[[1]]
  B <- build(sid, cohorts); if (is.null(B)) next
  df0 <- B$df; comps <- B$comps
  # 注入對：具名成分依基因數最大的兩個；層 B 用具名對殘餘
  nn <- att[signature_id == sid, .N, by = attribution][attribution %in% B$named][order(-N)]
  pair <- if (length(B$named) >= 2) nn$attribution[1:2] else c(B$named[1], "residual")
  if (any(is.na(pair)) || !all(pair %in% names(df0))) { lg(sid, "skip: pair not available", paste(pair, collapse = "|")); next }
  zc <- function(v) ave(v, df0$cohort, FUN = function(x) (x - mean(x)) / sd(x))
  stage_cols <- list(); for (cn in unique(df0$cohort)) stage_cols[[paste0("stage_", cn)]] <- as.numeric(df0$cohort == cn) * rbinom(nrow(df0), 1, 0.5)
  for (nm in names(stage_cols)) df0[[nm]] <- stage_cols[[nm]]
  stage_lp <- log(2) * Reduce(`+`, stage_cols)
  scen <- list(S0_null = stage_lp, S1_overall_HR1.5 = log(1.5) * zc(df0$S) + stage_lp,
               S2_opp_HR1.3 = log(1.3) * zc(df0[[pair[1]]]) - log(1.3) * zc(df0[[pair[2]]]) + stage_lp,
               S3_opp_HR1.5 = log(1.5) * zc(df0[[pair[1]]]) - log(1.5) * zc(df0[[pair[2]]]) + stage_lp)
  for (sn in names(scen)) {
    opp <- logical(NREP); est <- logical(NREP); sub_a <- 0L
    for (i in seq_len(NREP)) { # 分期每次重抽，使分期與分數獨立
      df <- simulate_outcome(df0, scen[[sn]])
      j <- judge(df, comps, pair); est[i] <- isTRUE(j$est); opp[i] <- isTRUE(j$opp); if (isTRUE(j$opp) && identical(j$subtype, "a")) sub_a <- sub_a + 1L }
    res[[length(res) + 1]] <- data.table(cancer = cancer, signature_id = sid, layer = elig$layer[r], K = length(comps), k = length(cohorts),
      pooled_events = sum(cfg$events[cohorts]), pair = paste(pair, collapse = "|"), scenario = sn, nrep = NREP,
      rate_estimable = mean(est), rate_opposing = mean(opp), rate_subtype_a_given_opp = if (sum(opp)) sub_a / sum(opp) else NA_real_)
  }
  lg(sid, "done")
}
PS <- rbindlist(res); fwrite(PS, out("step1_sim_per_signature"))
cat("\n=== 每 signature 判定率（情境 × 層，中位數與平均）===\n")
print(PS[, .(n_sig = .N, mean_rate = round(mean(rate_opposing), 3), median_rate = round(median(rate_opposing), 3), mean_estimable = round(mean(rate_estimable), 3)), by = .(scenario, layer)][order(scenario, layer)])

## 面板層級：零假設下面板計數的第 95 百分位（獨立 Bernoulli 近似，為 N4 面板離散度的下限），各注入比例的偵測力
panel <- function(sub, label) {
  p0 <- sub[scenario == "S0_null", rate_opposing]; n <- length(p0); if (n < 3) return(NULL)
  null_counts <- replicate(10000, sum(rbinom(n, 1, p0))); p95 <- quantile(null_counts, 0.95)
  rows <- list()
  for (sn in c("S1_overall_HR1.5", "S2_opp_HR1.3", "S3_opp_HR1.5")) {
    d <- sub[scenario == sn, rate_opposing]
    for (f in c(0, 0.1, 0.2, 0.3, 0.5, 1)) {
      cnt <- replicate(5000, { inj <- rbinom(n, 1, f); sum(rbinom(n, 1, ifelse(inj == 1, d, p0))) })
      rows[[length(rows) + 1]] <- data.table(cancer = cancer, panel = label, n = n, scenario = sn, inject_fraction = f,
        null_p50 = median(null_counts), null_p95 = p95, expected_count = mean(cnt), power_exceed_p95 = mean(cnt > p95), excess_over_null_median = mean(cnt) - median(null_counts))
    }
  }
  rbindlist(rows)
}
PL <- rbindlist(list(panel(PS, "all"), panel(PS[layer == "A"], "layerA"), panel(PS[layer == "B"], "layerB")))
fwrite(PL, out("step1_sim_panel"))
cat("\n=== 面板：零假設第 95 百分位與偵測力（S2 = 對立 HR 1.3、S3 = HR 1.5；S1 = 整體訊號無對立的假陽性）===\n")
print(PL[inject_fraction %in% c(0, 0.2, 0.3, 0.5, 1), .(panel, n, scenario, inject_fraction, null_p95, expected_count = round(expected_count, 1), power = round(power_exceed_p95, 2))])
lg("done")
