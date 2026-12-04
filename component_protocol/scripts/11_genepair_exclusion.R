# 路線 F 修正 D-2：依凍結計畫 v4 §2.4 第 146 行「基因對型或非線性計分的 signature 不進成分分析」排除基因對型 signature，重算 04、05、09 的下游結果。
# 背景：§2.4 的規則凍結時未實作；02b 讀基因檔只取 gene_symbol 欄並帶入該對係數（忽略 gene_symbol_2），基因對型 signature 的整體分數不等於原文計分；
#       §2.4 自己寫的分母（膀胱 27、腎 35）也是含這些 signature 算出來的（計畫內部不一致）。非線性計分（score_type other／NR）者本來就不在名單內。
# 做法：隨機組是逐 signature 獨立產生、面板計數是逐 signature 加總，所以排除 signature 後從已存的逐組長表精確重算，不重新配適；判定程式碼與 05、09 相同。
# 用法：Rscript --encoding=UTF-8 scripts/11_genepair_exclusion.R <cancer: bladder|kidney> <out_tag> [s4date=20261104] [s3date=20261106] [s9date=20261107]
# 輸出（out_tag 建議 20261108b，與 06／07／08 的第一版 20261108 區分）：
#   data/reference/routeF_excluded_genepair_<out_tag>.csv（兩癌別，8 列；每次呼叫重寫，內容相同）
#   results/step4_summary_<cancer>_<out_tag>.csv、step4_models_<cancer>_<out_tag>.csv（04 子集）
#   results/step3_null_sets_<cancer>_<out_tag>.csv（不進 git）、step3_panels_*、step3_judgement_*、step3_per_signature_*、step3_n4_validity_sets_*、step3_n4_validity_*、step3_inputs_*
#   results/step9_summary_<cancer>_<out_tag>.csv、step9_judgement_*、step9_panels_*、step9_versions_*、step9_robust_*、step9_harrell_*（只在該癌別有 09 輸出時）
#   results/step11_genepair_compare_<cancer>_<out_tag>.csv（排除前後對照：05 判定與 09 各版本）
set.seed(2026)
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; otag <- args[2]
s4d <- if (length(args) >= 3) args[3] else "20261104"; s3d <- if (length(args) >= 4) args[4] else "20261106"; s9d <- if (length(args) >= 5) args[5] else "20261107"
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R")
cfg <- rf_cfg(cancer); t_start <- Sys.time()
out <- function(stem, ext = "csv") file.path(RF, "results", sprintf("%s_%s_%s.%s", stem, cancer, otag, ext))
lst_file <- file.path(RF, "data/reference", sprintf("signature_list_F_%s.csv", RF_FREEZE_DATE))
elig_file <- file.path(RF, "results", sprintf("step1_eligible_cohorts_%s.csv", RF_FREEZE_DATE))
val_file <- file.path(RF, "results", sprintf("step1_component_validity_summary_%s_%s.csv", cancer, RF_FREEZE_DATE))
rf_md5_check(c(lst_file, elig_file, val_file))
idx_files <- c(bladder = file.path(RF_BASE, "路線C_benchmark_20260919/signatures/signature_index.csv"), kidney = file.path(RF_BASE, "companion_project/signatures/signature_index.csv"))

## ---- A. 排除名單（兩癌別一起，依 score_type == gene_pair ∩ 路線 F 名單）----
LST <- fread(lst_file); EL_ALL <- fread(elig_file)
EXC <- rbindlist(lapply(names(idx_files), function(cz) {
  ix <- fread(idx_files[[cz]], encoding = "UTF-8")[, .(signature_id, score_type, risk_score_formula)]
  x <- merge(LST[cancer == cz, .(cancer, signature_id)], ix, by = "signature_id")
  nonlin <- x[!score_type %in% c("weighted_linear", "gene_set", "equal_weight")]
  if (any(!nonlin$score_type %in% "gene_pair")) stop("名單內出現非 gene_pair 的非線性計分型，請人工檢查：", paste(nonlin[score_type != "gene_pair", signature_id], collapse = ", "))
  s4 <- fread(file.path(RF, "results", sprintf("step4_summary_%s_%s.csv", cz, s4d)), na.strings = c("", "NA"))
  el <- EL_ALL[cancer == cz]
  nonlin <- merge(nonlin, el[, .(signature_id, layer, K_components, pooled_m2_estimable)], by = "signature_id", all.x = TRUE)
  nonlin <- merge(nonlin, s4[, .(signature_id, in_denominator_04 = estimable, opposing_04 = opposing, partial_opposing_04 = partial_opposing)], by = "signature_id", all.x = TRUE)
  nonlin[is.na(in_denominator_04), in_denominator_04 := FALSE]
  nonlin[, in_ici_applicable_08 := !is.na(layer) & layer %in% c("A", "B")]
  nonlin[, reason := "plan v4 section 2.4 line 146: gene-pair or non-linear scoring signatures are excluded from the component analysis (decomposition does not hold); rule not implemented before 2026-11-08 (deviation D-2)"]
  nonlin[, how_scored_before := "02b read gene_symbol only (first gene of each pair) with the pair coefficient; gene_symbol_2 ignored"]
  setcolorder(nonlin, c("cancer", "signature_id", "score_type", "layer", "K_components", "pooled_m2_estimable", "in_denominator_04", "opposing_04", "partial_opposing_04", "in_ici_applicable_08", "reason", "how_scored_before", "risk_score_formula"))
  nonlin[order(signature_id)] }))
exc_file <- file.path(RF, "data/reference", sprintf("routeF_excluded_genepair_%s.csv", otag))
fwrite(EXC, exc_file)
rf_lg("排除名單：", nrow(EXC), "個 gene_pair（膀胱", sum(EXC$cancer == "bladder"), "、腎", sum(EXC$cancer == "kidney"), "）；在 04 分母內：", paste(EXC[in_denominator_04 == TRUE, signature_id], collapse = ", "))
excl <- EXC[cancer == cfg$cancer, signature_id]

## ---- B. 04 子集 ----
s4_file <- file.path(RF, "results", sprintf("step4_summary_%s_%s.csv", cancer, s4d)); m4_file <- file.path(RF, "results", sprintf("step4_models_%s_%s.csv", cancer, s4d))
S4 <- fread(s4_file, na.strings = c("", "NA")); M4 <- fread(m4_file, na.strings = c("", "NA"))
S4n <- S4[!signature_id %in% excl]; M4n <- M4[!signature_id %in% excl]
fwrite(S4n, out("step4_summary")); fwrite(M4n, out("step4_models"))
rf_lg("04：分母", sum(S4$estimable), "→", sum(S4n$estimable), "| 層 A", sum(S4$estimable & S4$layer == "A"), "→", sum(S4n$estimable & S4n$layer == "A"), "| 對立", sum(S4n$opposing), "| 部分對立", sum(S4$partial_opposing), "→", sum(S4n$partial_opposing))

## ---- C. 05 重算（程式碼同 05 的面板、判定、逐 signature、N4 效度段）----
ns3_file <- file.path(RF, "results", sprintf("step3_null_sets_%s_%s.csv", cancer, s3d)); vs_file <- file.path(RF, "results", sprintf("step3_n4_validity_sets_%s_%s.csv", cancer, s3d))
NS0 <- fread(ns3_file, na.strings = c("", "NA")); NS <- NS0[!signature_id %in% excl]
E <- S4n[estimable == TRUE]
ST <- unique(NS[, .(signature_id, layer_ns = layer, stratum_A, stratum_B, stratum_V)])
if (!all(E$signature_id %in% ST$signature_id) || nrow(ST) != nrow(E)) stop("05 逐組表與 04 子集的 signature 集合不一致")
E <- merge(E, ST[, .(signature_id, stratum_A, stratum_B, stratum_V)], by = "signature_id")
fwrite(NS, out("step3_null_sets"))
STRATA <- c(all = "all", A = "stratum_A", B = "stratum_B", validA = "stratum_V")
NS[, all := TRUE]
count_stat <- function(x, s) x[get(s) == TRUE, .(opposing = sum(opposing), a_summation = sum(opposing & subtype == "a_summation", na.rm = TRUE), b_masking = sum(opposing & subtype == "b_masking", na.rm = TRUE),
                                               partial_opposing = sum(partial_opposing), opposing_nocollin = sum(opposing_nocollin), inestimable = sum(!estimable), n_signatures = .N), by = .(null, set)]
PAN <- rbindlist(lapply(names(STRATA), function(s) { x <- count_stat(NS, STRATA[[s]]); x[, stratum := s]; x }))
setcolorder(PAN, c("null", "stratum", "set")); fwrite(PAN, out("step3_panels"))
obs_stat <- function(s) { x <- E[get(if (s == "all") "estimable" else STRATA[[s]]) == TRUE]
  data.table(stratum = s, statistic = c("opposing", "a_summation", "b_masking", "partial_opposing", "opposing_nocollin"), n_signatures = nrow(x),
             observed = c(sum(x$opposing), sum(x$opposing & x$subtype == "a_summation", na.rm = TRUE), sum(x$opposing & x$subtype == "b_masking", na.rm = TRUE), sum(x$partial_opposing), sum(x$opposing_nocollin))) }
OBS <- rbindlist(lapply(names(STRATA), obs_stat))
PANL <- melt(PAN, id.vars = c("null", "stratum", "set", "n_signatures"), measure.vars = c("opposing", "a_summation", "b_masking", "partial_opposing", "opposing_nocollin"), variable.name = "statistic", value.name = "count")
JUD <- merge(PANL[, .(n_panels = .N, mean = mean(count), sd = sd(count), p5 = quantile(count, .05), p50 = quantile(count, .5), p95 = quantile(count, .95), p95_type1 = quantile(count, .95, type = 1),
                      p975 = quantile(count, .975), max = max(count), P_ge1 = mean(count >= 1), P_ge2 = mean(count >= 2), P_ge3 = mean(count >= 3)), by = .(null, stratum, statistic)],
             OBS, by = c("stratum", "statistic"))
PO <- merge(PANL, OBS[, .(stratum, statistic, observed)], by = c("stratum", "statistic"))
JUD <- merge(JUD, PO[, .(P_ge_obs = mean(count >= observed)), by = .(null, stratum, statistic)], by = c("null", "stratum", "statistic"))
JUD[, supported_p95 := observed > p95]; JUD[, supported_p975 := observed > p975]
JUD[, hypothesis := fifelse(stratum == "all" & null == "N5", "F-H1a", fifelse(stratum == "all" & null == "N4", "F-H1b", fifelse(stratum == "A" & null == "N5", "layer A on N5 (1.4 third dimension row 2)", fifelse(stratum == "validA" & null == "N4", "layer A valid subset on N4 (1.4 third dimension row 1; descriptive)", "stratified panel (descriptive)"))))]
JUD[, cancer := cancer]; setcolorder(JUD, c("cancer", "hypothesis", "null", "stratum", "statistic", "n_signatures", "observed", "n_panels", "mean", "sd", "p5", "p50", "p95", "p95_type1", "p975", "max", "P_ge_obs", "P_ge1", "P_ge2", "P_ge3", "supported_p95", "supported_p975"))
fwrite(JUD, out("step3_judgement"))
PS <- NS[, .(layer = layer[1], valid_subset = stratum_V[1], real_opposing = real_opposing[1], real_partial = real_partial[1], n_sets = .N, prop_estimable = mean(estimable), prop_opposing = mean(opposing),
             prop_a_summation = mean(opposing & subtype == "a_summation", na.rm = TRUE), prop_partial = mean(partial_opposing), prop_nocollin = mean(opposing_nocollin), prop_lrt_lt05 = mean(lrt_p < 0.05, na.rm = TRUE),
             prop_m0_lo_gt1 = mean(m0_hr_lo > 1, na.rm = TRUE), median_max_abs_r = median(max_abs_r_within, na.rm = TRUE)), by = .(signature_id, null)]
PS <- dcast(PS, signature_id + layer + valid_subset + real_opposing + real_partial ~ null, value.var = setdiff(names(PS), c("signature_id", "null", "layer", "valid_subset", "real_opposing", "real_partial")))
fwrite(PS, out("step3_per_signature"))
## N4 成分效度（3.2；同 05）
VS <- fread(vs_file)[!signature_id %in% excl]; fwrite(VS, out("step3_n4_validity_sets"))
REAL <- fread(val_file); ref_cls <- unique(VS$component); REAL <- REAL[signature_id %in% E$signature_id & component %in% ref_cls]
CMP <- merge(REAL[, .(n_real = .N, prop_valid_real = mean(valid_v3), median_abs_r_real = median(median_abs_r_signed)), by = component],
             VS[, .(n_N4 = .N, prop_valid_N4 = mean(valid_v3), median_abs_r_N4 = median(median_abs_r_signed)), by = component], by = "component", all = TRUE)
CMP[, diff_pp := 100 * (prop_valid_real - prop_valid_N4)]; CMP[, diff_abs_r := median_abs_r_real - median_abs_r_N4]
CMP[, flag_pp := diff_pp >= 15]; CMP[, flag_r := diff_abs_r >= 0.10]; CMP[, tracks_tighter := (flag_pp | flag_r) & n_real >= 2]
ALL <- data.table(component = "all_ref_classes", n_real = nrow(REAL), prop_valid_real = mean(REAL$valid_v3), median_abs_r_real = median(REAL$median_abs_r_signed), n_N4 = nrow(VS), prop_valid_N4 = mean(VS$valid_v3), median_abs_r_N4 = median(VS$median_abs_r_signed))
ALL[, diff_pp := 100 * (prop_valid_real - prop_valid_N4)]; ALL[, diff_abs_r := median_abs_r_real - median_abs_r_N4]; ALL[, flag_pp := diff_pp >= 15]; ALL[, flag_r := diff_abs_r >= 0.10]; ALL[, tracks_tighter := flag_pp | flag_r]
CMP <- rbind(CMP, ALL, fill = TRUE); CMP[, cancer := cancer]; CMP[, overall_tracks_tighter := any(CMP[component != "all_ref_classes", tracks_tighter], na.rm = TRUE)]
fwrite(CMP, out("step3_n4_validity"))
options(width = 220)
cat("\n=== 05 重算：判定（觀察數 > 面板第 95 百分位）===\n")
print(JUD[statistic == "opposing", .(hypothesis, null, stratum, n_signatures, observed, p50, p95, p975, max, mean = round(mean, 3), P_ge_obs, supported_p95)][order(null, stratum)])
cat("\n=== 05 重算：部分對立、不排共線 ===\n")
print(JUD[statistic %in% c("partial_opposing", "opposing_nocollin") & stratum == "all", .(null, statistic, observed, mean = round(mean, 3), p50, p95, max, P_ge_obs)][order(null, statistic)])
cat("\n=== N4 成分效度（真實 vs N4）===\n"); print(CMP[, .(component, n_real, prop_valid_real = round(prop_valid_real, 3), prop_valid_N4 = round(prop_valid_N4, 3), diff_pp = round(diff_pp, 1), diff_abs_r = round(diff_abs_r, 3), tracks_tighter)])
cat("「真實成分追蹤較緊」：", CMP$overall_tracks_tighter[1], "\n")
J_old <- fread(file.path(RF, "results", sprintf("step3_judgement_%s_%s.csv", cancer, s3d)))
CMPJ <- merge(J_old[statistic %in% c("opposing", "partial_opposing"), .(null, stratum, statistic, n_old = n_signatures, obs_old = observed, p50_old = p50, p95_old = p95, max_old = max, sup_old = supported_p95)],
              JUD[statistic %in% c("opposing", "partial_opposing"), .(null, stratum, statistic, n_new = n_signatures, obs_new = observed, p50_new = p50, p95_new = p95, max_new = max, sup_new = supported_p95)], by = c("null", "stratum", "statistic"))
CMPJ[, version := "main(05)"]
cat("\n=== 排除前後對照（05）===\n"); print(CMPJ[stratum == "all"])

## ---- D. 09 重算（只在有 09 輸出時；判定程式碼同 09 的 judge_version）----
vt_file <- file.path(RF, "results", sprintf("step9_versions_%s_%s.csv", cancer, s9d)); CMP9 <- NULL
if (file.exists(vt_file)) {
  VT0 <- fread(vt_file, na.strings = c("", "NA")); SUMM0 <- fread(file.path(RF, "results", sprintf("step9_summary_%s_%s.csv", cancer, s9d)), na.strings = c("", "NA"))
  SUMMA <- SUMM0[!signature_id %in% excl]
  STRATA9 <- c(all = "all", A = "stratum_A", B = "stratum_B", validA = "stratum_V", samesign = "stratum_S")
  STATS <- c("opposing", "a_summation", "b_masking", "partial_opposing", "opposing_nocollin")
  obs_stat9 <- function(E, s) { x <- E[get(s) == TRUE]
    data.table(stratum = s, statistic = STATS, n_signatures = nrow(x), observed = c(sum(x$opposing), sum(x$opposing & x$subtype == "a_summation", na.rm = TRUE), sum(x$opposing & x$subtype == "b_masking", na.rm = TRUE), sum(x$partial_opposing), sum(x$opposing_nocollin))) }
  judge_version <- function(NS, E, vid) {
    NS <- copy(NS); E <- copy(E); NS[, all := TRUE]; E[, all := TRUE]
    for (s in c("stratum_A", "stratum_B", "stratum_V", "stratum_S")) { if (!s %in% names(NS)) NS[, (s) := FALSE]; if (!s %in% names(E)) E[, (s) := FALSE] }
    PAN <- rbindlist(lapply(names(STRATA9), function(s) { x <- count_stat(NS, STRATA9[[s]]); if (!nrow(x)) return(NULL); x[, stratum := s]; x }))
    OBS <- rbindlist(lapply(names(STRATA9), function(s) { o <- obs_stat9(E, STRATA9[[s]]); o[, stratum := s]; o }))
    PANL <- melt(PAN, id.vars = c("null", "stratum", "set", "n_signatures"), measure.vars = STATS, variable.name = "statistic", value.name = "count")
    JUD <- merge(PANL[, .(n_panels = .N, mean = mean(count), sd = sd(count), p5 = quantile(count, .05), p50 = quantile(count, .5), p95 = quantile(count, .95), p975 = quantile(count, .975), max = max(count),
                          P_ge1 = mean(count >= 1), P_ge2 = mean(count >= 2)), by = .(null, stratum, statistic)], OBS[, .(stratum, statistic, n_signatures, observed)], by = c("stratum", "statistic"))
    PO <- merge(PANL, OBS[, .(stratum, statistic, observed)], by = c("stratum", "statistic"))
    JUD <- merge(JUD, PO[, .(P_ge_obs = mean(count >= observed)), by = .(null, stratum, statistic)], by = c("null", "stratum", "statistic"))
    JUD[, supported_p95 := observed > p95]; JUD[, supported_p975 := observed > p975]
    JUD[, version := vid]; PAN[, version := vid]
    setcolorder(JUD, c("version", "null", "stratum", "statistic", "n_signatures", "observed")); setcolorder(PAN, c("version", "null", "stratum", "set"))
    list(JUD = JUD, PAN = PAN) }
  E_MAIN <- SUMMA[version == "main" & estimable == TRUE]
  NS_MAIN <- merge(NS0[!signature_id %in% excl, .(signature_id, null, set, estimable, opposing, subtype, partial_opposing, opposing_nocollin, lrt_p, status)], E_MAIN[, .(signature_id, layer, stratum_A, stratum_B, stratum_V, stratum_S)], by = "signature_id")
  JUD_ALL <- list(); PAN_ALL <- list(); VROWS <- list()
  for (vid in VT0$version) {
    v0 <- VT0[version == vid]
    E <- SUMMA[version == vid & estimable == TRUE]
    ## 09 的 step9_summary 只有主版本列帶分層旗標（run_version 的 SUMM 在 add_strata 之前寫出），其餘版本由 layer／samesign 補回（與 09 的 add_strata 定義相同）
    if ("stratum_A" %in% names(E)) { E[is.na(stratum_A), stratum_A := layer == "A"]; E[is.na(stratum_B), stratum_B := layer == "B"] } else { E[, stratum_A := layer == "A"]; E[, stratum_B := layer == "B"] }
    if ("samesign" %in% names(E)) E[is.na(stratum_S) & !is.na(samesign), stratum_S := samesign]
    nsf <- file.path(RF, "results", sprintf("step9_null_sets_%s_%s_%s.csv", cancer, vid, s9d))
    reuse <- !file.exists(nsf)
    if (reuse) { Ev <- copy(E_MAIN); NS <- copy(NS_MAIN); if (vid != "main" && !setequal(E$signature_id, Ev$signature_id)) stop("重用主隨機組的版本其分母與主版本不同：", vid) ; E <- Ev }
    else { NS <- fread(nsf, na.strings = c("", "NA"))[!signature_id %in% excl]; if (!setequal(unique(NS$signature_id), E$signature_id)) stop("版本 ", vid, " 的逐組表與真實 signature 集合不一致") }
    if (!reuse && "stratum_V" %in% names(NS)) { sv <- unique(NS[, .(signature_id, sv = stratum_V)]); E[is.na(stratum_V), stratum_V := sv$sv[match(signature_id, sv$signature_id)]] }
    if (!is.na(v0$subset) && v0$subset == "samesign") { E <- E[stratum_S == TRUE]; NS <- NS[stratum_S == TRUE] }
    JP <- judge_version(NS, E, vid); JUD_ALL[[vid]] <- JP$JUD; PAN_ALL[[vid]] <- JP$PAN; J <- JP$JUD
    Es <- if (v0$stratum == "all") E else E[get(STRATA9[[v0$stratum]]) == TRUE]
    vrow <- data.table(version = vid, label = v0$label, hypotheses = v0$hypotheses, in_robust_denominator = v0$in_robust_denominator, statistic = v0$statistic, percentile = v0$percentile, stratum = v0$stratum, subset = v0$subset,
                       n_applicable = if (is.na(v0$n_applicable)) NA_integer_ else sum(SUMMA[version == vid, layer != "none"]), n_denominator = nrow(Es), n_layer_A = sum(Es$stratum_A), n_layer_B = sum(Es$stratum_B),
                       observed = if (nrow(Es)) sum(Es[[v0$statistic]], na.rm = TRUE) else NA_integer_)
    for (nl in c("N5", "N4")) { j <- J[null == nl & stratum == v0$stratum & statistic == v0$statistic]
      if (!nrow(j)) { vrow[, paste0(nl, c("_p50", "_p95", "_p975", "_max", "_mean", "_P_ge_obs", "_supported")) := list(NA_real_, NA_real_, NA_real_, NA_integer_, NA_real_, NA_real_, NA)]; next }
      vrow[, paste0(nl, c("_p50", "_p95", "_p975", "_max", "_mean", "_P_ge_obs")) := list(j$p50, j$p95, j$p975, j$max, j$mean, j$P_ge_obs)]
      vrow[, paste0(nl, "_supported") := if (v0$percentile == 0.975) j$supported_p975 else j$supported_p95] }
    vrow[, `:=`(null_sets = nrow(NS), null_inestimable = sum(!NS$estimable), n_reused_sets = if (is.na(v0$n_reused_sets)) NA_integer_ else sum(SUMMA[version == vid, reused_sets], na.rm = TRUE))]
    VROWS[[vid]] <- vrow
  }
  JUDA <- rbindlist(JUD_ALL, fill = TRUE); PANA <- rbindlist(PAN_ALL, fill = TRUE); VT <- rbindlist(VROWS, fill = TRUE); VT[, cancer := cancer]; setcolorder(VT, "cancer")
  ms <- function(col) VT[version == "main"][[col]]
  main_sup <- list(`F-H1a` = ms("N5_supported"), `F-H1b` = ms("N4_supported"))
  VT[, same_as_main_F_H1a := N5_supported == main_sup[["F-H1a"]]]; VT[, same_as_main_F_H1b := N4_supported == main_sup[["F-H1b"]]]; VT[version == "6.17", same_as_main_F_H1a := NA]
  ROB0 <- fread(file.path(RF, "results", sprintf("step9_robust_%s_%s.csv", cancer, s9d)))
  ROB <- rbindlist(lapply(c("F-H1a", "F-H1b"), function(h) { ids <- strsplit(ROB0[hypothesis == h, versions_run], ";")[[1]]; col <- if (h == "F-H1a") "same_as_main_F_H1a" else "same_as_main_F_H1b"
    x <- VT[version %in% ids]; n_ran <- nrow(x); n_same <- sum(x[[col]], na.rm = TRUE); n_den <- ROB0[hypothesis == h, n_versions_denominator]
    data.table(cancer = cancer, hypothesis = h, main_supported = main_sup[[h]], n_versions_denominator = n_den, n_versions_run = n_ran, n_same_as_main = n_same, threshold = ceiling(0.8 * n_den),
               robust = if (n_ran == n_den) n_same >= ceiling(0.8 * n_den) else NA, versions_run = paste(x$version, collapse = ";"), versions_differing = paste(x[get(col) == FALSE, version], collapse = ";")) }))
  fwrite(SUMMA, out("step9_summary")); fwrite(JUDA, out("step9_judgement")); fwrite(PANA, out("step9_panels")); fwrite(VT, out("step9_versions")); fwrite(ROB, out("step9_robust"))
  hf <- file.path(RF, "results", sprintf("step9_harrell_%s_%s.csv", cancer, s9d)); if (file.exists(hf)) fwrite(fread(hf)[!signature_id %in% excl], out("step9_harrell"))
  cat("\n=== 09 重算：各版本 ===\n")
  print(VT[, .(version, statistic, pct = percentile, subset, stratum, n_denom = n_denominator, A = n_layer_A, B = n_layer_B, observed, N5_p50, N5_p95, N5_max, N5_sup = N5_supported, N4_p50, N4_p95, N4_max, N4_sup = N4_supported)])
  cat("\n=== 穩健判準 ===\n"); print(ROB)
  CMP9 <- merge(VT0[, .(version, n_old = n_denominator, obs_old = observed, N5_p95_old = N5_p95, N4_p95_old = N4_p95, N5_sup_old = N5_supported, N4_sup_old = N4_supported)],
                VT[, .(version, n_new = n_denominator, obs_new = observed, N5_p95_new = N5_p95, N4_p95_new = N4_p95, N5_sup_new = N5_supported, N4_sup_new = N4_supported)], by = "version")
  cat("\n=== 排除前後對照（09）===\n"); print(CMP9)
  if (nrow(SUMMA[estimable == TRUE & opposing == TRUE])) { cat("\n=== 被判對立者（任何版本，排除後）===\n"); print(SUMMA[estimable == TRUE & opposing == TRUE, .(version, signature_id, layer, tracked_pair, subtype)]) } else cat("\n排除後任何版本皆無被判對立者\n")
}
## ---- E. 對照表與輸入 md5 ----
CMPO <- rbind(CMPJ[, .(cancer = cancer, version, null, stratum, statistic, n_old, obs_old, p95_old, sup_old, n_new, obs_new, p95_new, sup_new)],
              if (!is.null(CMP9)) melt(CMP9, id.vars = c("version", "n_old", "obs_old", "n_new", "obs_new"), measure.vars = list(p95_old = c("N5_p95_old", "N4_p95_old"), p95_new = c("N5_p95_new", "N4_p95_new"), sup_old = c("N5_sup_old", "N4_sup_old"), sup_new = c("N5_sup_new", "N4_sup_new")))[, .(cancer = cancer, version, null = c("N5", "N4")[variable], stratum = "version", statistic = "version_statistic", n_old, obs_old, p95_old, sup_old, n_new, obs_new, p95_new, sup_new)], fill = TRUE)
fwrite(CMPO, out("step11_genepair_compare"))
ins <- c(lst_file, elig_file, val_file, idx_files[[cancer]], s4_file, m4_file, ns3_file, vs_file, if (file.exists(vt_file)) vt_file)
fwrite(data.table(file = ins, md5 = unname(tools::md5sum(ins))), out("step11_inputs"))
rf_lg("done:", cancer, "| 排除", length(excl), "個 | 耗時", round(as.numeric(difftime(Sys.time(), t_start, units = "mins")), 1), "分")
