# 02_step2_performance.R — Step 2 獨立世代預後表現（設計 v2.1）
# 每個 signature × 獨立預後世代 × 計分版本：Uno C（zscore 版附 bootstrap 95% CI）、Harrell C、tdAUC 12/36/60、
# 依世代預先指定共變項的校正 HR per SD（EPV < 10 時只校正一個變項）。
# 同時輸出每世代的 benchmark：T-effector（tGE8）與臨床基線模型的 Uno C。
# 輸入：cohorts_norm_v3.rds、scores_<date>.rds、scores_<date>_center.rds、cohort_overlap_flags_20260929.csv、signature_scope_<date>.csv
# 輸出：results/step2_performance_<date>.csv、results/step2_cohort_benchmarks_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(timeROC) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"
B <- if (length(args) > 1) as.integer(args[2]) else 1000
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
co <- readRDS("data/processed/cohorts_norm_v3.rds")
flags <- fread("signatures/cohort_overlap_flags_20260929.csv", colClasses = list(character = "pmid"))
scope <- fread(sprintf("results/signature_scope_%s.csv", date), colClasses = list(character = "pmid"))
teff <- c("CD8A","GZMA","GZMB","IFNG","CXCL9","CXCL10","PRF1","TBX21")

## 世代定義：endpoint、層、共變項（v2.1 資料表）
mk_T3 <- function(x) { x <- as.character(x); ifelse(grepl("^p?Ta", x), "Ta", ifelse(grepl("^p?T1", x), "T1", ifelse(grepl("^p?T[2-4]", x), "T2plus", NA))) }
cohort_def <- list(
  GSE31684 = list(src = "GSE31684", ep = c("OS", "OS.time"), layer = "MIBC", subset = NULL,
                  covs = function(cl) data.frame(age = cl$age, sex = cl$sex, stage34 = as.numeric(cl$stage %in% c("III","IV"))), single = "stage34"),
  GSE48075 = list(src = "GSE48075", ep = c("OS", "OS.time"), layer = "MIBC", subset = NULL,
                  covs = function(cl) data.frame(age = cl$age, stage34 = as.numeric(cl$stage %in% c("III","IV"))), single = "stage34"),
  GSE32894 = list(src = "GSE32894", ep = c("DSS", "DSS.time"), layer = "mixed", subset = NULL,
                  covs = function(cl) data.frame(age = cl$age, sex = cl$sex, T2plus = as.numeric(mk_T3(cl$Tstage) == "T2plus"), G3 = as.numeric(cl$grade == "G3")), single = "T2plus"),
  GSE13507_all = list(src = "GSE13507", ep = c("CSS", "CSS.time"), layer = "mixed", subset = NULL,
                  covs = function(cl) { T3 <- mk_T3(cl$Tstage); data.frame(age = cl$age, sex = cl$sex, T1 = as.numeric(T3 == "T1"), T2plus = as.numeric(T3 == "T2plus"), high = as.numeric(cl$grade == "high")) }, single = "T2plus"),
  GSE13507_NMIBC = list(src = "GSE13507", ep = c("CSS", "CSS.time"), layer = "NMIBC", subset = function(cl) cl$invasiveness == "non-muscle invasive",
                  covs = function(cl) data.frame(age = cl$age, sex = cl$sex, T1 = as.numeric(mk_T3(cl$Tstage) == "T1"), high = as.numeric(cl$grade == "high")), single = "T1"),
  UROMOL = list(src = "UROMOL", ep = c("PFS", "PFS.time"), layer = "NMIBC", subset = NULL,
                  covs = function(cl) data.frame(age = cl$age, sex = cl$sex, T1 = as.numeric(cl$Tstage == "T1"), high = as.numeric(cl$grade == "high grade"), EORTC = cl$EORTC, BCG = as.numeric(cl$BCG == "yes")), single = "T1")
)

uno_c <- function(t, e, s) concordance(Surv(t, e) ~ s, timewt = "n/G2", reverse = TRUE)$concordance
har_c <- function(t, e, s) concordance(Surv(t, e) ~ s, reverse = TRUE)$concordance
boot_ci <- function(t, e, s) { v <- replicate(B, { i <- sample(length(t), replace = TRUE); tryCatch(uno_c(t[i], e[i], s[i]), error = function(err) NA) }); quantile(v, c(.025, .975), na.rm = TRUE) }
tdauc <- function(t, e, s) { tm <- c(12, 36, 60); ok <- tm < max(t); out <- rep(NA_real_, 3)
  if (any(ok)) { r <- tryCatch(timeROC(t, e, s, cause = 1, times = tm[ok], iid = FALSE), error = function(err) NULL)
    if (!is.null(r)) { a <- r$AUC; nm <- sub("^t=", "", names(a)); out[ok] <- as.numeric(a[match(as.character(tm[ok]), nm)]) } }
  out }
adj_hr <- function(t, e, z, X, single) {
  X <- X[, sapply(X, function(v) length(unique(na.omit(v))) > 1), drop = FALSE]
  events <- sum(e); df <- ncol(X); epv <- if (df > 0) events / df else Inf
  if (epv < 10 && single %in% names(X)) { X <- X[, single, drop = FALSE]; note <- sprintf("EPV<10, single covariate %s", single) } else note <- paste(names(X), collapse = "+")
  d <- data.frame(t = t, e = e, z = z, X); d <- d[complete.cases(d), ]
  f <- tryCatch(coxph(Surv(t, e) ~ ., data = d), error = function(err) NULL)
  if (is.null(f)) return(list(hr = NA, lo = NA, hi = NA, p = NA, note = note, n = nrow(d)))
  s <- summary(f); list(hr = s$conf.int["z", 1], lo = s$conf.int["z", 3], hi = s$conf.int["z", 4], p = s$coefficients["z", 5], note = note, n = nrow(d))
}
base_c <- function(t, e, X, single) {
  X <- X[, sapply(X, function(v) length(unique(na.omit(v))) > 1), drop = FALSE]
  if (sum(e) / ncol(X) < 10 && single %in% names(X)) X <- X[, single, drop = FALSE]
  d <- data.frame(t = t, e = e, X); d <- d[complete.cases(d), ]
  f <- coxph(Surv(t, e) ~ ., data = d); uno_c(d$t, d$e, predict(f, type = "lp"))
}

get_cohort <- function(cn) {
  def <- cohort_def[[cn]]; cl <- co[[def$src]]$clin; ex <- co[[def$src]]$expr
  if (!is.null(def$subset)) { keep <- def$subset(cl); cl <- cl[keep, ]; ex <- ex[, cl$sample] }
  t <- cl[[def$ep[2]]]; e <- cl[[def$ep[1]]]; ok <- !is.na(t) & t > 0 & !is.na(e)
  list(def = def, cl = cl[ok, ], ex = ex[, cl$sample[ok]], t = t[ok], e = e[ok])
}

## benchmarks
bm <- list()
for (cn in names(cohort_def)) {
  g <- get_cohort(cn); X <- g$def$covs(g$cl)
  te <- colMeans(t(scale(t(g$ex[intersect(teff, rownames(g$ex)), , drop = FALSE]))))
  tc <- uno_c(g$t, g$e, te); tci <- boot_ci(g$t, g$e, te); th <- adj_hr(g$t, g$e, as.numeric(scale(te)), X, g$def$single)
  bc <- base_c(g$t, g$e, X, g$def$single)
  bm[[cn]] <- data.table(cohort = cn, layer = g$def$layer, endpoint = g$def$ep[1], n = length(g$t), events = sum(g$e),
                         teff_uno_c = tc, teff_lo = tci[1], teff_hi = tci[2], teff_hr_sd = th$hr, teff_hr_lo = th$lo, teff_hr_hi = th$hi, teff_hr_p = th$p,
                         clinical_baseline_uno_c = bc, covariates = th$note)
  log("benchmark", cn, "n", length(g$t), "events", sum(g$e), "Teff UnoC", round(tc, 3), "baseline C", round(bc, 3), "|", th$note)
}
fwrite(rbindlist(bm), sprintf("results/step2_cohort_benchmarks_%s.csv", date))

## signatures
res <- list()
for (variant in c("zscore", "center")) {
  sc <- readRDS(sprintf("results/scores_%s%s.rds", date, if (variant == "center") "_center" else ""))
  for (cn in names(cohort_def)) {
    g <- get_cohort(cn); X <- g$def$covs(g$cl)
    for (sid in names(sc)) {
      s <- sc[[sid]][[g$def$src]]; if (is.null(s)) next
      sco <- s$score[match(g$cl$sample, s$sample)]; ok <- !is.na(sco); if (sum(ok) < 20 || sum(g$e[ok]) < 5) next
      t <- g$t[ok]; e <- g$e[ok]; z <- as.numeric(scale(sco[ok])); Xo <- X[ok, , drop = FALSE]
      uc <- uno_c(t, e, z); ci <- if (variant == "zscore") boot_ci(t, e, z) else c(NA, NA)
      hc <- har_c(t, e, z); au <- tdauc(t, e, z); h <- adj_hr(t, e, z, Xo, g$def$single)
      pm <- sub(".*_", "", sid)
      fl <- flags[pmid == pm & cohort == g$def$src, independence]; if (!length(fl)) fl <- NA_character_
      sp <- scope[signature_id == sid]
      res[[length(res) + 1]] <- data.table(signature_id = sid, pmid = pm, variant = variant, cohort = cn, layer = g$def$layer, endpoint = g$def$ep[1],
        n = length(t), events = sum(e), uno_c = uc, uno_lo = ci[1], uno_hi = ci[2], harrell_c = hc, auc12 = au[1], auc36 = au[2], auc60 = au[3],
        hr_sd = h$hr, hr_lo = h$lo, hr_hi = h$hi, hr_p = h$p, covariates = h$note, independence = fl,
        scope_claim = sp$scope_claim[1], tier = sp$tier[1],
        in_primary_layer = g$def$layer %in% strsplit(sp$primary_layers[1], ";")[[1]],
        eligible_main = (fl == "independent") & (g$def$layer %in% strsplit(sp$primary_layers[1], ";")[[1]]) & sp$tier[1] == "complete")
    }
    log(variant, cn, "done")
  }
}
res <- rbindlist(res)
fwrite(res, sprintf("results/step2_performance_%s.csv", date))
z <- res[variant == "zscore"]
cat("\n=== Step 2 summary (zscore) ===\n")
print(z[, .(n_sig = .N, median_unoC = round(median(uno_c), 3), n_C_ge_060 = sum(uno_c >= 0.60), n_HR_sig_pos = sum(hr_lo > 1, na.rm = TRUE), n_eligible_main = sum(eligible_main, na.rm = TRUE)), by = .(cohort, layer)])
log("saved")
