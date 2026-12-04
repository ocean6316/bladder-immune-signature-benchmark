# 10_gse87304.R — Step 10 GSE87304 探索（設計 v2.1 Step 10）
# GSE87304（Seiler 2017，MIBC、新輔助化療前 TURBT，n = 305）沒有可用存活資料，只作探索：
#   1. 分數依分子分型（GSC：Basal、Claudin Low、Infiltrated Luminal、Luminal）比較：Kruskal-Wallis，效果量 epsilon²；
#   2. 分數依臨床 T 分期（cT2、cT3、cT4；T2a 併 T2、T3b 併 T3；T1 1 例與缺值 4 例排除）趨勢：Jonckheere-Terpstra（clinfun，雙尾，
#      漸近常態 p；第一版用 2,000 次置換，p 解析度不足以通過 54 個檢定的 BH，依獨立審查改為漸近），另報 Spearman rho 與其 p 作交叉驗證。
#   3. 描述（非預先指定）：各 signature 與 T-effector 的逐人 Spearman 相關。
# 對象：完整係數層、去重複（主）；近似計分層為敏感度；z-score 版（主）與 center 版。所有 signature 原文都未用過 GSE87304。
# 參考指標：T-effector（tGE8）、meta-PCNA 增殖指數、Step 9 consensus score（36 核心基因）。
# 多重性：每個檢定 × 計分版本，以主要集合的 signature 為 family 做 BH。
# 用法：Rscript 10_gse87304.R <date>
# 輸出：results/step10_gse87304_<date>.csv、step10_gse87304_reference_<date>.csv、step10_subtype_medians_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(clinfun) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"
DUP_DROP <- "Jiang_2020_32884943"; D3 <- "20260929"
co <- readRDS("data/processed/cohorts_norm_v3.rds")
cl <- as.data.table(co$GSE87304$clin); ex <- co$GSE87304$expr
cl[, cT := fifelse(grepl("^T2", Tstage), "cT2", fifelse(grepl("^T3", Tstage), "cT3", fifelse(grepl("^T4", Tstage), "cT4", NA_character_)))]
cl[, cT_ord := match(cT, c("cT2", "cT3", "cT4"))]
cl[, subtype := factor(subtype, levels = c("Luminal", "Infiltrated Luminal", "Basal", "Claudin Low"))]
scope <- fread(sprintf("results/signature_scope_%s.csv", D3))
SC <- list(zscore = readRDS(sprintf("results/scores_%s.rds", D3)), center = readRDS(sprintf("results/scores_%s_center.rds", D3)))

teff <- c("CD8A", "GZMA", "GZMB", "IFNG", "CXCL9", "CXCL10", "PRF1", "TBX21")
TE <- colMeans(t(scale(t(as.matrix(ex[intersect(teff, rownames(ex)), cl$sample])))))
test_one <- function(s) {
  k <- kruskal.test(s ~ cl$subtype); H <- unname(k$statistic); n <- sum(!is.na(s)); eps2 <- H / ((n^2 - 1) / (n + 1))
  ok <- !is.na(cl$cT_ord) & !is.na(s)
  jt <- suppressWarnings(jonckheere.test(s[ok], cl$cT_ord[ok], alternative = "two.sided"))
  sp <- suppressWarnings(cor.test(s[ok], cl$cT_ord[ok], method = "spearman", exact = FALSE))
  med <- tapply(s, cl$subtype, median)
  data.table(n = n, kw_H = H, kw_p = k$p.value, epsilon2 = eps2, highest_subtype = names(which.max(med)), lowest_subtype = names(which.min(med)),
             n_cT = sum(ok), jt_stat = unname(jt$statistic), jt_p = jt$p.value, rho_cT = unname(sp$estimate), rho_cT_p = sp$p.value,
             rho_teff = cor(s, TE, method = "spearman", use = "complete.obs"))
}
res <- list(); meds <- list()
for (variant in names(SC)) for (sid in names(SC[[variant]])) {
  sp <- scope[signature_id == sid]; if (!nrow(sp) || !sp$tier %in% c("complete", "approx")) next
  s0 <- SC[[variant]][[sid]]$GSE87304; if (is.null(s0)) next
  s <- s0$score[match(cl$sample, s0$sample)]
  res[[length(res) + 1]] <- cbind(data.table(signature_id = sid, variant = variant, tier = sp$tier, dup_dropped = sid == DUP_DROP), test_one(s))
  if (variant == "zscore") meds[[length(meds) + 1]] <- data.table(signature_id = sid, subtype = levels(cl$subtype), median_z = as.numeric(tapply(as.numeric(scale(s)), cl$subtype, median)))
}
res <- rbindlist(res); meds <- rbindlist(meds)
res[, main := tier == "complete" & !dup_dropped]
res[main == TRUE, `:=`(kw_p_bh = p.adjust(kw_p, "BH"), jt_p_bh = p.adjust(jt_p, "BH"), rho_cT_p_bh = p.adjust(rho_cT_p, "BH")), by = variant]
setorder(res, variant, kw_p)
fwrite(res, sprintf("results/step10_gse87304_%s.csv", date)); fwrite(meds, sprintf("results/step10_subtype_medians_%s.csv", date))

## 參考指標
zs <- function(g) { g <- intersect(g, rownames(ex)); t(scale(t(as.matrix(ex[g, cl$sample, drop = FALSE])))) }
mpg <- fread(sprintf("results/metapcna_genes_mapped_%s.csv", D3))$symbol
cg <- fread("results/step9_core_genes_20261003.csv")[n_sig >= 3 & in_universe == TRUE & direction != "mixed"]
w <- setNames(ifelse(cg$direction == "risk", 1, -1), cg$gene); zc <- zs(names(w))
ref <- list(T_effector = colMeans(zs(teff)), meta_PCNA = apply(zs(mpg), 2, median), consensus_36 = colSums(zc * w[rownames(zc)]) / nrow(zc))
refres <- rbindlist(lapply(names(ref), function(n) cbind(data.table(reference = n), test_one(as.numeric(ref[[n]])))))
fwrite(refres, sprintf("results/step10_gse87304_reference_%s.csv", date))

options(width = 220)
cat("cT groups:"); print(table(cl$cT, useNA = "a")); cat("subtypes:"); print(table(cl$subtype))
cat("\n=== reference indices ===\n"); print(refres, digits = 3)
cat("\n=== main set summary ===\n")
print(res[main == TRUE, .(n_sig = .N, kw_bh05 = sum(kw_p_bh < 0.05), median_eps2 = median(epsilon2), max_eps2 = max(epsilon2),
                          jt_bh05 = sum(jt_p_bh < 0.05), jt_bh05_pos = sum(jt_p_bh < 0.05 & rho_cT > 0), jt_bh05_neg = sum(jt_p_bh < 0.05 & rho_cT < 0),
                          median_rho_cT = median(rho_cT), jt_raw05 = sum(jt_p < 0.05), spearman_bh05 = sum(rho_cT_p_bh < 0.05), min_jt_bh = min(jt_p_bh),
                          med_rho_teff = median(rho_teff), n_abs_rho_teff_lt01 = sum(abs(rho_teff) < 0.1), n_rho_teff_gt03 = sum(rho_teff > 0.3), n_rho_teff_lt_m03 = sum(rho_teff < -0.3)), by = variant])
cat("\nhighest-median subtype among KW BH<0.05 (zscore):\n"); print(res[main == TRUE & variant == "zscore" & kw_p_bh < 0.05, table(highest_subtype)])
cat("lowest-median subtype among KW BH<0.05 (zscore):\n"); print(res[main == TRUE & variant == "zscore" & kw_p_bh < 0.05, table(lowest_subtype)])
cat("\n=== top 10 by epsilon2 (zscore, main) ===\n"); print(res[main == TRUE & variant == "zscore"][order(-epsilon2)][1:10, .(signature_id, epsilon2 = round(epsilon2, 3), kw_p_bh = signif(kw_p_bh, 2), highest_subtype, lowest_subtype, rho_cT = round(rho_cT, 3), jt_p_bh = signif(jt_p_bh, 2))])
cat("\n=== cT trend: smallest BH (both variants, main) ===\n"); print(res[main == TRUE][order(jt_p)][, head(.SD, 4), by = variant][, .(variant, signature_id, rho_cT = round(rho_cT, 3), jt_p = signif(jt_p, 2), jt_p_bh = signif(jt_p_bh, 2), rho_cT_p_bh = signif(rho_cT_p_bh, 2))])
cat("\nnon-Claudin-Low highest among KW BH<0.05 (zscore):\n"); print(res[main == TRUE & variant == "zscore" & kw_p_bh < 0.05 & highest_subtype != "Claudin Low", .(signature_id, highest_subtype, lowest_subtype, epsilon2 = round(epsilon2, 3))])
cat("\n=== Step 4 candidates ===\n"); print(res[signature_id %in% c("Chen_2024_39160525", "Zhou_2024_38848880") & variant == "zscore", .(signature_id, epsilon2, kw_p_bh, highest_subtype, lowest_subtype, rho_cT, jt_p_bh)], digits = 3)
cat("\n=== approx tier (sensitivity, zscore) ===\n"); print(res[tier == "approx" & variant == "zscore", .(signature_id, epsilon2 = round(epsilon2, 3), kw_p = signif(kw_p, 2), rho_cT = round(rho_cT, 3), jt_p = signif(jt_p, 2))])
