# 路線 F Step F2 前置：整體分數 S 與成分分數 C_k（凍結計畫 v4 3.3、3.4；附錄 B 03）
# 用法：Rscript --encoding=UTF-8 scripts/03_component_scores.R <cancer: bladder|kidney> <out_date> [attribution tag=20261103m]
# 讀：凍結世代物件（只用 expr 與 clin$sample 作樣本對齊，不讀任何存活／療效欄位）、歸屬表、名單、層表、合格世代表；執行前核對凍結清單 md5。
# 計算：名單內全部 signature（膀胱 51、腎 48）在全部使用世代（含 TCGA 訓練世代、ICI 世代）的 S 與 C_k；退出規則逐世代記錄。
# 輸出：data/processed/step2_component_scores_<cancer>_<date>.rds（每 signature：df、w、comps、named）
#       results/step2_scoring_log_<cancer>_<date>.csv（signature × 世代：基因數、缺失、成分可測數、狀態）
#       results/step2_component_scores_long_<cancer>_<date>.csv（長表：signature、cohort、sample、component、score；S 以 component = "S"）
#       results/step2_scores_vs_eligible_<cancer>_<date>.csv（分母內 signature 的合格世代是否全部可評）
set.seed(2026)
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; odate <- args[2]; tag <- if (length(args) >= 3) args[3] else "20261103m"
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R")
cfg <- rf_cfg(cancer)
att_file <- file.path(RF, "data/processed", sprintf("gene_attribution_%s_%s.csv", cancer, tag))
lst_file <- file.path(RF, "data/reference", sprintf("signature_list_F_%s.csv", RF_FREEZE_DATE))
lay_file <- file.path(RF, "results", sprintf("step1_layers_%s_%s.csv", cancer, RF_FREEZE_DATE))
elig_file <- file.path(RF, "results", sprintf("step1_eligible_cohorts_%s.csv", RF_FREEZE_DATE))
rf_md5_check(c(cfg$cohorts, att_file, lst_file, lay_file, elig_file))
out <- function(stem, ext = "csv") file.path(RF, if (ext == "rds") "data/processed" else "results", sprintf("%s_%s_%s.%s", stem, cancer, odate, ext))

## 世代：只留 expr；clin 只取 sample 欄做對齊檢查
co <- readRDS(cfg$cohorts)
Z <- list(); align <- list()
for (cn in cfg$use) {
  x <- co[[cn]]; E <- as.matrix(x$expr); ids <- x$clin$sample
  Z[[cn]] <- rf_zrow(E)
  align[[cn]] <- data.table(cohort = cn, n_expr = ncol(E), n_clin = length(ids), n_matched = sum(colnames(E) %in% ids), n_genes_z = nrow(Z[[cn]]))
}
rm(co); invisible(gc())
align <- rbindlist(align); cat("\n=== 樣本對齊（expr 欄名 vs clin$sample）與可用基因數 ===\n"); print(align)
if (any(align$n_matched < align$n_expr)) rf_lg("注意：有世代的 expr 樣本未全部對上 clin$sample，04 配適時以交集為準")

## 歸屬表與名單
lst <- fread(lst_file); keep <- lst[cancer == cfg$cancer, signature_id]
att <- fread(att_file, colClasses = list(character = "pmid")); att <- att[signature_id %in% keep]
lay <- fread(lay_file); lay <- lay[tag == get("tag", envir = globalenv())]
rf_lg(cancer, "| signatures:", uniqueN(att$signature_id), "of", length(keep), "| tag:", tag, "| cohorts:", paste(cfg$use, collapse = ","))

## 計分
SC <- list(); logs <- list(); long <- list()
for (sid in sort(unique(att$signature_id))) {
  B <- rf_build_scores(att[signature_id == sid], Z, cfg$use, sid)
  SC[[sid]] <- B[c("df", "w", "comps", "named")]; logs[[sid]] <- B$log
  if (!is.null(B$df)) {
    m <- melt(B$df, id.vars = c("sample", "cohort"), variable.name = "component", value.name = "score"); m[, signature_id := sid]
    long[[sid]] <- m[, .(signature_id, cohort, sample, component, score = round(score, 6))]
  }
}
LOG <- rbindlist(logs); LOG <- merge(LOG, lay[, .(signature_id, layer)], by = "signature_id", all.x = TRUE)
saveRDS(SC, out("step2_component_scores", "rds")); fwrite(LOG, out("step2_scoring_log")); fwrite(rbindlist(long), out("step2_component_scores_long"))

cat("\n=== 各世代 signature 狀態（全部名單）===\n"); print(dcast(LOG[, .N, by = .(cohort, status = sub(":.*", "", status))], cohort ~ status, value.var = "N", fill = 0))
cat("\n=== 可套用（層 A／B）signature 在各世代的狀態 ===\n"); print(dcast(LOG[layer %in% c("A", "B"), .N, by = .(cohort, status = sub(":.*", "", status))], cohort ~ status, value.var = "N", fill = 0))

## 與合格世代表交叉：分母內 signature 的合格世代是否全部可評（應全部可評；否則列出）
elig <- fread(elig_file); elig <- elig[cancer == cfg$cancer & pooled_m2_estimable == 1]
chk <- rbindlist(lapply(seq_len(nrow(elig)), function(r) {
  sid <- elig$signature_id[r]; ec <- strsplit(elig$eligible_cohorts[r], ";")[[1]]
  st <- LOG[signature_id == sid & cohort %in% ec]
  data.table(signature_id = sid, layer = elig$layer[r], K = elig$K_components[r], eligible_cohorts = elig$eligible_cohorts[r], k = length(ec),
             n_ok = sum(st$status == "ok"), all_ok = all(st$status == "ok"), not_ok = paste(st[status != "ok", paste0(cohort, ":", status)], collapse = ";"))
}))
fwrite(chk, out("step2_scores_vs_eligible"))
cat("\n=== 分母內 signature：合格世代全部可評？===\n"); print(chk[, .N, by = .(layer, all_ok)][order(layer, -all_ok)])
if (any(!chk$all_ok)) { cat("合格世代有退出者：\n"); print(chk[all_ok == FALSE, .(signature_id, layer, not_ok)]) }
rf_lg("done:", cancer)
