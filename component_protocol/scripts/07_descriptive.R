# 路線 F Step F5：F-H2 描述（凍結計畫 v4 1.3 F-H2、4.6；附錄 B 07）
# 用法：Rscript --encoding=UTF-8 scripts/07_descriptive.R <cancer: bladder|kidney> <out_date> [step4_date=20261104] [step3_date=20261106] [B=1000]
# 全部為描述，不設檢定、不設判定、不跨癌別互比重現率（4.6）。只讀 04 的 summary 與 models、05 的逐組長表、凍結的合格世代表（route_status）；不讀任何世代物件。
# 內容：
#   (1) 觀察對立數、N4 期望數（面板中位數）、超額量 = 觀察 − 期望，bootstrap 區間（重抽 signature、可估計集合固定、seed 2026、B 組）；N5 另報；層 A／層 B 分層另報。
#   (2) 「對立且整體無訊號」子集：只報觀察數與占對立者的比例（不報期望與超額）。
#   (3) 六類成分（含殘餘）在 pooled 的單變項（M1）HR 方向表：成分數、HR > 1 與 < 1 的個數、區間不含 1 的個數、HR 中位數。
#   (4) 重現分組（路線 C 逐世代／companion project pooled 的 route_status，凍結於合格世代表）：各組 n、對立數、比例、N4 期望、成分數 K 的分布；
#       腎另報對立對 pooled Uno C 的點雙列相關（bootstrap 區間）與 N4 面板上同一統計量的參考分布（每面板以該面板的隨機對立旗標對真實 pooled Uno C）；
#       對立旗標無變異時相關不可計算，記 not_computable。膀胱可套用者只有 1 個重現，只描述分組、不算相關。
# 輸出：results/step7_excess_<cancer>_<date>.csv、step7_signal_subset_*、step7_direction_*、step7_groups_*、step7_groups_K_*、step7_pointbiserial_*（腎）、step7_inputs_*
set.seed(2026)
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; odate <- args[2]
d4 <- if (length(args) >= 3) args[3] else "20261104"; d3 <- if (length(args) >= 4) args[4] else "20261106"; B <- if (length(args) >= 5) as.integer(args[5]) else 1000L
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R")
cfg <- rf_cfg(cancer)
elig_file <- file.path(RF, "results", sprintf("step1_eligible_cohorts_%s.csv", RF_FREEZE_DATE))
lay_file <- file.path(RF, "results", sprintf("step1_layers_%s_%s.csv", cancer, RF_FREEZE_DATE))
s4_file <- file.path(RF, "results", sprintf("step4_summary_%s_%s.csv", cancer, d4))
m4_file <- file.path(RF, "results", sprintf("step4_models_%s_%s.csv", cancer, d4))
ns_file <- file.path(RF, "results", sprintf("step3_null_sets_%s_%s.csv", cancer, d3))
rf_md5_check(c(elig_file, lay_file))
out <- function(stem) file.path(RF, "results", sprintf("%s_%s_%s.csv", stem, cancer, odate))
ins <- c(elig_file, lay_file, s4_file, m4_file, ns_file)
fwrite(data.table(file = ins, in_freeze_manifest = ins %in% c(elig_file, lay_file), md5 = unname(tools::md5sum(ins))), out("step7_inputs"))

S4 <- fread(s4_file, na.strings = c("", "NA")); M4 <- fread(m4_file, na.strings = c("", "NA")); NS <- fread(ns_file, na.strings = c("", "NA"))
EL <- fread(elig_file)[cancer == cfg$cancer]
E <- S4[estimable == TRUE]; E <- merge(E, EL[, .(signature_id, route_status)], by = "signature_id", all.x = TRUE)
setorder(E, signature_id)
stopifnot(all(E$signature_id %in% unique(NS$signature_id)))
rf_lg(cancer, "| 分母", nrow(E), "| 層 A", sum(E$layer == "A"), "| 層 B", sum(E$layer == "B"), "| 觀察對立", sum(E$opposing), "| bootstrap B", B)

## 旗標矩陣：signature × 面板（set），不可估計記不對立（4.4）
flag_mat <- function(which_null) {
  x <- NS[null == which_null & signature_id %in% E$signature_id, .(signature_id, set, opposing = estimable & opposing)]
  M <- dcast(x, signature_id ~ set, value.var = "opposing"); M <- M[match(E$signature_id, signature_id)]
  as.matrix(M[, -1]) * 1
}
F4 <- flag_mat("N4"); F5 <- flag_mat("N5"); stopifnot(nrow(F4) == nrow(E), nrow(F5) == nrow(E))
NP <- ncol(F4); rf_lg("面板數", NP, "| 隨機旗標缺失", sum(is.na(F4)), sum(is.na(F5)))
F4[is.na(F4)] <- 0; F5[is.na(F5)] <- 0

## (1) 超額量與 bootstrap
excess_block <- function(idx, label, stratum) {
  obs <- sum(E$opposing[idx]); e4 <- colSums(F4[idx, , drop = FALSE]); e5 <- colSums(F5[idx, , drop = FALSE])
  bs <- replicate(B, { j <- sample(idx, length(idx), replace = TRUE); c(sum(E$opposing[j]) - median(colSums(F4[j, , drop = FALSE])), sum(E$opposing[j]) - median(colSums(F5[j, , drop = FALSE]))) })
  data.table(cancer = cancer, stratum = stratum, label = label, n = length(idx), observed = obs,
             N4_expected_median = median(e4), N4_expected_mean = mean(e4), N4_p95 = unname(quantile(e4, 0.95)), excess_N4 = obs - median(e4),
             excess_N4_boot_lo = unname(quantile(bs[1, ], 0.025)), excess_N4_boot_hi = unname(quantile(bs[1, ], 0.975)),
             N5_expected_median = median(e5), N5_expected_mean = mean(e5), N5_p95 = unname(quantile(e5, 0.95)), excess_N5 = obs - median(e5),
             excess_N5_boot_lo = unname(quantile(bs[2, ], 0.025)), excess_N5_boot_hi = unname(quantile(bs[2, ], 0.975)), boot_B = B)
}
EX <- rbind(excess_block(seq_len(nrow(E)), "all estimable", "all"),
            excess_block(which(E$layer == "A"), "layer A", "A"),
            excess_block(which(E$layer == "B"), "layer B", "B"))
fwrite(EX, out("step7_excess"))

## (2) 對立且整體無訊號子集（只報觀察數與比例）
SS <- data.table(cancer = cancer, n_estimable = nrow(E), n_opposing = sum(E$opposing),
                 n_opposing_no_signal = sum(E$signal_cell == "opposing_no_signal", na.rm = TRUE), n_opposing_with_signal = sum(E$signal_cell == "opposing_with_signal", na.rm = TRUE),
                 n_no_opposing_with_signal = sum(E$signal_cell == "no_opposing_with_signal", na.rm = TRUE), n_no_opposing_no_signal = sum(E$signal_cell == "no_opposing_no_signal", na.rm = TRUE))
SS[, prop_no_signal_among_opposing := if (n_opposing > 0) n_opposing_no_signal / n_opposing else NA_real_]
fwrite(SS, out("step7_signal_subset"))

## (3) 成分單變項（M1）HR 方向表（分母內 signature；M1 的每成分 HR 為校正分期的單成分模型）
M1 <- M4[model == "M1" & signature_id %in% E$signature_id]
DIR <- M1[, .(n_components = .N, n_signatures = uniqueN(signature_id), hr_gt1 = sum(hr_sd > 1), hr_lt1 = sum(hr_sd < 1),
              sig_gt1 = sum(hr_lo > 1), sig_lt1 = sum(hr_hi < 1), hr_median = median(hr_sd), hr_q1 = unname(quantile(hr_sd, 0.25)), hr_q3 = unname(quantile(hr_sd, 0.75))), by = .(term)]
DIR[, class_type := fifelse(term == "residual", "residual (not a cell class)", "named")]
DIR <- DIR[order(factor(term, levels = c(RF_NAMED, "residual")))]
DIR[, cancer := cancer]; fwrite(DIR, out("step7_direction"))

## (4) 重現分組
E[, route_status := fifelse(is.na(route_status), "unknown", route_status)]
grp_block <- function(idx, g) {
  e4 <- colSums(F4[idx, , drop = FALSE])
  data.table(cancer = cancer, route_status = g, n = length(idx), n_layer_A = sum(E$layer[idx] == "A"), n_opposing = sum(E$opposing[idx]), prop_opposing = mean(E$opposing[idx]),
             N4_expected_median = median(e4), N4_expected_mean = mean(e4), N4_p95 = unname(quantile(e4, 0.95)),
             K_median = median(E$K[idx]), K_min = min(E$K[idx]), K_max = max(E$K[idx]), pooled_c_median = median(E$pooled_c[idx], na.rm = TRUE))
}
GR <- rbindlist(lapply(sort(unique(E$route_status)), function(g) grp_block(which(E$route_status == g), g)))
GR <- rbind(GR, grp_block(seq_len(nrow(E)), "all"))
fwrite(GR, out("step7_groups"))
GK <- E[, .N, by = .(route_status, K)][order(route_status, K)]; GK[, cancer := cancer]; fwrite(GK, out("step7_groups_K"))

## 腎：對立對 pooled Uno C 的點雙列相關與 N4 參考分布
if (cancer == "kidney") {
  pc <- E$pooled_c; opp <- as.numeric(E$opposing)
  r_real <- if (sd(opp) > 0) cor(opp, pc) else NA_real_
  r_boot <- if (sd(opp) > 0) replicate(B, { j <- sample(seq_along(opp), replace = TRUE); if (sd(opp[j]) > 0) cor(opp[j], pc[j]) else NA_real_ }) else rep(NA_real_, B)
  r_ref <- apply(F4, 2, function(f) if (sd(f) > 0) cor(f, pc) else NA_real_)
  PB <- data.table(cancer = cancer, n = nrow(E), n_opposing = sum(opp), r_pointbiserial = r_real,
                   status = if (is.na(r_real)) "not_computable (no variance in opposing flag)" else "computed",
                   r_boot_lo = if (all(is.na(r_boot))) NA_real_ else unname(quantile(r_boot, 0.025, na.rm = TRUE)), r_boot_hi = if (all(is.na(r_boot))) NA_real_ else unname(quantile(r_boot, 0.975, na.rm = TRUE)),
                   N4_ref_panels = NP, N4_ref_panels_computable = sum(!is.na(r_ref)), N4_ref_median = median(r_ref, na.rm = TRUE),
                   N4_ref_p025 = unname(quantile(r_ref, 0.025, na.rm = TRUE)), N4_ref_p975 = unname(quantile(r_ref, 0.975, na.rm = TRUE)),
                   note = "reference: per N4 panel, correlation between that panel's random opposing flags and the real signatures' pooled Uno C (structural reference, 1.3 F-H2b)")
  fwrite(PB, out("step7_pointbiserial"))
}

options(width = 220)
cat("\n=== (1) 超額量 ===\n"); print(EX[, .(stratum, n, observed, N4_expected_median, N4_expected_mean = round(N4_expected_mean, 2), N4_p95, excess_N4, excess_N4_boot_lo, excess_N4_boot_hi, N5_expected_median, N5_p95, excess_N5, excess_N5_boot_lo, excess_N5_boot_hi)])
cat("\n=== (2) 整體訊號分層格 ===\n"); print(SS)
cat("\n=== (3) 成分 M1 方向表 ===\n"); print(DIR[, .(term, n_components, n_signatures, hr_gt1, hr_lt1, sig_gt1, sig_lt1, hr_median = round(hr_median, 3), hr_q1 = round(hr_q1, 3), hr_q3 = round(hr_q3, 3))])
cat("\n=== (4) 重現分組 ===\n"); print(GR[, .(route_status, n, n_layer_A, n_opposing, prop_opposing, N4_expected_median, N4_expected_mean = round(N4_expected_mean, 2), K_median, K_min, K_max, pooled_c_median = round(pooled_c_median, 3))])
print(dcast(GK, route_status ~ K, value.var = "N", fill = 0))
if (cancer == "kidney") { cat("\n=== 點雙列相關 ===\n"); print(PB[, .(n, n_opposing, r_pointbiserial, status, N4_ref_panels_computable, N4_ref_median = round(N4_ref_median, 3), N4_ref_p025 = round(N4_ref_p025, 3), N4_ref_p975 = round(N4_ref_p975, 3))]) }
rf_lg("07 done:", cancer)
