# 路線 F Step F4：留一世代交叉（F-H3，探索性；凍結計畫 v4 1.3 F-H3、4.5；附錄 B 06）
# 用法：Rscript --encoding=UTF-8 scripts/06_loco.R <cancer: bladder|kidney> <out_date> [step4_date=20261104]
# 4.5 的分母 = 主判定（04）被判「內含對立」的 signature；1.3 規定 n_對立 < 8 時不判定、記「不適用」（1.4：F-H3 不可評估記不適用，不記不支持）。
# 本腳本先讀 04 的 summary 計算分母；分母 < 8 時只輸出一列狀態表，不讀任何世代物件、不配適任何模型。
# 分母 ≥ 8 時停止並提示：留一世代交叉與 N4 校準尚未實作（凍結時預期不會走到這裡；若走到，須先實作 4.5 再跑）。
# 輸出：results/step6_loco_<cancer>_<date>.csv（狀態、分母、門檻、凍結時算出的可做數）、step6_inputs_<cancer>_<date>.csv
set.seed(2026)
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; odate <- args[2]; d4 <- if (length(args) >= 3) args[3] else "20261104"
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R")
cfg <- rf_cfg(cancer)
elig_file <- file.path(RF, "results", sprintf("step1_eligible_cohorts_%s.csv", RF_FREEZE_DATE))
s4_file <- file.path(RF, "results", sprintf("step4_summary_%s_%s.csv", cancer, d4))
rf_md5_check(elig_file)
out <- function(stem) file.path(RF, "results", sprintf("%s_%s_%s.csv", stem, cancer, odate))
ins <- c(elig_file, s4_file); fwrite(data.table(file = ins, in_freeze_manifest = ins == elig_file, md5 = unname(tools::md5sum(ins))), out("step6_inputs"))

S4 <- fread(s4_file, na.strings = c("", "NA")); EL <- fread(elig_file)[cancer == cfg$cancer]
E <- S4[estimable == TRUE]
n_opp <- sum(E$opposing); THR <- 8L
loco_ok <- EL[pooled_m2_estimable == 1 & loco_applicable_v4 == 1]
res <- data.table(cancer = cancer, n_estimable = nrow(E), n_opposing = n_opp, threshold_min_opposing = THR,
                  n_loco_feasible_frozen = nrow(loco_ok), n_loco_feasible_frozen_layer_A = sum(loco_ok$layer == "A"),
                  n_opposing_and_loco_feasible = sum(E[opposing == TRUE, signature_id] %in% loco_ok$signature_id),
                  status = if (n_opp < THR) "not_applicable" else "applicable (not implemented in this script)",
                  rule = "plan v4 1.3 F-H3: n_opposing < 8 -> no judgement, record not applicable; 1.4: record not applicable, not unsupported")
fwrite(res, out("step6_loco"))
options(width = 200); print(res)
if (n_opp >= THR) stop("F-H3 分母 ≥ 8：留一世代交叉尚未實作，請先依 4.5 實作再跑")
rf_lg("06 done:", cancer, "| F-H3 不適用（對立", n_opp, "< ", THR, "）")
