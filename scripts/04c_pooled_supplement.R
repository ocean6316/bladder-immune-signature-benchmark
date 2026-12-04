# 04c_pooled_supplement.R — Step 4b 補充（依獨立審查意見，2026-09-29）
# 1. 多重性：pooled 經驗 p（對 pooled 空分布）與 Wald p，各以「同一計分版本 × 層」跨 signature 做 BH（設計第七節）。
# 2. EPV 敏感度：設計規定 EPV < 10 的世代只校正一個變項（分期）。04b 的 pooled 模型各世代放年齡、性別、分期三個世代特定係數，
#    GSE32894（25 事件 / 3 = 8.3）未套用此規則；這裡只重算觀察值，GSE32894 只放分期（T2plus），其餘不變。
# 3. pooled 空分布中 Cox 不收斂造成的極端值：統計 |log HR| > 3 的隨機組筆數（未排除，屬保守方向）。
# 4. 候選清單特徵：是否含 GSE48075、TCGA Uno C（Step 2a）、抽取狀態（圖上讀值）。
# 輸入：results/step4b_pooled_cox_<date>.csv、step4b_pooled_null_<date>.rds、scores、cohorts
# 輸出：results/step4b_pooled_cox_bh_<date>.csv、step4b_epv_sensitivity_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"
source("scripts/lib_step2.R")
pc <- fread(sprintf("results/step4b_pooled_cox_%s.csv", date))
R <- readRDS(sprintf("results/step4b_pooled_null_%s.rds", date))

## 1. BH
pc[, bh_emp := p.adjust(null_emp_p, "BH"), by = .(variant, layer)][, bh_wald := p.adjust(p, "BH"), by = .(variant, layer)]
pc[, expected_beats_null95 := .N * 0.05, by = .(variant, layer)]

## 3. 空分布極端值
ext <- rbindlist(lapply(R, function(r) data.table(signature_id = r$signature_id, variant = r$variant, layer = r$layer, n_extreme = sum(abs(r$null_loghr) > 3, na.rm = TRUE))))
pc <- merge(pc, ext, by = c("signature_id", "variant", "layer"))

## 4. 候選特徵
fid <- fread(sprintf("results/fidelity_check_%s.csv", date))
idx <- fread("signatures/signature_index.csv")[, .(signature_id, extraction_status)]
tc <- if ("variant" %in% names(fid)) fid[variant == "zscore"] else fid
tccol <- intersect(c("tcga_uno_c", "uno_c", "tcga_unoC"), names(tc))[1]
pc <- merge(pc, idx, by = "signature_id", all.x = TRUE)
pc <- merge(pc, tc[, .(signature_id, tcga_uno_c = get(tccol))], by = "signature_id", all.x = TRUE)
pc[, has_GSE48075 := grepl("GSE48075", cohorts)]
setorder(pc, variant, layer, -hr_lo)
fwrite(pc, sprintf("results/step4b_pooled_cox_bh_%s.csv", date))

## 2. EPV 敏感度（觀察值）
co <- readRDS("data/processed/cohorts_norm_v3.rds")
SC <- list(zscore = readRDS(sprintf("results/scores_%s.rds", date)), center = readRDS(sprintf("results/scores_%s_center.rds", date)))
stage_bin <- c(GSE31684 = "stage34", GSE48075 = "stage34", GSE32894 = "T2plus", GSE13507_all = "T2plus", UROMOL = "T1")
CD <- lapply(setNames(names(stage_bin), names(stage_bin)), function(cn) { g <- get_cohort(cn, co); X <- g$def$covs(g$cl)
  list(src = g$def$src, t = g$t, e = g$e, samples = g$cl$sample,
       Xc = data.frame(age = X$age, sex = if ("sex" %in% names(X)) as.numeric(factor(X$sex)) - 1 else NA_real_, stage = X[[stage_bin[cn]]])) })
strat_cox_epv <- function(dl) {
  d <- rbindlist(lapply(names(dl), function(cn) { x <- dl[[cn]]; data.table(t = x$t, e = x$e, z = x$z, cohort = cn, age = x$Xc$age, sex = x$Xc$sex, stage = x$Xc$stage) }))
  covs <- c()
  for (cn in names(dl)) {
    vs <- c("age", "sex", "stage")
    vs <- vs[sapply(vs, function(v) { vv <- d[cohort == cn, get(v)]; !all(is.na(vv)) && length(unique(na.omit(vv))) > 1 })]
    if (sum(d[cohort == cn, e]) / length(vs) < 10) vs <- intersect(vs, "stage")
    for (v in vs) { nm <- paste(v, cn, sep = "_"); d[, (nm) := fifelse(cohort == cn, get(v), 0)]; covs <- c(covs, nm) }
  }
  d <- d[complete.cases(d[, c("t", "e", "z", covs), with = FALSE])]
  fit <- coxph(as.formula(paste("Surv(t, e) ~ z +", paste(c(covs, "strata(cohort)"), collapse = " + "))), data = d)
  s <- summary(fit)$conf.int["z", ]; c(hr = s[[1]], lo = s[[3]], hi = s[[4]])
}
epv <- rbindlist(lapply(seq_len(nrow(pc)), function(i) {
  r <- pc[i]; if (r$layer == "NMIBC_UROMOL") return(NULL)
  cs <- strsplit(r$cohorts, ";")[[1]]; if (!"GSE32894" %in% cs) return(NULL)
  dl <- lapply(setNames(cs, cs), function(cn) { c0 <- CD[[cn]]; s <- SC[[r$variant]][[r$signature_id]][[c0$src]]
    sco <- s$score[match(c0$samples, s$sample)]; ok <- !is.na(sco)
    list(t = c0$t[ok], e = c0$e[ok], z = as.numeric(scale(sco[ok])), Xc = c0$Xc[ok, , drop = FALSE]) })
  h <- strat_cox_epv(dl)
  data.table(signature_id = r$signature_id, variant = r$variant, layer = r$layer, cohorts = r$cohorts, hr_main = r$hr, hr_lo_main = r$hr_lo,
             hr_epv = h[["hr"]], hr_lo_epv = h[["lo"]], hr_hi_epv = h[["hi"]], sig_main = r$sig_pos, sig_epv = h[["lo"]] > 1)
}))
fwrite(epv, sprintf("results/step4b_epv_sensitivity_%s.csv", date))

options(width = 220)
cat("\n=== BH (primary layer) ===\n")
print(pc[layer == "primary", .(n = .N, beats_null95 = sum(beats_null95), expected = expected_beats_null95[1], both = sum(sig_pos & beats_null95),
                               bh_emp_05 = sum(bh_emp < 0.05), bh_wald_05 = sum(bh_wald < 0.05),
                               bh_emp_sigs = paste(signature_id[bh_emp < 0.05], collapse = ";"), bh_wald_sigs = paste(signature_id[bh_wald < 0.05], collapse = ";")), by = variant])
cat("\n=== 7 candidates (zscore primary, sig_pos & beats_null95) ===\n")
print(pc[variant == "zscore" & layer == "primary" & sig_pos & beats_null95, .(signature_id, k, cohorts, hr = round(hr, 2), hr_lo = round(hr_lo, 2),
      bh_emp = round(bh_emp, 3), bh_wald = round(bh_wald, 4), has_GSE48075, tcga_uno_c = round(tcga_uno_c, 3), extraction_status, n_extreme)])
cat("\n=== extreme null log HR (|.|>3) per task: max / total ===\n"); print(pc[, .(max = max(n_extreme), total = sum(n_extreme)), by = variant])
cat("\n=== EPV sensitivity (layers containing GSE32894) ===\n")
print(epv[, .(n = .N, sig_main = sum(sig_main), sig_epv = sum(sig_epv), changed = sum(sig_main != sig_epv), max_abs_dlogHR = round(max(abs(log(hr_epv) - log(hr_main))), 3)), by = .(variant, layer)])
print(epv[sig_main != sig_epv | signature_id %in% c("Chen_2024_39160525", "Zhang_2022_36421685", "Luo_2020_33048468", "Deng_2022_36685901")][order(variant, layer)], digits = 3)
