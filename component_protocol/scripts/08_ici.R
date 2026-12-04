# 路線 F Step F6：ICI 世代描述（F-H4；凍結計畫 v4 1.3 F-H4、4.7、6.19；附錄 B 08）—— 膀胱版
# 用法：Rscript --encoding=UTF-8 scripts/08_ici.R bladder <out_date> [score_date=20261103] [step4_date=20261104]
# 純描述、不設判定、不做 BH、不比參考分布（1.3 F-H4）。對全部可套用 signature（凍結合格世代表的 28 個；對立者標示，主判定為 0）做：
#   IMvigor210（OS；strata = platinum 前治療有無，同 08a；主模型無校正變項，另報 ECOG >= 1 校正版）、GSE176307（OS；單一 stratum；主模型無校正；另報 ECOG 校正版）：
#   M0（S）、M1（每成分單獨）、M2（全部成分）的每標準差 HR 與 95% 區間、LRT、共線、4.3 第 1／3／4 項（只作描述性的「對立成分對」標示）。
#   IMvigor210 反應（CR/PR 對 SD/PD，n = 298）：Firth logistic（logistf）、每標準差 OR 與 profile 區間，platinum 前治療為共變項；同樣 M0／M1／M2。
#   名目區間不含 1 的個數並旁附虛無下的期望個數（0.05 × 檢定數）；6.19：另報排除原文用過該世代者（路線 C 旗標 validated／train）的子集。
#   3.5 的 EPV 規則（事件 ≥ 10 ×（K + 1））只作旗標，不排除（描述）。世代訊號：TMB 每標準差、ECOG >= 1 的 HR（4.8）。
# 輸出：results/step8_models_bladder_<date>.csv、step8_pairs_*、step8_summary_*、step8_response_*、step8_counts_*、step8_cohort_signal_*、step8_inputs_*
set.seed(2026)
suppressPackageStartupMessages(library(logistf))
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; odate <- args[2]; sdate <- if (length(args) >= 3) args[3] else "20261103"; d4 <- if (length(args) >= 4) args[4] else "20261104"
excl_file <- if (length(args) >= 5) args[5] else NA   # 可選：排除名單（D-2，data/reference/routeF_excluded_genepair_<tag>.csv）；未給則與 2026-11-08 第一版相同
if (cancer != "bladder") stop("本腳本只實作膀胱；腎（CM-025、JAVELIN，沿用companion project lib_step5）另寫")
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R")
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_models.R")
cfg <- rf_cfg(cancer)
elig_file <- file.path(RF, "results", sprintf("step1_eligible_cohorts_%s.csv", RF_FREEZE_DATE))
sc_file <- file.path(RF, "data/processed", sprintf("step2_component_scores_%s_%s.rds", cancer, sdate))
log_file <- file.path(RF, "results", sprintf("step2_scoring_log_%s_%s.csv", cancer, sdate))
s4_file <- file.path(RF, "results", sprintf("step4_summary_%s_%s.csv", cancer, d4))
flag_file <- file.path(RF_BASE, "路線C_benchmark_20260919/signatures/cohort_overlap_flags_20260929.csv")
rf_md5_check(c(cfg$cohorts, elig_file))
out <- function(stem) file.path(RF, "results", sprintf("%s_%s_%s.csv", stem, cancer, odate))
ins <- c(cfg$cohorts, elig_file, sc_file, log_file, s4_file, flag_file)
fwrite(data.table(file = ins, in_freeze_manifest = ins %in% c(cfg$cohorts, elig_file), md5 = unname(tools::md5sum(ins))), out("step8_inputs"))

## ICI 世代：只讀 OS、OS.time、platinum、ECOG、TMB、反應
co <- readRDS(cfg$cohorts)
mk_ici <- function(cn) {
  cl <- as.data.table(co[[cn]]$clin)
  if (cn == "IMvigor210") {
    data.table(sample = cl$sample, stratum = fifelse(cl$platinum == "Y", "platinum_pretreated", "platinum_naive"), t = as.numeric(cl$OS.time), e = as.numeric(cl$OS),
               ecog1 = as.numeric(as.integer(as.character(cl$ECOG)) >= 1), TMB = as.numeric(cl$TMB), responder = as.numeric(cl$responder))
  } else {
    data.table(sample = cl$sample, stratum = "GSE176307", t = as.numeric(cl$OS.time), e = as.numeric(cl$OS),
               ecog1 = suppressWarnings(as.numeric(as.integer(as.character(cl$ecog)) >= 1)), TMB = suppressWarnings(as.numeric(cl$tmb)), responder = as.numeric(cl$responder))
  }
}
ICI <- setNames(lapply(cfg$ici, mk_ici), cfg$ici); rm(co); invisible(gc())
for (cn in cfg$ici) { x <- ICI[[cn]]; x <- x[!is.na(t) & t > 0 & !is.na(e)]; ICI[[cn]] <- x
  rf_lg(cn, "| OS 可用", nrow(x), "| 事件", sum(x$e), "| strata", paste(names(table(x$stratum)), table(x$stratum), collapse = "; "), "| ECOG 非缺失", sum(!is.na(x$ecog1)), "| TMB 非缺失", sum(!is.na(x$TMB)), "| 反應非缺失", sum(!is.na(x$responder))) }

## 可套用 signature、分數、旗標
SC <- readRDS(sc_file); LOG <- fread(log_file); EL <- fread(elig_file)[cancer == cfg$cancer]
S4 <- fread(s4_file, na.strings = c("", "NA")); FL <- fread(flag_file)
if (!is.na(excl_file)) { EXC <- fread(excl_file)[cancer == cfg$cancer, signature_id]; EL <- EL[!signature_id %in% EXC]; rf_lg("依排除名單移除", length(EXC), "個基因對型 signature：", paste(EXC, collapse = ", ")) }
EL <- merge(EL, S4[, .(signature_id, main_estimable = estimable, main_opposing = opposing)], by = "signature_id", all.x = TRUE)
used <- function(sid, cn) { r <- FL[signature_id == sid & cohort == cn]; if (!nrow(r)) return(FALSE); any(r$independence %in% c("validated", "train")) }
rf_lg("可套用 signature", nrow(EL), "| 主判定可估計", sum(EL$main_estimable, na.rm = TRUE), "| 主判定對立", sum(EL$main_opposing, na.rm = TRUE))

## 一個 signature × 一個世代 × 一組共變項：三模型與判定
fit_block <- function(sid, cn, variant, covs) {
  B <- SC[[sid]]; comps <- B$comps; K <- length(comps)
  d <- merge(B$df[cohort == cn], ICI[[cn]], by = "sample"); d[, cohort := factor(stratum)]
  d <- d[complete.cases(d[, c("t", "e", "S", comps, covs), with = FALSE])]
  if (nrow(d) < 20 || sum(d$e) < 10) return(NULL)
  R <- rf_models(d, comps, covs); J <- rf_judge(R, comps)
  mt <- rbind(cbind(model = "M0", R$M0$tab), cbind(model = "M1", R$M1), cbind(model = "M2", R$M2$tab))
  models <- data.table(signature_id = sid, cohort = cn, variant = variant, layer = EL[signature_id == sid, layer], K = K, mt, n = R$n, events = R$events)
  pairs <- if (!is.null(J$pairs)) data.table(signature_id = sid, cohort = cn, variant = variant, K = K, J$pairs, lrt_p = R$lrt_p) else NULL
  t2 <- R$M2$tab
  summ <- data.table(signature_id = sid, cohort = cn, variant = variant, layer = EL[signature_id == sid, layer], K = K, comps = paste(comps, collapse = ";"),
                     n = R$n, events = R$events, epv_required = 10 * (K + 1), epv_ok = R$events >= 10 * (K + 1), m0_ok = R$M0$ok, m2_ok = R$M2$ok,
                     m0_hr_sd = R$M0$tab$hr_sd, m0_hr_lo = R$M0$tab$hr_lo, m0_hr_hi = R$M0$tab$hr_hi, m0_p = R$M0$tab$p, lrt_p = R$lrt_p,
                     n_m2_nominal = sum(t2$hr_lo > 1 | t2$hr_hi < 1, na.rm = TRUE), n_m1_nominal = sum(R$M1$hr_lo > 1 | R$M1$hr_hi < 1, na.rm = TRUE),
                     n_pairs_item1 = J$n_item1, n_pairs_qualifying = J$n_qual, opposing_pair_desc = isTRUE(J$opposing), tracked_pair = J$tracked, subtype = J$subtype,
                     max_abs_r_within = if (K > 1) max(abs(R$r_within[upper.tri(R$r_within)])) else NA_real_, max_vif = if (K > 1) max(R$vif) else NA_real_,
                     used_in_original = used(sid, cn), main_estimable = EL[signature_id == sid, main_estimable], main_opposing = EL[signature_id == sid, main_opposing])
  list(models = models, pairs = pairs, summ = summ)
}

res <- list()
for (sid in sort(EL$signature_id)) for (cn in cfg$ici) {
  if (LOG[signature_id == sid & cohort == cn, status] != "ok") { rf_lg(sprintf("%-28s %-10s 03 退出：%s", sid, cn, LOG[signature_id == sid & cohort == cn, status])); next }
  res[[paste(sid, cn, "main")]] <- fit_block(sid, cn, "main (no covariates; strata)", character(0))
  res[[paste(sid, cn, "ecog")]] <- fit_block(sid, cn, "ECOG-adjusted (ECOG >= 1)", "ecog1")
}
res <- res[!sapply(res, is.null)]
MODELS <- rbindlist(lapply(res, `[[`, "models"), fill = TRUE); PAIRS <- rbindlist(lapply(res, `[[`, "pairs"), fill = TRUE); SUMM <- rbindlist(lapply(res, `[[`, "summ"), fill = TRUE)
fwrite(MODELS, out("step8_models")); fwrite(PAIRS, out("step8_pairs")); fwrite(SUMM, out("step8_summary"))

## IMvigor210 反應：Firth logistic，每標準差 OR（預測變項在分析樣本內標準化），platinum 前治療為共變項
firth_block <- function(sid) {
  B <- SC[[sid]]; comps <- B$comps; K <- length(comps); cn <- "IMvigor210"
  if (LOG[signature_id == sid & cohort == cn, status] != "ok") return(NULL)
  d <- merge(B$df[cohort == cn], ICI[[cn]], by = "sample"); d <- d[!is.na(responder)]
  d[, plat := as.numeric(stratum == "platinum_pretreated")]
  for (v in c("S", comps)) d[[v]] <- (d[[v]] - mean(d[[v]])) / sd(d[[v]])
  one <- function(terms, model) {
    f <- as.formula(paste("responder ~", paste(c(terms, "plat"), collapse = " + ")))
    fit <- tryCatch(logistf(f, data = d, control = logistf.control(maxit = 200), plcontrol = logistpl.control(maxit = 200)), error = function(err) NULL)
    if (is.null(fit)) return(data.table(model = model, term = terms, or_sd = NA_real_, or_lo = NA_real_, or_hi = NA_real_, p = NA_real_, converged = FALSE))
    i <- match(terms, names(coef(fit)))
    data.table(model = model, term = terms, or_sd = exp(coef(fit)[i]), or_lo = exp(fit$ci.lower[i]), or_hi = exp(fit$ci.upper[i]), p = fit$prob[i], converged = TRUE)
  }
  tb <- rbind(one("S", "M0"), rbindlist(lapply(comps, function(k) one(k, "M1"))), one(comps, "M2"))
  data.table(signature_id = sid, cohort = cn, layer = EL[signature_id == sid, layer], K = K, n = nrow(d), responders = sum(d$responder), tb, used_in_original = used(sid, cn))
}
RESP <- rbindlist(lapply(sort(EL$signature_id), firth_block), fill = TRUE)
RESP[, nominal := or_lo > 1 | or_hi < 1]
fwrite(RESP, out("step8_response"))

## 名目計數與期望（0.05 × 檢定數）：OS（主模型）M0／M1／M2、反應 M0／M1／M2；全部與 6.19 子集
cnt <- function(tab, cn, model_lab, subset_lab, keep) {
  x <- tab[keep]; n_tests <- nrow(x); n_nom <- sum(x$nominal, na.rm = TRUE)
  data.table(cohort = cn, endpoint = tab$endpoint[1], model = model_lab, subset = subset_lab, n_signatures = uniqueN(x$signature_id), n_tests = n_tests, n_nominal = n_nom,
             expected_null = 0.05 * n_tests, n_nominal_hr_gt1 = sum(x$nominal & x$effect > 1, na.rm = TRUE), n_nominal_hr_lt1 = sum(x$nominal & x$effect < 1, na.rm = TRUE))
}
OSM <- MODELS[variant == "main (no covariates; strata)"]; OSM[, `:=`(nominal = hr_lo > 1 | hr_hi < 1, effect = hr_sd, endpoint = "OS")]
OSM <- merge(OSM, unique(SUMM[, .(signature_id, cohort, used_in_original)]), by = c("signature_id", "cohort"))
RESP[, `:=`(effect = or_sd, endpoint = "response (CR/PR)")]
CNT <- list()
for (cn in cfg$ici) for (m in c("M0", "M1", "M2")) {
  CNT[[length(CNT) + 1]] <- cnt(OSM[cohort == cn & model == m], cn, m, "all applicable", rep(TRUE, nrow(OSM[cohort == cn & model == m])))
  CNT[[length(CNT) + 1]] <- cnt(OSM[cohort == cn & model == m], cn, m, "6.19 excluding signatures whose paper used this cohort", OSM[cohort == cn & model == m, !used_in_original])
}
for (m in c("M0", "M1", "M2")) {
  CNT[[length(CNT) + 1]] <- cnt(RESP[model == m], "IMvigor210", m, "all applicable", rep(TRUE, nrow(RESP[model == m])))
  CNT[[length(CNT) + 1]] <- cnt(RESP[model == m], "IMvigor210", m, "6.19 excluding signatures whose paper used this cohort", RESP[model == m, !used_in_original])
}
CNT <- rbindlist(CNT); fwrite(CNT, out("step8_counts"))

## 世代訊號（4.8）：TMB 每標準差、ECOG >= 1
sig_row <- function(cn, term) {
  dd <- ICI[[cn]][complete.cases(ICI[[cn]][, c("t", "e", term), with = FALSE])]; dd[, cohort := factor(stratum)]
  tb <- rf_fit(dd, term, character(0))$tab
  data.table(cohort = cn, signal = term, n = nrow(dd), events = sum(dd$e), hr_sd = tb$hr_sd, hr_lo = tb$hr_lo, hr_hi = tb$hr_hi, p = tb$p, hr_per_unit = exp(tb$beta))
}
CS <- rbindlist(lapply(cfg$ici, function(cn) rbind(sig_row(cn, "TMB"), sig_row(cn, "ecog1"))))
fwrite(CS, out("step8_cohort_signal"))

options(width = 230)
cat("\n=== 世代訊號 ===\n"); print(CS[, .(cohort, signal, n, events, hr_sd = round(hr_sd, 3), hr_lo = round(hr_lo, 3), hr_hi = round(hr_hi, 3), p = signif(p, 3), hr_per_unit = round(hr_per_unit, 3))])
cat("\n=== 每世代可套用與可配適 ===\n"); print(SUMM[variant == "main (no covariates; strata)", .(n_signatures = .N, epv_ok = sum(epv_ok), m0_ok = sum(m0_ok), m2_ok = sum(m2_ok), used_in_original = sum(used_in_original), m0_nominal = sum(m0_hr_lo > 1 | m0_hr_hi < 1), m0_hr_gt1_nominal = sum(m0_hr_lo > 1), lrt_lt05 = sum(lrt_p < 0.05, na.rm = TRUE), item1_pairs = sum(n_pairs_item1, na.rm = TRUE), opposing_pair_desc = sum(opposing_pair_desc)), by = cohort])
cat("\n=== 名目計數對期望 ===\n"); print(CNT)
cat("\n=== 描述性對立成分對（第 1、3、4 項皆成立者；主模型）===\n"); print(SUMM[variant == "main (no covariates; strata)" & opposing_pair_desc == TRUE, .(signature_id, cohort, layer, K, n, events, tracked_pair, subtype, m0_hr_sd = round(m0_hr_sd, 3), lrt_p = signif(lrt_p, 3), used_in_original, main_opposing)])
cat("\n=== 第 1 項成立的成分對（任一世代、主模型）===\n"); print(PAIRS[variant == "main (no covariates; strata)" & item1 == TRUE, .(signature_id, cohort, comp_i, comp_j, hr_i = round(hr_i, 3), hr_j = round(hr_j, 3), item3, item4, qualifies, lrt_p = signif(lrt_p, 3))])
cat("\n=== 反應（IMvigor210）：M0 名目者 ===\n"); print(RESP[model == "M0" & nominal == TRUE, .(signature_id, layer, K, n, responders, or_sd = round(or_sd, 3), or_lo = round(or_lo, 3), or_hi = round(or_hi, 3), p = signif(p, 3), used_in_original)])
cat("\n=== ECOG 校正版對主模型：M0 名目數 ===\n"); print(SUMM[, .(m0_nominal = sum(m0_hr_lo > 1 | m0_hr_hi < 1), lrt_lt05 = sum(lrt_p < 0.05, na.rm = TRUE), opposing_pair_desc = sum(opposing_pair_desc)), by = .(cohort, variant)])
rf_lg("08 done:", cancer)
