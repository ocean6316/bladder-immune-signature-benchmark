# 07_reported_vs_reeval.R — Step 7 原文報告值 vs 重評（設計 v2.1 Step 7）
# 只比較同指標同時間點：原文 C-index 對本研究 Harrell C；原文 t 年 AUC 對本研究 t 年 tdAUC（timeROC，IPCW）；原文反應 AUC 對 Step 5 反應 AUC。
# A 組（同世代，反映實作忠實度與原文報告條件）：
#   - TCGA：原文訓練報告值（results/reported_train_metrics_parsed_<date>.csv，Step 2a）對本研究 TCGA 全體（results/fidelity_check_<date>.csv）；
#   - 原文驗證世代：results/reported_validation_metrics_parsed_<date>.csv 中 cohort_std 為本研究世代（含 TCGA_entire）者，
#     對本研究同世代、同 endpoint（原文未說明者視為 OS；該世代無 OS 時用其唯一 endpoint）的重算值。TCGA_internal_test 無法重建切分，不比較。
# B 組（新世代，反映轉移性）：原文 TCGA 訓練報告值對本研究在原文未用過、範圍一致世代（eligible_main）的 Step 2 主要 endpoint 重算值；
#   次要參考：原文外部驗證報告值（同指標）的中位數。
# endpoint：原文未說明者視為 OS；DSS 與 CSS 視為同一概念依世代欄位對應；PFS 等本研究無資料者與非標準時間點不比較。
# 依獨立審查補充（2026-09-29）：外部驗證中位數先排除 nomogram 再取（納入 nomogram 為真正的敏感度）；
#   敏感度「排除 Step 2a 忠實度標記者」（計畫第十一節既列）；A 組驗證「不含 TCGA 全體」版本（TCGA 全體含原文訓練樣本）；
#   signature 內 A 對 B 的配對比較；B 組依世代的摘要；未比較列的清單計數。
# 主分析：score 單獨的數值（排除 note 標 nomogram 者）、z-score 版、去重複（排除 Jiang_2020_32884943）；nomogram 納入、center 版為敏感度。
# 摘要：每組 × 指標的配對數、signature 數、中位數、差值（原文 − 重評）中位數與四分位距、差值 > 0.05 / > 0.10 比例；
#   Wilcoxon 符號等級檢定以 signature 為單位（B 組先對各世代差值取平均）。用語：「重評值低於原報告值」。
# 用法：Rscript 07_reported_vs_reeval.R <date>
# 輸出：results/step7_pairs_<date>.csv、step7_summary_<date>.csv、step7_reeval_metrics_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(timeROC) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"
logm <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
source("scripts/lib_step2.R")
DUP_DROP <- "Jiang_2020_32884943"

co <- readRDS("data/processed/cohorts_norm_v3.rds")
SC <- list(zscore = readRDS(sprintf("results/scores_%s.rds", date)), center = readRDS(sprintf("results/scores_%s_center.rds", date)))
idx <- fread("signatures/signature_index.csv", colClasses = list(character = "pmid"))
tr <- fread(sprintf("results/reported_train_metrics_parsed_%s.csv", date), colClasses = list(character = "pmid"))
va <- fread(sprintf("results/reported_validation_metrics_parsed_%s.csv", date))
fid <- fread(sprintf("results/fidelity_check_%s.csv", date), colClasses = list(character = "pmid"))
perf <- fread(sprintf("results/step2_performance_%s.csv", date), colClasses = list(character = "pmid"))
s5 <- fread(sprintf("results/step5_ici_%s.csv", date))
scope <- fread(sprintf("results/signature_scope_%s.csv", date))
evaluable <- scope[tier %in% c("complete", "approx"), signature_id]

## 本研究重算值：各世代 × 可用 endpoint × Harrell C 與 tdAUC 12–60 月
ep_avail <- list(GSE13507 = c("OS", "CSS"), GSE31684 = c("OS", "DSS"), GSE48075 = c("OS", "DSS"), GSE32894 = "DSS", UROMOL = "PFS",
                 IMvigor210 = "OS", GSE176307 = "OS", TCGA = c("OS", "DSS", "PFI"))
tdauc <- function(t, e, s, tm) { ok <- tm < max(t); out <- rep(NA_real_, length(tm))
  if (any(ok)) { r <- tryCatch(timeROC(t, e, s, cause = 1, times = tm[ok], iid = FALSE), error = function(err) NULL)
    if (!is.null(r)) { a <- r$AUC; nm <- sub("^t=", "", names(a)); out[ok] <- as.numeric(a[match(as.character(tm[ok]), nm)]) } }
  out }
tms <- c(12, 24, 36, 48, 60)
rv <- list()
for (cn in names(ep_avail)) for (ep in ep_avail[[cn]]) {
  cl <- co[[cn]]$clin; t <- cl[[paste0(ep, ".time")]]; e <- cl[[ep]]; ok <- !is.na(t) & t > 0 & !is.na(e)
  if (sum(e[ok]) < 5) next
  for (variant in names(SC)) for (sid in intersect(names(SC[[variant]]), evaluable)) {
    s <- SC[[variant]][[sid]][[cn]]; if (is.null(s)) next
    sco <- s$score[match(cl$sample, s$sample)]; k <- ok & !is.na(sco)
    au <- tdauc(t[k], e[k], sco[k], tms)
    rv[[length(rv) + 1]] <- data.table(signature_id = sid, variant = variant, cohort = cn, endpoint = ep, n = sum(k), events = sum(e[k]),
      c_index = har_c(t[k], e[k], sco[k]), auc_1y = au[1], auc_2y = au[2], auc_3y = au[3], auc_4y = au[4], auc_5y = au[5])
  }
  logm("re-evaluated", cn, ep)
}
rv <- rbindlist(rv)
rvl <- melt(rv, id.vars = c("signature_id", "variant", "cohort", "endpoint", "n", "events"), variable.name = "metric", value.name = "reeval", variable.factor = FALSE)
resp <- s5[, .(signature_id, variant, cohort, endpoint = "response", n = n_resp, events = n_responders, metric = "auc_unspecified", reeval = auc)]
rvl <- rbind(rvl, resp)
fwrite(rvl, sprintf("results/step7_reeval_metrics_%s.csv", date))

## 原文報告值（長表）
trl <- melt(tr[, .(pmid, auc_1y = rep_auc1, auc_3y = rep_auc3, auc_5y = rep_auc5, c_index = rep_cindex)], id.vars = "pmid", variable.name = "metric", value.name = "reported", variable.factor = FALSE)
trl <- trl[!is.na(reported)]
trl <- merge(trl, idx[, .(pmid, signature_id)], by = "pmid")[signature_id %in% evaluable]
trl[, `:=`(cohort = "TCGA", endpoint = "OS", nomogram = FALSE, source = "train")]
va <- va[signature_id %in% evaluable & !is.na(value)]
va[, nomogram := grepl("nomogram", note, ignore.case = TRUE)]
va[, cohort := fifelse(cohort_std == "TCGA_entire", "TCGA", cohort_std)]
va[, endpoint2 := fifelse(endpoint %in% c("NR", ""), NA_character_, endpoint)]
va[is.na(endpoint2), endpoint2 := sapply(cohort, function(cn) if (cn %in% names(ep_avail)) ep_avail[[cn]][1] else NA_character_)]
va[metric == "auc_unspecified" & endpoint == "response", endpoint2 := "response"]
# DSS 與 CSS 同為癌症特異存活：依本研究該世代的欄位名稱對應（GSE13507 為 CSS；GSE31684、GSE48075 為 DSS）
va[cohort == "GSE13507" & endpoint2 == "DSS", endpoint2 := "CSS"]
va[cohort %in% c("GSE31684", "GSE48075") & endpoint2 == "CSS", endpoint2 := "DSS"]

## A 組：同世代
A_tr <- merge(trl, rvl[cohort == "TCGA" & endpoint == "OS"], by = c("signature_id", "cohort", "endpoint", "metric"), allow.cartesian = TRUE)
A_va <- merge(va[cohort %in% c(names(ep_avail)), .(signature_id, cohort, endpoint = endpoint2, metric, reported = value, nomogram, source = "validation", note)],
              rvl, by = c("signature_id", "cohort", "endpoint", "metric"), allow.cartesian = TRUE)
A <- rbind(A_tr[, .(signature_id, variant, group = "A_same_cohort", source, cohort, endpoint, metric, reported, reeval, nomogram)],
           A_va[, .(signature_id, variant, group = "A_same_cohort", source, cohort, endpoint, metric, reported, reeval, nomogram)])
unmatched <- va[cohort %in% names(ep_avail)][!A_va, on = c("signature_id", "cohort", endpoint2 = "endpoint", "metric")]
logm("A: TCGA pairs", nrow(A_tr), "| validation pairs", nrow(A_va), "| validation rows in our cohorts not matched", nrow(unmatched))

## B 組：新世代（參考 = 原文 TCGA 訓練值；次要參考 = 原文外部驗證值中位數）
elig <- perf[eligible_main == TRUE, .(signature_id, variant, cohort_s2 = cohort, cohort = sub("_all$", "", cohort), endpoint)]
ours_B <- merge(elig, rvl, by = c("signature_id", "variant", "cohort", "endpoint"))
B1 <- merge(trl[, .(signature_id, metric, reported, nomogram, source = "train")], ours_B, by = c("signature_id", "metric"), allow.cartesian = TRUE)
extref <- rbind(
  va[!cohort %in% c("TCGA", "TCGA_internal_test") & metric %in% c("auc_1y", "auc_3y", "auc_5y", "c_index") & !nomogram,
     .(reported = median(value), nomogram = FALSE), by = .(signature_id, metric)],
  va[!cohort %in% c("TCGA", "TCGA_internal_test") & metric %in% c("auc_1y", "auc_3y", "auc_5y", "c_index") & signature_id %in% va[nomogram == TRUE, signature_id],
     .(reported = median(value), nomogram = TRUE), by = .(signature_id, metric)])   # nomogram = TRUE 列：含 nomogram 值的中位數（敏感度）
B2 <- merge(extref[, .(signature_id, metric, reported, nomogram, source = "external_median")], ours_B, by = c("signature_id", "metric"), allow.cartesian = TRUE)
B <- rbind(B1[, .(signature_id, variant, group = "B_new_cohort", source, cohort, endpoint, metric, reported, reeval, nomogram)],
           B2[, .(signature_id, variant, group = "B_new_cohort", source, cohort, endpoint, metric, reported, reeval, nomogram)])

P <- rbind(A, B)[!is.na(reeval)]
P[, diff := reported - reeval][, main := !nomogram & signature_id != DUP_DROP & variant == "zscore"]
flagged <- fid[variant == "zscore" & fidelity_flag == TRUE, unique(signature_id)]
P[, fidelity_flagged := signature_id %in% flagged]
setorder(P, group, source, metric, signature_id, cohort)
fwrite(P, sprintf("results/step7_pairs_%s.csv", date))

summ_fun <- function(d) {
  sig <- d[, .(diff = mean(diff)), by = signature_id]
  data.table(n_pairs = nrow(d), n_sig = uniqueN(d$signature_id), med_reported = median(d$reported), med_reeval = median(d$reeval),
             med_diff = median(d$diff), q1_diff = quantile(d$diff, .25), q3_diff = quantile(d$diff, .75),
             prop_diff_gt_005 = mean(d$diff > 0.05), prop_diff_gt_010 = mean(d$diff > 0.10), prop_reeval_lower = mean(d$diff > 0),
             wilcox_p_sig = if (nrow(sig) >= 5) suppressWarnings(wilcox.test(sig$diff)$p.value) else NA_real_)
}
sm <- function(d, ver, metric_col) { d <- copy(d); d[, metric_g := if (metric_col == "all") "all_metrics" else get(metric_col)]
  out <- d[, summ_fun(.SD), by = .(group, source, metric = metric_g)]; out[, version := ver]; setcolorder(out, "version"); out }
S <- rbind(
  sm(P[main == TRUE], "main", "metric"),
  sm(P[main == TRUE], "main", "all"),
  sm(P[variant == "zscore" & signature_id != DUP_DROP], "incl_nomogram", "all"),
  sm(P[variant == "center" & !nomogram & signature_id != DUP_DROP], "center", "all"),
  sm(P[main == TRUE & group == "A_same_cohort" & source == "validation"], "main_by_cohort", "cohort"),
  sm(P[main == TRUE & group == "B_new_cohort"], "main_B_by_cohort", "cohort"),
  sm(P[main == TRUE & !fidelity_flagged], "excl_fidelity_flagged", "all"),
  sm(P[main == TRUE & fidelity_flagged], "fidelity_flagged_only", "all"),
  sm(P[main == TRUE & !(group == "A_same_cohort" & source == "validation" & cohort == "TCGA")], "A_val_excl_TCGA_entire", "all"),
  { d <- P[main == TRUE & group == "B_new_cohort" & metric == "auc_5y"]; x <- sm(d, "B_auc5y_by_cohort", "cohort"); x },
  { d <- P[main == TRUE & !fidelity_flagged & metric == "auc_5y"]; sm(d, "excl_flagged_auc5y", "metric") },
  sm(P[variant == "zscore" & signature_id != DUP_DROP & (group != "B_new_cohort" | source != "external_median" | nomogram | !(signature_id %in% va[nomogram == TRUE, signature_id]))],
     "incl_nomogram_true", "all"))
## signature 內 A（TCGA 訓練值）對 B（TCGA 訓練值）的比較
wab <- P[main == TRUE & source == "train", .(diff = mean(diff)), by = .(signature_id, group)]
wab <- dcast(wab, signature_id ~ group, value.var = "diff")[!is.na(A_same_cohort) & !is.na(B_new_cohort)]
wab[, B_minus_A := B_new_cohort - A_same_cohort]
S <- rbind(S, data.table(version = "within_signature_A_vs_B_train", group = "B_minus_A", source = "train", metric = "all_metrics",
  n_pairs = nrow(wab), n_sig = nrow(wab), med_reported = NA_real_, med_reeval = NA_real_, med_diff = median(wab$B_minus_A),
  q1_diff = quantile(wab$B_minus_A, .25), q3_diff = quantile(wab$B_minus_A, .75), prop_diff_gt_005 = mean(wab$B_minus_A > 0.05),
  prop_diff_gt_010 = mean(wab$B_minus_A > 0.10), prop_reeval_lower = mean(wab$B_minus_A > 0), wilcox_p_sig = suppressWarnings(wilcox.test(wab$B_minus_A)$p.value)), fill = TRUE)
cat("within-signature A vs B (train reference): n", nrow(wab), "| median A", round(median(wab$A_same_cohort), 3), "| median B", round(median(wab$B_new_cohort), 3),
    "| median B-A", round(median(wab$B_minus_A), 3), "| B>A", sum(wab$B_minus_A > 0), "\n")
cat("A pairs with re-evaluated higher:", P[main == TRUE & group == "A_same_cohort" & diff < 0, .N], "of", P[main == TRUE & group == "A_same_cohort", .N],
    "| max", round(-min(P[main == TRUE & group == "A_same_cohort", diff]), 3), "\n")
cat("reeval AUC < 0.5 share (B train, auc):", round(P[main == TRUE & group == "B_new_cohort" & source == "train" & metric != "c_index", mean(reeval < 0.5)], 3), "\n")
cat("validation rows not compared by cohort_std:\n"); print(va[!cohort %in% names(ep_avail), .N, by = cohort_std])
fwrite(S, sprintf("results/step7_summary_%s.csv", date))

options(width = 220)
cat("\n=== summary ===\n"); print(S, digits = 3)
cat("\n=== unmatched validation rows in our cohorts (reason check) ===\n"); print(unmatched[, .(signature_id, cohort, endpoint, endpoint2, metric, value, note)])
cat("\n=== largest drops (A validation, main) ===\n"); print(P[main == TRUE & group == "A_same_cohort" & source == "validation"][order(-diff)][1:10, .(signature_id, cohort, endpoint, metric, reported, reeval = round(reeval, 3), diff = round(diff, 3))])
cat("\n=== re-evaluated higher than reported (A, main) ===\n"); print(P[main == TRUE & group == "A_same_cohort" & diff < 0, .(signature_id, source, cohort, endpoint, metric, reported, reeval = round(reeval, 3), diff = round(diff, 3))])
logm("saved")
