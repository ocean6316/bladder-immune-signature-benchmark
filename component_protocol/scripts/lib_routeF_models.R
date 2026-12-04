# 路線 F 存活模型共用函式（04 以後共用；凍結計畫 v4 3.4、3.5、4.2、4.3）
# 內容：各世代終點與分期二元變項（沿用路線 C、D lib_step2 編碼）、pooled 資料組裝（世代特定分期係數）、
#       stratified Cox 三模型（M0／M1／M2、Efron tie）、每標準差 HR、概似比檢定、共線（|r|、VIF）、
#       對立判定（4.3 第 1、3、4 項）、被追蹤的對與次型 (a)／(b)、Uno C（τ = 世代內追蹤第 90 百分位、bootstrap 1000）與 logit 尺度合併（REML + HKSJ／FE／單世代）、Schoenfeld。
# 本檔不讀任何資料；由 04 以後的腳本 source（先 source lib_routeF.R）。
suppressPackageStartupMessages({ library(data.table); library(survival) })

## 終點與分期二元變項：膀胱沿用路線 C lib_step2（MIBC 世代 stage III/IV、混合世代 T2+；NA 的 stage 以 %in% 編為 0，Tstage NA 為 NA），腎沿用companion project lib_step2（stage III/IV，NA 保留為 NA）
rf_mk_T3 <- function(x) { x <- as.character(x); ifelse(grepl("^p?Ta", x), "Ta", ifelse(grepl("^p?T1", x), "T1", ifelse(grepl("^p?T[2-4]", x), "T2plus", NA))) }
rf_st34_C <- function(cl) as.numeric(cl$stage %in% c("III", "IV"))
rf_t2plus_C <- function(cl) as.numeric(rf_mk_T3(cl$Tstage) == "T2plus")
rf_st34_D <- function(cl) as.numeric(cl$stage %in% c("III", "IV")) * ifelse(is.na(cl$stage), NA, 1)
RF_SURV_DEF <- list(
  bladder = list(
    TCGA     = list(ep = c("OS", "OS.time"),   stage = rf_st34_C,   stage_name = "stage34", role = "train"),
    GSE31684 = list(ep = c("OS", "OS.time"),   stage = rf_st34_C,   stage_name = "stage34", role = "holdout"),
    GSE48075 = list(ep = c("OS", "OS.time"),   stage = rf_st34_C,   stage_name = "stage34", role = "holdout"),
    GSE32894 = list(ep = c("DSS", "DSS.time"), stage = rf_t2plus_C, stage_name = "T2plus",  role = "holdout"),
    GSE13507 = list(ep = c("CSS", "CSS.time"), stage = rf_t2plus_C, stage_name = "T2plus",  role = "holdout")),
  kidney = list(
    TCGA      = list(ep = c("OS", "OS.time"), stage = rf_st34_D, stage_name = "stage34", role = "train"),
    RECA      = list(ep = c("OS", "OS.time"), stage = rf_st34_D, stage_name = "stage34", role = "holdout"),
    EMTAB1980 = list(ep = c("OS", "OS.time"), stage = rf_st34_D, stage_name = "stage34", role = "holdout"),
    CPTAC     = list(ep = c("OS", "OS.time"), stage = rf_st34_D, stage_name = "stage34", role = "holdout"),
    GSE29609  = list(ep = c("OS", "OS.time"), stage = rf_st34_D, stage_name = "stage34", role = "supp")))

## 讀一個世代的存活與分期（只取指定終點；t > 0 且 t、e 非缺失）
rf_surv_cohort <- function(cancer, cn, co) {
  def <- RF_SURV_DEF[[cancer]][[cn]]; if (is.null(def)) stop("no survival definition for ", cancer, " ", cn)
  cl <- co[[cn]]$clin; t <- cl[[def$ep[2]]]; e <- cl[[def$ep[1]]]
  ok <- !is.na(t) & t > 0 & !is.na(e)
  data.table(sample = cl$sample, t = as.numeric(t), e = as.numeric(e), stage = def$stage(cl))[ok]
}

## pooled 資料：分數 df（sample、cohort、S、成分）接存活；分期世代特定係數（stage_<cohort>，其他世代為 0）；完整個案
rf_pool_data <- function(df, surv, cohorts, comps) {
  d <- rbindlist(lapply(cohorts, function(cn) {
    x <- df[cohort == cn]; s <- surv[[cn]]; m <- merge(x, s, by = "sample")
    m[, cohort := cn]; m }), fill = TRUE)
  if (!nrow(d)) return(NULL)
  covs <- c()
  for (cn in cohorts) { vv <- d[cohort == cn, stage]; if (all(is.na(vv)) || length(unique(na.omit(vv))) < 2) next
    nm <- paste0("stage_", cn); d[, (nm) := fifelse(cohort == cn, stage, 0)]; covs <- c(covs, nm) }
  d <- d[complete.cases(d[, c("t", "e", "S", comps, covs), with = FALSE])]
  d[, cohort := factor(cohort, levels = cohorts)]
  list(d = d, covs = covs)
}

## stratified Cox（Efron tie；世代為 strata）；回傳每項係數與每標準差 HR（sd 以 pooled 樣本計）；不收斂規則：|log HR per SD| ≥ 5 或 SE per SD ≥ 5
rf_fit <- function(d, terms, covs) {
  f <- as.formula(paste("Surv(t, e) ~", paste(c(terms, covs, "strata(cohort)"), collapse = " + ")))
  warn <- character(0)
  fit <- tryCatch(withCallingHandlers(coxph(f, data = d, ties = "efron"), warning = function(w) { warn <<- c(warn, conditionMessage(w)); invokeRestart("muffleWarning") }), error = function(err) NULL)
  if (is.null(fit)) return(list(fit = NULL, ok = FALSE, warn = "error", loglik = NA_real_, tab = data.table(term = terms, beta = NA_real_, se = NA_real_, sd = NA_real_, loghr_sd = NA_real_, se_sd = NA_real_, hr_sd = NA_real_, hr_lo = NA_real_, hr_hi = NA_real_, p = NA_real_, estimable = FALSE)))
  cf <- coef(fit)[terms]; se <- sqrt(diag(vcov(fit)))[terms]; sdv <- sapply(terms, function(v) sd(d[[v]]))
  tab <- data.table(term = terms, beta = unname(cf), se = unname(se), sd = unname(sdv))
  tab[, `:=`(loghr_sd = beta * sd, se_sd = se * sd)]
  tab[, `:=`(hr_sd = exp(loghr_sd), hr_lo = exp(loghr_sd - 1.96 * se_sd), hr_hi = exp(loghr_sd + 1.96 * se_sd), p = 2 * pnorm(-abs(loghr_sd / se_sd)))]
  tab[, estimable := is.finite(loghr_sd) & is.finite(se_sd) & abs(loghr_sd) < 5 & se_sd < 5]
  list(fit = fit, ok = all(tab$estimable), warn = paste(unique(warn), collapse = " | "), loglik = fit$loglik[2], tab = tab)
}

## 三模型：M0（S）、M1（每個成分單獨）、M2（全部成分）；LRT M2 對 M0 自由度 K − 1；共線以世代內置中後的成分算 |r| 與 VIF（另報未置中 r）
## do_zph = FALSE 時不算 Schoenfeld（隨機組用，05）；其餘輸出不變
rf_models <- function(d, comps, covs, do_zph = TRUE) {
  K <- length(comps)
  M0 <- rf_fit(d, "S", covs); M2 <- rf_fit(d, comps, covs)
  M1 <- rbindlist(lapply(comps, function(k) rf_fit(d, k, covs)$tab))
  lrt <- if (is.finite(M0$loglik) && is.finite(M2$loglik)) 2 * (M2$loglik - M0$loglik) else NA_real_
  lrt_p <- if (is.finite(lrt) && K > 1) pchisq(max(lrt, 0), df = K - 1, lower.tail = FALSE) else NA_real_
  Cc <- d[, lapply(.SD, function(v) v - mean(v)), by = cohort, .SDcols = comps][, comps, with = FALSE]
  r_within <- suppressWarnings(cor(as.matrix(Cc))); r_raw <- suppressWarnings(cor(as.matrix(d[, comps, with = FALSE])))
  vif <- sapply(comps, function(k) { if (K < 2) return(NA_real_); others <- setdiff(comps, k)
    r2 <- summary(lm(as.formula(paste(k, "~", paste(others, collapse = "+"))), data = Cc))$r.squared; 1 / (1 - r2) })
  ## Schoenfeld（只報不處理）：全模型 GLOBAL p，與分數／成分項的 p（成分取最小值；分期世代特定項不計入）
  zph <- function(F, terms) { if (is.null(F$fit)) return(c(global = NA_real_, terms_min = NA_real_)); z <- tryCatch(cox.zph(F$fit), error = function(err) NULL)
    if (is.null(z)) return(c(global = NA_real_, terms_min = NA_real_)); c(global = unname(z$table["GLOBAL", "p"]), terms_min = min(z$table[terms, "p"])) }
  if (do_zph) { z0 <- zph(M0, "S"); z2 <- zph(M2, comps) } else { z0 <- z2 <- c(global = NA_real_, terms_min = NA_real_) }   # 隨機組不算 Schoenfeld（05）
  list(M0 = M0, M1 = M1, M2 = M2, lrt = lrt, lrt_df = K - 1, lrt_p = lrt_p, r_within = r_within, r_raw = r_raw, vif = vif,
       zph_M0 = z0[["global"]], zph_M0_S = z0[["terms_min"]], zph_M2 = z2[["global"]], zph_M2_comp_min = z2[["terms_min"]], n = nrow(d), events = sum(d$e))
}

## 對立判定（4.3）：成分對表、第 1／3／4 項、被追蹤的對（|log HR| 乘積最大）、次型 (a) 加總抵銷／(b) 遮蔽
## 另附 6.13（只要求方向相反）與 6.14（不套用共線排除）所需欄位
rf_judge <- function(R, comps, r_thr = 0.7, vif_thr = 5) {
  K <- length(comps); t2 <- R$M2$tab; t1 <- R$M1
  if (K < 2) return(list(pairs = NULL, opposing = NA, n_item1 = NA_integer_, n_qual = NA_integer_, tracked = NA_character_, subtype = NA_character_, partial_opposing = NA, opposing_nocollin = NA))
  pr <- as.data.table(t(combn(comps, 2))); setnames(pr, c("comp_i", "comp_j"))
  g2 <- function(k, col) t2[term == k][[col]]; g1 <- function(k, col) t1[term == k][[col]]
  pr[, `:=`(hr_i = sapply(comp_i, g2, "hr_sd"), hr_j = sapply(comp_j, g2, "hr_sd"),
            sig_i = sapply(comp_i, function(k) g2(k, "hr_lo") > 1 | g2(k, "hr_hi") < 1), sig_j = sapply(comp_j, function(k) g2(k, "hr_lo") > 1 | g2(k, "hr_hi") < 1),
            est_i = sapply(comp_i, g2, "estimable"), est_j = sapply(comp_j, g2, "estimable"))]
  pr[, opposite := sign(log(hr_i)) != sign(log(hr_j)) & log(hr_i) != 0 & log(hr_j) != 0]
  pr[, item1 := opposite & sig_i & sig_j & est_i & est_j]
  pr[, item3 := is.finite(R$lrt_p) & R$lrt_p < 0.05]
  pr[, `:=`(r_within = mapply(function(a, b) R$r_within[a, b], comp_i, comp_j), r_raw = mapply(function(a, b) R$r_raw[a, b], comp_i, comp_j),
            vif_i = unname(R$vif[comp_i]), vif_j = unname(R$vif[comp_j]))]
  pr[, collinear := abs(r_within) > r_thr | vif_i > vif_thr | vif_j > vif_thr]
  pr[, item4 := !collinear]
  pr[, qualifies := item1 & item3 & item4]
  pr[, product := abs(log(hr_i) * log(hr_j))]
  pr[, tracked := FALSE]; tp <- NULL
  if (any(pr$qualifies)) { q <- pr[qualifies == TRUE]; tp <- q[which.max(q$product)]; pr[comp_i == tp$comp_i & comp_j == tp$comp_j, tracked := TRUE] }
  ## M1 欄位與次型
  pr[, `:=`(m1_hr_i = sapply(comp_i, g1, "hr_sd"), m1_hr_j = sapply(comp_j, g1, "hr_sd"),
            m1_sig_i = sapply(comp_i, function(k) g1(k, "hr_lo") > 1 | g1(k, "hr_hi") < 1), m1_sig_j = sapply(comp_j, function(k) g1(k, "hr_lo") > 1 | g1(k, "hr_hi") < 1))]
  pr[, subtype := fifelse(m1_sig_i & m1_sig_j & sign(log(m1_hr_i)) != sign(log(m1_hr_j)) & sign(log(m1_hr_i)) == sign(log(hr_i)) & sign(log(m1_hr_j)) == sign(log(hr_j)), "a_summation", "b_masking")]
  pr[item1 == FALSE, subtype := NA_character_]
  opp <- any(pr$qualifies)
  if (opp) tp <- pr[tracked == TRUE][1]   # 2026-11-06 修正：tp 原在 subtype 欄建立前取出，tp$subtype 為 NULL（04 的真實 signature 無對立者，輸出不受影響；05 隨機組會觸發）
  list(pairs = pr, opposing = opp, n_item1 = sum(pr$item1), n_qual = sum(pr$qualifies),
       tracked = if (opp) paste(tp$comp_i, tp$comp_j, sep = "|") else NA_character_, subtype = if (opp) tp$subtype else NA_character_,
       partial_opposing = any(pr$opposite & pr$est_i & pr$est_j & pr$item3 & pr$item4),
       opposing_nocollin = any(pr$item1 & pr$item3))
}

## Uno C：τ = 該世代追蹤時間第 90 百分位（原樣本決定、bootstrap 內固定）；bootstrap 1000 次百分位區間；Harrell C 另報（6.15）
rf_uno <- function(t, e, s, tau) concordance(Surv(t, e) ~ s, timewt = "n/G2", reverse = TRUE, ymax = tau)$concordance
rf_harrell <- function(t, e, s) concordance(Surv(t, e) ~ s, reverse = TRUE)$concordance
rf_uno_boot <- function(t, e, s, B = 1000, seed = 2026) {
  tau <- unname(quantile(t, 0.9)); C <- rf_uno(t, e, s, tau)
  set.seed(seed); v <- replicate(B, { i <- sample(length(t), replace = TRUE); tryCatch(rf_uno(t[i], e[i], s[i], tau), error = function(err) NA_real_) })
  q <- quantile(v, c(.025, .975), na.rm = TRUE)
  c(tau = tau, uno_c = C, uno_lo = unname(q[1]), uno_hi = unname(q[2]), harrell_c = rf_harrell(t, e, s), n_boot_ok = sum(is.finite(v)))
}
## 合併（沿用companion project Step 4b）：logit(C)，SE 由 bootstrap 區間反推；k ≥ 3 REML + HKSJ，k = 2 固定效應，k = 1 該世代
rf_lgt <- function(x) log(x / (1 - x)); rf_ilg <- function(x) 1 / (1 + exp(-x))
rf_pool_c <- function(C, lo, hi) {
  k <- length(C); yi <- rf_lgt(C); sei <- (rf_lgt(hi) - rf_lgt(lo)) / 3.92
  out <- function(C, lo, hi, tau2, I2, method) data.table(pooled_c = C, pooled_c_lo = lo, pooled_c_hi = hi, tau2 = tau2, I2 = I2, method_c = method)
  if (k == 1) return(out(C, lo, hi, NA_real_, NA_real_, "single cohort (k=1)"))
  if (k == 2) { f <- metafor::rma(yi, sei = sei, method = "FE"); return(out(rf_ilg(as.numeric(f$b[1])), rf_ilg(f$ci.lb), rf_ilg(f$ci.ub), NA_real_, NA_real_, "FE (k=2, tau2 not estimated)")) }
  f <- tryCatch(metafor::rma(yi, sei = sei, method = "REML", test = "knha"), error = function(err) NULL)
  if (is.null(f)) { f <- metafor::rma(yi, sei = sei, method = "FE"); return(out(rf_ilg(as.numeric(f$b[1])), rf_ilg(f$ci.lb), rf_ilg(f$ci.ub), NA_real_, NA_real_, "FE (REML failed)")) }
  out(rf_ilg(as.numeric(f$b[1])), rf_ilg(f$ci.lb), rf_ilg(f$ci.ub), f$tau2, f$I2, "REML+HKSJ")
}
