# lib_step2.R — Step 2 起共用的世代定義與指標函式（自 02_step2_performance.R 逐字抽出，2026-09-29）
# 02_step2_performance.R 本身未改（已正式跑完）；03 之後的腳本 source 本檔。
# 03_random_null.R 會以本檔重算 signature 的 Uno C 並與 step2_performance 比對，確保兩者一致。
suppressPackageStartupMessages({ library(survival) })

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

get_cohort <- function(cn, co) {
  def <- cohort_def[[cn]]; cl <- co[[def$src]]$clin; ex <- co[[def$src]]$expr
  if (!is.null(def$subset)) { keep <- def$subset(cl); cl <- cl[keep, ]; ex <- ex[, cl$sample] }
  t <- cl[[def$ep[2]]]; e <- cl[[def$ep[1]]]; ok <- !is.na(t) & t > 0 & !is.na(e)
  list(def = def, cl = cl[ok, ], ex = ex[, cl$sample[ok]], t = t[ok], e = e[ok])
}
