# 06_increment.R — Step 6 增量價值（設計 v2.1 Step 6）
# 每個 signature × 範圍一致獨立世代（eligible_main，完整係數，去重複）：
#   模型 0（主，依 Step 6 條文「MIBC：pT/pN 或 stage；NMIBC：T、grade、EORTC」，只含疾病變項，EPV 皆 ≥ 10）：
#            GSE31684 stage I–IV（3 df，65 事件）；GSE48075 stage II–IV（2 df，45 事件）；
#            混合世代條文未列，比照 NMIBC 去掉 EORTC：GSE32894 T2+ 與 G3（2 df，25 事件）、GSE13507 T1、T2+ 與 high（3 df，32 事件）；
#            UROMOL T1 與 high grade 與 EORTC 高風險（3 df，31 事件）。
#   模型 0（敏感度 step6_spec_age，只 OS 世代）：條文基線加年齡（GSE31684 另加性別）。
#   模型 0（敏感度 step2_set）：Step 2 的世代共變項與 EPV 規則（EPV < 10 只留分期），即 step2_cohort_benchmarks 的 clinical_baseline_uno_c 所用模型。
#   模型 1 = 模型 0 + score（世代內標準化）。兩模型在同一 complete-case 樣本上配適。
#   報告 ΔUno C（模型 1 線性預測值的 Uno C − 模型 0）、LRT p（BH：每世代 × 計分版本一個 family）。
#   判定「有增量」：ΔC ≥ 0.02 且 BH p < 0.05；同時報告連續值。
#   相對 T-effector：ΔC_teff = C(模型 0 + tGE8) − C(模型 0)；報告 ΔC_sig − ΔC_teff；並標記 signature 是否含 tGE8 基因。
# 次要：UROMOL（NMIBC transportability，旗標 independent 者）同規則。TCGA 不納入。
# ΔC 為樣本內（apparent）估計；score 的內部權重固定，只多估一個尺度係數。
# 用法：Rscript 06_increment.R <date>
# 輸出：results/step6_increment_<date>.csv、step6_teff_increment_<date>.csv、step6_summary_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"
logm <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
source("scripts/lib_step2.R")
DUP_DROP <- "Jiang_2020_32884943"
teff_genes <- c("CD8A", "GZMA", "GZMB", "IFNG", "CXCL9", "CXCL10", "PRF1", "TBX21")

co <- readRDS("data/processed/cohorts_norm_v3.rds")
perf <- fread(sprintf("results/step2_performance_%s.csv", date), colClasses = list(character = "pmid"))[signature_id != DUP_DROP]
SC <- list(zscore = readRDS(sprintf("results/scores_%s.rds", date)), center = readRDS(sprintf("results/scores_%s_center.rds", date)))
bm2 <- fread(sprintf("results/step2_cohort_benchmarks_%s.csv", date))

base_X <- function(X, e, single) {   # 與 lib_step2::base_c 相同的共變項選擇
  X <- X[, sapply(X, function(v) length(unique(na.omit(v))) > 1), drop = FALSE]
  if (sum(e) / ncol(X) < 10 && single %in% names(X)) X <- X[, single, drop = FALSE]
  X
}
incr <- function(t, e, X, z) {
  d <- data.frame(t = t, e = e, z = z, X); d <- d[complete.cases(d), ]
  f0 <- coxph(Surv(t, e) ~ . - z, data = d); f1 <- coxph(Surv(t, e) ~ ., data = d)
  c0 <- uno_c(d$t, d$e, predict(f0, type = "lp")); c1 <- uno_c(d$t, d$e, predict(f1, type = "lp"))
  lrt <- 2 * (f1$loglik[2] - f0$loglik[2])
  c(c0 = c0, c1 = c1, dC = c1 - c0, lrt = lrt, p = pchisq(lrt, 1, lower.tail = FALSE), n = nrow(d), events = sum(d$e), hr = unname(exp(coef(f1)["z"])))
}

spec_X <- list(
  GSE31684 = function(cl) data.frame(stage = factor(cl$stage)),
  GSE48075 = function(cl) data.frame(stage = factor(cl$stage)),
  GSE32894 = function(cl) data.frame(T2plus = as.numeric(mk_T3(cl$Tstage) == "T2plus"), G3 = as.numeric(cl$grade == "G3")),
  GSE13507_all = function(cl) { T3 <- mk_T3(cl$Tstage); data.frame(T1 = as.numeric(T3 == "T1"), T2plus = as.numeric(T3 == "T2plus"), high = as.numeric(cl$grade == "high")) },
  UROMOL = function(cl) data.frame(T1 = as.numeric(cl$Tstage == "T1"), high = as.numeric(cl$grade == "high grade"), EORTC = cl$EORTC))
cohorts <- c("GSE31684", "GSE48075", "GSE32894", "GSE13507_all", "UROMOL")
BASES <- c("step6_spec", "step6_spec_age", "step2_set")
age_X <- list(GSE31684 = function(cl) data.frame(stage = factor(cl$stage), age = cl$age, sex = cl$sex),
              GSE48075 = function(cl) data.frame(stage = factor(cl$stage), age = cl$age))
G <- list(); te_inc <- list()
for (cn in cohorts) {
  g <- get_cohort(cn, co)
  ex <- co[[g$def$src]]$expr; te <- colMeans(t(scale(t(as.matrix(ex[teff_genes, ])))))[g$cl$sample]
  Xs <- list(step6_spec = spec_X[[cn]](g$cl), step2_set = base_X(g$def$covs(g$cl), g$e, g$def$single))
  if (cn %in% names(age_X)) Xs$step6_spec_age <- age_X[[cn]](g$cl)
  G[[cn]] <- list(g = g, X = Xs, te = te)
  # 基線各類別事件數（稀疏類別揭露）
  for (v in names(Xs$step6_spec)) { x <- Xs$step6_spec[[v]]; tb <- tapply(g$e, x, sum); logm(cn, "step6_spec events by", v, ":", paste(names(tb), tb, collapse = " ")) }
  for (b in names(Xs)) {
    ti <- incr(g$t, g$e, Xs[[b]], as.numeric(scale(te)))
    te_inc[[length(te_inc) + 1]] <- data.table(cohort = cn, base = b, baseline = paste(names(Xs[[b]]), collapse = "+"), n = ti[["n"]], events = ti[["events"]], c0 = ti[["c0"]], c1_teff = ti[["c1"]],
                               dC_teff = ti[["dC"]], lrt_p_teff = ti[["p"]], step2_baseline_c = bm2[cohort == cn, clinical_baseline_uno_c])
    logm(cn, b, "baseline", paste(names(Xs[[b]]), collapse = "+"), "| n", ti[["n"]], "| C0", round(ti[["c0"]], 3), "(Step 2:", round(bm2[cohort == cn, clinical_baseline_uno_c], 3), ") | dC Teff", round(ti[["dC"]], 3))
  }
}
te_inc <- rbindlist(te_inc)

tg <- rbindlist(lapply(unique(perf$signature_id), function(sid) { pm <- sub(".*_", "", sid)
  f <- list.files("signatures", pattern = paste0("^", pm, "_.*\\.csv$"), full.names = TRUE)[1]
  g <- fread(f, encoding = "UTF-8", colClasses = "character"); gg <- unique(c(g$gene_symbol, if ("gene_symbol_2" %in% names(g)) g$gene_symbol_2))
  data.table(signature_id = sid, n_teff_genes = sum(teff_genes %in% gg)) }))

rows <- perf[tier == "complete" & ((eligible_main == TRUE) | (cohort == "UROMOL" & independence == "independent"))]
rows[, layer_role := fifelse(eligible_main == TRUE, "primary", "NMIBC_transportability")]
res <- rbindlist(lapply(seq_len(nrow(rows)), function(i) {
  r <- rows[i]; gg <- G[[r$cohort]]; g <- gg$g
  s <- SC[[r$variant]][[r$signature_id]][[g$def$src]]; sco <- s$score[match(g$cl$sample, s$sample)]; ok <- !is.na(sco)
  rbindlist(lapply(intersect(BASES, names(gg$X)), function(b) { v <- incr(g$t[ok], g$e[ok], gg$X[[b]][ok, , drop = FALSE], as.numeric(scale(sco[ok])))
    data.table(signature_id = r$signature_id, variant = r$variant, cohort = r$cohort, base = b, layer_role = r$layer_role, scope_claim = r$scope_claim,
               n = v[["n"]], events = v[["events"]], c0 = v[["c0"]], c1 = v[["c1"]], dC = v[["dC"]], lrt_p = v[["p"]], hr_model1 = v[["hr"]]) }))
}))
res <- merge(res, te_inc[, .(cohort, base, baseline, dC_teff)], by = c("cohort", "base"))
res[, dC_vs_teff := dC - dC_teff]
res[, lrt_p_bh := p.adjust(lrt_p, "BH"), by = .(cohort, variant, base, layer_role)]
res[, increment := dC >= 0.02 & lrt_p_bh < 0.05][, hr_direction_ok := hr_model1 > 1]
res <- merge(res, tg, by = "signature_id")
setorder(res, base, variant, layer_role, cohort, -dC)
fwrite(res, sprintf("results/step6_increment_%s.csv", date))
fwrite(te_inc, sprintf("results/step6_teff_increment_%s.csv", date))

sg <- res[layer_role == "primary", .(n_cohorts = .N, n_increment = sum(increment), n_dC_ge_002 = sum(dC >= 0.02)), by = .(base, variant, signature_id)]
summ <- rbind(
  res[, .(level = "combo", n = .N, n_increment = sum(increment), n_dC_ge_002 = sum(dC >= 0.02), n_bh05 = sum(lrt_p_bh < 0.05), n_raw05 = sum(lrt_p < 0.05),
          med_dC = median(dC), n_beat_teff = sum(dC_vs_teff > 0)), by = .(base, variant, layer_role, cohort)],
  sg[, .(level = "signature", layer_role = "primary", cohort = "all_eligible", n = .N, n_increment_all = sum(n_increment == n_cohorts), n_increment_any = sum(n_increment > 0)), by = .(base, variant)], fill = TRUE)
fwrite(summ, sprintf("results/step6_summary_%s.csv", date))

options(width = 220)
cat("\n=== T-effector increment ===\n"); print(te_inc, digits = 3)
cat("\n=== summary (combo level; signature level: n_increment = increment in all eligible cohorts, n_dC_ge_002 col = increment in >= 1) ===\n"); print(summ, digits = 3)
cat("\n=== combos with increment ===\n")
print(res[increment == TRUE & base == "step6_spec", .(variant, layer_role, cohort, signature_id, c0 = round(c0, 3), c1 = round(c1, 3), dC = round(dC, 3), bh = signif(lrt_p_bh, 2), dC_vs_teff = round(dC_vs_teff, 3), n_teff_genes)])
cat("\n=== direction among increments and dC >= 0.02 (step6_spec) ===\n")
print(res[base == "step6_spec", .(n_dC_ge_002 = sum(dC >= 0.02), n_dC_ge_002_hr_lt1 = sum(dC >= 0.02 & !hr_direction_ok), n_increment = sum(increment), n_increment_hr_lt1 = sum(increment & !hr_direction_ok),
                                   n_dC_neg = sum(dC < 0), sd_dC = round(sd(dC), 3)), by = .(variant, layer_role, cohort)])
cat("\n=== step6_spec_age (OS cohorts) ===\n")
print(res[base == "step6_spec_age", .(n = .N, n_increment = sum(increment), med_dC = round(median(dC), 3), incr = paste(signature_id[increment], collapse = ";")), by = .(variant, cohort)])
cat("\n=== signatures with increment in any eligible cohort, by base/variant ===\n")
print(res[layer_role == "primary", .(n_cohorts = .N, n_inc = sum(increment)), by = .(base, variant, signature_id)][n_inc > 0, .(base, variant, signature_id, n_cohorts, n_inc)])
cat("\n=== tGE8-containing signatures with increment ===\n"); print(res[increment == TRUE & n_teff_genes > 0, .(base, variant, cohort, signature_id, n_teff_genes)])
cat("\n=== Step 4 candidates ===\n")
print(res[signature_id %in% c("Chen_2024_39160525", "Zhou_2024_38848880"), .(base, variant, cohort, layer_role, c0 = round(c0, 3), c1 = round(c1, 3), dC = round(dC, 3), p = signif(lrt_p, 2), bh = signif(lrt_p_bh, 2), dC_vs_teff = round(dC_vs_teff, 3))])
logm("saved")
