# 05_ici.R — Step 5 ICI 治療族群內的關聯（設計 v2.1 Step 5）
# 世代：IMvigor210（atezolizumab）、GSE176307（多種 ICI）。用語：「與 ICI 治療下反應相關」「ICI 族群內預後關聯」，不稱 predictive。
# 反應：CR/PR = 1，SD/PD = 0（NE / NA 排除）。
# 方向（事先固定、不折疊）：signature 分數越高預後越差，預期分數越低越可能反應，故以 −score 預測反應；T-effector（tGE8，Mariathasan 2018）
#   以世代內 z-score 平均預測反應（越高越可能反應）。AUC = P(反應者的預測值 > 非反應者)；AUC < 0.5 表示與預期方向相反。
# 指標：AUC 與 DeLong 95% CI；與 T-effector 的配對 DeLong（ΔAUC 與 95% CI）；ICI 下 OS 校正 HR per SD
#   （IMvigor210 校正 IC、TMB；GSE176307 校正 TMB；沿用 lib_step2 的 adj_hr，EPV < 10 只留 TMB）與 OS Uno C（描述）。
# 判定：「與反應相關」= AUC 95% CI 下限 > 0.5；「優於 T-effector」= ΔAUC 95% CI 下限 > 0。
# 旗標：原文用過該 ICI 世代（train / validated）者自主要結果排除，全納入為敏感度。重複 signature 依選項 A 排除 Jiang_2020_32884943。
# 主要結果只含完整係數層（設計第三節：近似計分為次要與敏感度）；含近似計分層列為敏感度（依獨立審查修正，2026-09-29）。
# 多重性：AUC 檢定（H0：AUC = 0.5）的 p 值，每世代 × 計分版本以主要結果內的 signature 為 family 做 BH。
# H3：complete 層且兩個 ICI 世代皆 independent 者為分母；只有一個獨立 ICI 世代者另表。
# 敏感度：GSE176307 依藥物分層（atezolizumab、pembrolizumab）；全納入（含 validated）；center 版。
# 用法：Rscript 05_ici.R <date>
# 輸出：results/step5_ici_<date>.csv、step5_teff_benchmark_<date>.csv、step5_drug_strata_<date>.csv、step5_summary_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(pROC) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"
logm <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
source("scripts/lib_step2.R")
DUP_DROP <- "Jiang_2020_32884943"
teff_genes <- c("CD8A", "GZMA", "GZMB", "IFNG", "CXCL9", "CXCL10", "PRF1", "TBX21")

co <- readRDS("data/processed/cohorts_norm_v3.rds")
SC <- list(zscore = readRDS(sprintf("results/scores_%s.rds", date)), center = readRDS(sprintf("results/scores_%s_center.rds", date)))
flags <- fread("signatures/cohort_overlap_flags_20260929.csv", colClasses = list(character = "pmid"))
scope <- fread(sprintf("results/signature_scope_%s.csv", date), colClasses = list(character = "pmid"))

ici <- list(
  IMvigor210 = list(covs = function(cl) data.frame(IC = factor(cl$IC), TMB = cl$TMB), single = "TMB"),
  GSE176307  = list(covs = function(cl) data.frame(TMB = cl$tmb), single = "TMB"))

auc_obj <- function(y, pred) roc(y, pred, levels = c(0, 1), direction = "<", quiet = TRUE)
auc_stats <- function(r) { a <- as.numeric(auc(r)); v <- var(r, method = "delong"); ci <- a + c(-1, 1) * qnorm(.975) * sqrt(v)
  c(auc = a, lo = ci[1], hi = ci[2], p = 2 * pnorm(-abs(a - 0.5) / sqrt(v))) }
paired <- function(r1, r2) { d <- as.numeric(auc(r1)) - as.numeric(auc(r2))
  s <- sqrt(var(r1, method = "delong") + var(r2, method = "delong") - 2 * cov(r1, r2, method = "delong"))
  c(d = d, lo = d - qnorm(.975) * s, hi = d + qnorm(.975) * s, p = 2 * pnorm(-abs(d) / s)) }

res <- list(); bm <- list(); strata <- list()
for (cn in names(ici)) {
  cl <- co[[cn]]$clin; ex <- co[[cn]]$expr
  te_all <- colMeans(t(scale(t(as.matrix(ex[teff_genes, ])))))   # 世代內 z-score 平均（全世代樣本）
  te <- te_all[cl$sample]
  rs <- !is.na(cl$responder); y <- cl$responder[rs]
  okos <- !is.na(cl$OS.time) & cl$OS.time > 0 & !is.na(cl$OS)
  X <- ici[[cn]]$covs(cl)
  r_te <- auc_obj(y, te[rs]); s_te <- auc_stats(r_te)
  h_te <- adj_hr(cl$OS.time[okos], cl$OS[okos], as.numeric(scale(te[okos])), X[okos, , drop = FALSE], ici[[cn]]$single)
  bm[[cn]] <- data.table(cohort = cn, n_resp = sum(rs), n_responders = sum(y), teff_auc = s_te[["auc"]], teff_lo = s_te[["lo"]], teff_hi = s_te[["hi"]],
                         n_os = sum(okos), os_events = sum(cl$OS[okos]), teff_os_uno_c = uno_c(cl$OS.time[okos], cl$OS[okos], -te[okos]),
                         teff_hr = h_te$hr, teff_hr_lo = h_te$lo, teff_hr_hi = h_te$hi, covariates = h_te$note, n_hr = h_te$n)
  logm(cn, "response n", sum(rs), "responders", sum(y), "| Teff AUC", round(s_te[["auc"]], 3), "| OS n", sum(okos), "events", sum(cl$OS[okos]))
  drug <- if (cn == "GSE176307") cl$io else NULL
  for (variant in c("zscore", "center")) for (sid in names(SC[[variant]])) {
    s <- SC[[variant]][[sid]][[cn]]; if (is.null(s)) next
    sco <- s$score[match(cl$sample, s$sample)]; if (anyNA(sco)) stop("score NA ", sid, cn)
    r <- auc_obj(y, -sco[rs]); st <- auc_stats(r); pd <- paired(r, r_te)
    z <- as.numeric(scale(sco[okos])); h <- adj_hr(cl$OS.time[okos], cl$OS[okos], z, X[okos, , drop = FALSE], ici[[cn]]$single)
    pm <- sub(".*_", "", sid); fl <- flags[pmid == pm & cohort == cn, independence]; sp <- scope[signature_id == sid]
    res[[length(res) + 1]] <- data.table(signature_id = sid, pmid = pm, variant = variant, cohort = cn, independence = fl, tier = sp$tier[1], scope_claim = sp$scope_claim[1],
      n_resp = sum(rs), n_responders = sum(y), auc = st[["auc"]], auc_lo = st[["lo"]], auc_hi = st[["hi"]], auc_p = st[["p"]],
      dauc_vs_teff = pd[["d"]], dauc_lo = pd[["lo"]], dauc_hi = pd[["hi"]], dauc_p = pd[["p"]], cor_teff = cor(-sco, te, method = "spearman"),
      n_os = h$n, os_uno_c = uno_c(cl$OS.time[okos], cl$OS[okos], z), os_hr = h$hr, os_hr_lo = h$lo, os_hr_hi = h$hi, os_hr_p = h$p, os_covariates = h$note)
    if (!is.null(drug) && variant == "zscore") for (dg in c("Atezolizumab", "Pembrolizumab")) {
      k <- rs & drug == dg; yk <- cl$responder[k]
      if (sum(yk) >= 3 && sum(1 - yk) >= 3) { rk <- auc_obj(yk, -sco[k]); sk <- auc_stats(rk); tk <- auc_stats(auc_obj(yk, te[k]))
        strata[[length(strata) + 1]] <- data.table(signature_id = sid, cohort = cn, drug = dg, n = sum(k), responders = sum(yk), auc = sk[["auc"]], auc_lo = sk[["lo"]], auc_hi = sk[["hi"]],
                                                   teff_auc = tk[["auc"]], independence = fl) }
    }
  }
}
res <- rbindlist(res); bm <- rbindlist(bm); strata <- rbindlist(strata)
res[, main := independence == "independent" & signature_id != DUP_DROP & tier == "complete"]
res[, sens_approx := independence == "independent" & signature_id != DUP_DROP & tier %in% c("complete", "approx")]
res[main == TRUE, auc_p_bh := p.adjust(auc_p, "BH"), by = .(cohort, variant)]
res[sens_approx == TRUE, auc_p_bh_incl_approx := p.adjust(auc_p, "BH"), by = .(cohort, variant)]
## signature 是否含 tGE8 基因（與 T-effector 的比較會受影響）
tg <- rbindlist(lapply(unique(res$signature_id), function(sid) { pm <- sub(".*_", "", sid)
  f <- list.files("signatures", pattern = paste0("^", pm, "_.*\\.csv$"), full.names = TRUE)[1]
  g <- fread(f, encoding = "UTF-8", colClasses = "character"); gg <- unique(c(g$gene_symbol, if ("gene_symbol_2" %in% names(g)) g$gene_symbol_2))
  data.table(signature_id = sid, n_teff_genes = sum(teff_genes %in% gg), teff_genes_in_sig = paste(intersect(teff_genes, gg), collapse = ";")) }))
res <- merge(res, tg, by = "signature_id")
res[, resp_assoc := auc_lo > 0.5][, better_teff := dauc_lo > 0][, reverse := auc_hi < 0.5][, os_sig := os_hr_lo > 1]
setorder(res, variant, cohort, -auc)
fwrite(res, sprintf("results/step5_ici_%s.csv", date))
fwrite(bm, sprintf("results/step5_teff_benchmark_%s.csv", date))
fwrite(strata, sprintf("results/step5_drug_strata_%s.csv", date))

## H3 與摘要
summ <- list()
for (vr in c("zscore", "center")) for (tiers in list("complete", c("complete", "approx"))) {
  d <- res[variant == vr & signature_id != DUP_DROP & tier %in% tiers]
  w <- dcast(d, signature_id ~ cohort, value.var = c("independence", "resp_assoc", "better_teff"))
  both <- w[independence_IMvigor210 == "independent" & independence_GSE176307 == "independent"]
  one <- w[xor(independence_IMvigor210 == "independent", independence_GSE176307 == "independent")]
  summ[[length(summ) + 1]] <- data.table(variant = vr, tiers = paste(tiers, collapse = "+"),
    n_both_independent = nrow(both), n_resp_assoc_both = sum(both$resp_assoc_IMvigor210 & both$resp_assoc_GSE176307),
    n_resp_assoc_any = sum(both$resp_assoc_IMvigor210 | both$resp_assoc_GSE176307),
    n_better_teff_any = sum(both$better_teff_IMvigor210 | both$better_teff_GSE176307),
    H3_supported = sum(both$resp_assoc_IMvigor210 & both$resp_assoc_GSE176307) == 0 & sum(both$better_teff_IMvigor210 | both$better_teff_GSE176307) == 0,
    n_one_independent = nrow(one),
    n_one_resp_assoc = sum((one$independence_IMvigor210 == "independent" & one$resp_assoc_IMvigor210) | (one$independence_GSE176307 == "independent" & one$resp_assoc_GSE176307)))
}
summ <- rbindlist(summ)
fwrite(summ, sprintf("results/step5_summary_%s.csv", date))

options(width = 220)
cat("\n=== T-effector benchmark ===\n"); print(bm, digits = 3)
cat("\n=== H3 summary ===\n"); print(summ)
cat("\n=== per cohort (main set, zscore / center) ===\n")
cat("
=== signatures containing tGE8 genes ===
"); print(unique(res[n_teff_genes > 0, .(signature_id, n_teff_genes, teff_genes_in_sig)]))
cat("
=== empirical AUC needed for lower CI > 0.5 (main, zscore) ===
")
print(res[main == TRUE & variant == "zscore", .(min_auc_assoc = min(auc[resp_assoc]), max_auc_not_assoc = max(auc[!resp_assoc]),
                                                med_dauc_ci_width = round(median(dauc_hi - dauc_lo), 3), max_dauc_hi = round(max(dauc_hi), 3)), by = cohort])
cat("
=== IMvigor210 used-before vs independent (zscore, complete+approx, dedup): Fisher, post hoc ===
")
fx <- res[variant == "zscore" & cohort == "IMvigor210" & signature_id != DUP_DROP & tier %in% c("complete", "approx")]
fx[, used := independence != "independent"]; tb <- table(fx$used, fx$resp_assoc); print(tb); print(fisher.test(tb)$p.value)
cat("
=== sensitivity: complete + approx (BH within) ===
")
print(res[sens_approx == TRUE, .(n = .N, med_auc = round(median(auc), 3), n_resp_assoc = sum(resp_assoc), n_bh05 = sum(auc_p_bh_incl_approx < 0.05),
                                n_better_teff = sum(better_teff), n_os_sig = sum(os_sig, na.rm = TRUE)), by = .(variant, cohort)])
cat("
=== main set ===
")
print(res[main == TRUE, .(n = .N, n_os_sig_below1 = sum(os_hr_hi < 1, na.rm = TRUE), med_auc = round(median(auc), 3), n_resp_assoc = sum(resp_assoc), n_bh05 = sum(auc_p_bh < 0.05), n_reverse = sum(reverse),
                          n_better_teff = sum(better_teff), n_worse_teff = sum(dauc_hi < 0), med_dauc = round(median(dauc_vs_teff), 3),
                          n_os_sig = sum(os_sig, na.rm = TRUE), med_os_hr = round(median(os_hr, na.rm = TRUE), 3)), by = .(variant, cohort)])
cat("\n=== all-inclusive (incl. validated) ===\n")
print(res[signature_id != DUP_DROP & tier %in% c("complete", "approx"), .(n = .N, med_auc = round(median(auc), 3), n_resp_assoc = sum(resp_assoc), n_better_teff = sum(better_teff)), by = .(variant, cohort, independence)])
cat("\n=== response-associated or better than Teff (zscore, main) ===\n")
print(res[main == TRUE & variant == "zscore" & (resp_assoc | better_teff | reverse), .(cohort, signature_id, tier, n_teff_genes, auc = round(auc, 3), auc_lo = round(auc_lo, 3), auc_hi = round(auc_hi, 3),
      bh = round(auc_p_bh, 3), dauc = round(dauc_vs_teff, 3), dauc_lo = round(dauc_lo, 3), cor_teff = round(cor_teff, 2), os_hr = round(os_hr, 2), os_hr_lo = round(os_hr_lo, 2))])
cat("\n=== OS HR significant (zscore, main) ===\n")
print(res[main == TRUE & variant == "zscore" & os_sig == TRUE, .(cohort, signature_id, os_hr = round(os_hr, 2), os_hr_lo = round(os_hr_lo, 2), os_uno_c = round(os_uno_c, 3), auc = round(auc, 3))])
cat("\n=== drug strata (GSE176307, zscore, independent) ===\n")
strata <- merge(strata, unique(res[, .(signature_id, tier)]), by = "signature_id")
print(strata[independence == "independent" & signature_id != DUP_DROP & tier == "complete", .(n = n[1], responders = responders[1], teff_auc = round(teff_auc[1], 3), n_sig = .N, med_auc = round(median(auc), 3), n_lo_gt_05 = sum(auc_lo > 0.5), n_hi_lt_05 = sum(auc_hi < 0.5)), by = drug])
cat("
=== Step 4 candidates ===
")
print(res[signature_id %in% c("Chen_2024_39160525", "Zhou_2024_38848880"), .(signature_id, variant, cohort, independence, auc = round(auc, 3), auc_lo = round(auc_lo, 3), auc_hi = round(auc_hi, 3), os_hr = round(os_hr, 2), os_hr_lo = round(os_hr_lo, 2), os_hr_hi = round(os_hr_hi, 2))])
logm("saved")
