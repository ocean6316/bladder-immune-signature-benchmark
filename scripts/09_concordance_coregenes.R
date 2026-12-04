# 09_concordance_coregenes.R — Step 9 一致性與核心基因（設計 v2.1 Step 9，探索性）
# 對象：可評估 signature（完整係數 + 近似計分），去重複（排除 Jiang_2020_32884943）；z-score 版。
# A. 一致性：各世代（GSE31684、GSE48075、GSE32894、GSE13507_all、UROMOL；Step 2 分析樣本）分數兩兩 Spearman 與中位分組 kappa；
#    對照：Step 3 主要空分布（N2；基因集 N1）隨機組之間的相關（signature s 的第 i 組對 signature t 的第 i+500 組，避免同 k 共用基因 ID），
#    得每對的空分布與經驗 p；「頂尖」= MIBC 層 pooled Uno C（step4b_meta_logitC，MIBC 層，依 C 再依 C 下限排序）前 10 名。
#    描述性附加（非預先指定）：各 signature 與 T-effector（tGE8）、meta-PCNA 指數的 Spearman。
# B. 核心基因：各基因出現在幾個 signature（基因對兩基因都算；基因集算其基因）；≥ 3 為主，≥ 2、≥ 5 為敏感度。
#    背景為所有 signature 起始基因池的聯集（抽樣池內基因）；「出現機會」：假設每個 signature 自其起始池隨機抽 k_s 個基因，
#    基因 g 的期望出現次數 = Σ_s [g ∈ pool_s] k_s / |pool_s|；觀察 / 期望為標準化頻率；Poisson-binomial 上尾 p，BH（出現 ≥ 1 的基因）。
#    起始池沿用 N3 對照表；N3 不適用者（基因對、基因集）依 gene_source_set 指定（見下方 extra_pool）。
#    方向：risk +1、protective −1；基因對 I(a > b) 的係數為正時 a 記 risk、b 記 protective；NR 不投票。
# C. consensus score：核心基因（≥ 3、在抽樣池內、方向多數一致者）等權重（risk +1、protective −1），世代內 z-score 平均；
#    跑 Step 2 到 4：Uno C（bootstrap 1000）、Harrell C、校正 HR、N1 空分布 1000 組（同 k、等權重隨機正負號）、Step 4 三條件判定
#    （範圍視為全 BLCA：MIBC + 混合層；UROMOL 為 transportability）。consensus 的基因來自原文 signature，其中多篇原文用過 GSE13507、GSE32894，
#    世代獨立性無法嚴格成立，結果只作描述。
# 全部描述性，不做機制推論，不宣稱新 signature。
# 用法：Rscript 09_concordance_coregenes.R <date>
# 輸出：results/step9_pair_concordance_<date>.csv、step9_concordance_summary_<date>.csv、step9_sig_axes_<date>.csv、
#       step9_core_genes_<date>.csv、step9_gene_overlap_<date>.csv、step9_consensus_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"
logm <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
source("scripts/lib_step2.R"); source("scripts/lib_step3.R")
DUP_DROP <- "Jiang_2020_32884943"; D3 <- "20260929"
teff_genes <- c("CD8A", "GZMA", "GZMB", "IFNG", "CXCL9", "CXCL10", "PRF1", "TBX21")

co <- readRDS("data/processed/cohorts_norm_v3.rds")
nd <- readRDS(sprintf("results/random_null_distributions_%s.rds", D3))
SETS <- nd$sets; UNI <- nd$uni_weights; info <- nd$info; U <- nd$meta$universe; NSET <- nd$meta$NSET
SC <- readRDS(sprintf("results/scores_%s.rds", D3))
slog <- fread(sprintf("results/scoring_log_%s.csv", D3))
scope <- fread(sprintf("results/signature_scope_%s.csv", D3))
sigs <- setdiff(intersect(names(info), scope[tier %in% c("complete", "approx"), signature_id]), DUP_DROP)
logm("signatures:", length(sigs))

## 頂尖 10
ma <- fread(sprintf("results/step4b_meta_logitC_%s.csv", D3))[layer == "MIBC"][order(-C, -C_lo)]
top10 <- head(ma$signature_id, 10); logm("top10:", paste(top10, collapse = ", "))

## A. 一致性
cohorts <- c("GSE31684", "GSE48075", "GSE32894", "GSE13507_all", "UROMOL")
mpg <- fread(sprintf("results/metapcna_genes_mapped_%s.csv", D3))$symbol
zrank <- function(M) { R <- apply(M, 2, rank); R <- sweep(R, 2, colMeans(R)); sweep(R, 2, sqrt(colSums(R^2)), FUN = "/") }
pairs <- t(combn(sigs, 2)); shift <- ((seq_len(NSET) + NSET / 2 - 1) %% NSET) + 1
pair_res <- list(); axes <- list()
for (cn in cohorts) {
  c0 <- build_cohort_data(cn, co, U, need_full = TRUE)
  obs <- sapply(sigs, function(sid) { s <- SC[[sid]][[c0$src]]; if (is.null(s)) rep(NA_real_, length(c0$samples)) else s$score[match(c0$samples, s$sample)] })
  ex <- co[[c0$src]]$expr
  te <- colMeans(t(scale(t(as.matrix(ex[teff_genes, ])))))[c0$samples]
  mg <- intersect(mpg, rownames(ex)); mm <- as.matrix(ex[mg, ]); mm <- mm[apply(mm, 1, sd) > 0, ]
  pc <- apply((mm - rowMeans(mm)) / apply(mm, 1, sd), 2, median)[c0$samples]
  axes[[cn]] <- data.table(signature_id = sigs, cohort = cn, rho_teff = apply(obs, 2, function(v) if (all(is.na(v))) NA_real_ else cor(v, te, method = "spearman", use = "complete.obs")),
                           rho_metapcna = apply(obs, 2, function(v) if (all(is.na(v))) NA_real_ else cor(v, pc, method = "spearman", use = "complete.obs")))
  NZ <- list()
  for (sid in sigs) { if (all(is.na(obs[, sid]))) next
    inf <- info[[sid]]; m <- slog[signature_id == sid & cohort == c0$src, n_missing]
    S <- null_scores(inf, inf$primary, c0, "zscore", m); S[, apply(S, 2, sd) == 0] <- rnorm(nrow(S) * sum(apply(S, 2, sd) == 0))
    NZ[[sid]] <- zrank(S) }
  ok <- intersect(sigs, names(NZ))
  for (p in seq_len(nrow(pairs))) { a <- pairs[p, 1]; b <- pairs[p, 2]; if (!(a %in% ok && b %in% ok)) next
    r <- cor(obs[, a], obs[, b], method = "spearman")
    ka <- { ha <- obs[, a] > median(obs[, a]); hb <- obs[, b] > median(obs[, b]); po <- mean(ha == hb); pe <- mean(ha) * mean(hb) + mean(!ha) * mean(!hb); (po - pe) / (1 - pe) }
    nr <- colSums(NZ[[a]] * NZ[[b]][, shift])
    pair_res[[length(pair_res) + 1]] <- data.table(cohort = cn, sig_a = a, sig_b = b, rho = r, kappa_median = ka, null_mean = mean(nr), null_abs_p95 = quantile(abs(nr), .95),
                                                   emp_p_two_sided = (1 + sum(abs(nr) >= abs(r))) / (1 + NSET), both_top10 = a %in% top10 & b %in% top10)
  }
  logm("concordance", cn, "pairs", sum(sapply(pair_res, function(x) x$cohort == cn)))
  rm(NZ); invisible(gc())
}
pair_res <- rbindlist(pair_res); axes <- rbindlist(axes)
pair_res[, beyond_null := abs(rho) > null_abs_p95]
fwrite(pair_res, sprintf("results/step9_pair_concordance_%s.csv", date))
fwrite(axes, sprintf("results/step9_sig_axes_%s.csv", date))
summ <- rbind(pair_res[, .(set = "all_pairs", n_pairs = .N, median_rho = median(rho), q1_rho = quantile(rho, .25), q3_rho = quantile(rho, .75), median_abs_rho = median(abs(rho)),
                           median_kappa = median(kappa_median), prop_beyond_null = mean(beyond_null), prop_positive = mean(rho > 0), median_null_abs_p95 = median(null_abs_p95)), by = cohort],
              pair_res[both_top10 == TRUE, .(set = "top10_pairs", n_pairs = .N, median_rho = median(rho), q1_rho = quantile(rho, .25), q3_rho = quantile(rho, .75), median_abs_rho = median(abs(rho)),
                           median_kappa = median(kappa_median), prop_beyond_null = mean(beyond_null), prop_positive = mean(rho > 0), median_null_abs_p95 = median(null_abs_p95)), by = cohort])
fwrite(summ, sprintf("results/step9_concordance_summary_%s.csv", date))

## B. 核心基因
pool_map <- fread("signatures/n3_gene_pool_map_20260929.csv")
extra_pool <- c(Zhang_2021_33937319 = "IMMPORT", Fu_2021_34266411 = "IMMPORT", Xiong_2021_34354750 = "IMMPORT", Zheng_2021_34899849 = "IMMPORT",
                Zhou_2022_35280438 = "IMMPORT", Zhou_2023_37379131 = "GENOME", Zhou_2024_38848880 = "GENOME", Yi_2022_35223828 = "IMMPORT")
imm <- unique(unlist(lapply(strsplit(readLines("data/reference/ImmPort_all_gene_lists_20260929.gmt"), "\t"), function(x) x[-(1:2)])))
hall <- msigdbr::msigdbr(species = "Homo sapiens", collection = "H"); hall <- unique(hall$gene_symbol[hall$gs_name == "HALLMARK_INFLAMMATORY_RESPONSE"])
pools <- list(GENOME = U, IMMPORT = intersect(U, imm), HALLMARK_INFLAMMATORY_RESPONSE = intersect(U, hall))
gl <- rbindlist(lapply(sigs, function(sid) {
  pm <- sub(".*_", "", sid); f <- list.files("signatures", pattern = paste0("^", pm, "_.*\\.csv$"), full.names = TRUE)[1]
  g <- fread(f, encoding = "UTF-8", colClasses = "character"); g <- g[!is.na(gene_symbol) & gene_symbol != ""]
  cf <- suppressWarnings(as.numeric(g$coefficient)); dir <- ifelse(g$direction == "risk", 1, ifelse(g$direction == "protective", -1, NA))
  dir[is.na(dir) & !is.na(cf)] <- sign(cf[is.na(dir) & !is.na(cf)])
  if (info[[sid]]$type == "gene_pair") {
    s <- ifelse(is.na(cf), 1, sign(cf))
    out <- rbind(data.table(gene = g$gene_symbol, dir = s), data.table(gene = g$gene_symbol_2, dir = -s))
  } else out <- data.table(gene = g$gene_symbol, dir = dir)
  out <- out[!is.na(gene) & gene != ""][, .(dir = if (all(is.na(dir))) NA_real_ else sign(sum(dir, na.rm = TRUE))), by = gene]
  pl <- pool_map[signature_id == sid, n3_pool]; if (!pl %in% names(pools)) pl <- extra_pool[[sid]]
  out[, `:=`(signature_id = sid, pool = pl)]
}))
# 起始池擴充（2026-10-03）：現行版 ImmPort 不含部分舊版 ImmPort 基因（例如 AHNAK），以「現行版 ∪ 所有 ImmPort 起始 signature 實際用到的基因」近似舊版；
# 其他池加入該 signature 自身基因（其基因顯然在原始起始池內）。此擴充使偶然期望變大、偏保守。
pools$IMMPORT <- union(pools$IMMPORT, intersect(gl[pool == "IMMPORT", unique(gene)], U))
pool_of <- lapply(split(gl, by = "signature_id"), function(x) union(pools[[x$pool[1]]], intersect(x$gene, U)))
kpool <- gl[gene %in% U, .(k = .N), by = .(signature_id, pool)]; kpool[, psel := k / sapply(signature_id, function(sid) length(pool_of[[sid]]))]
cnt <- gl[, .(n_sig = .N, n_risk = sum(dir == 1, na.rm = TRUE), n_prot = sum(dir == -1, na.rm = TRUE), signatures = paste(signature_id, collapse = ";")), by = gene]
cnt[, in_universe := gene %in% U]
pb_tail <- function(p, x) { d <- 1; for (pp in p) d <- c(d * (1 - pp), 0) + c(0, d * pp); sum(d[(x + 1):length(d)]) }
cnt[in_universe == TRUE, c("expected", "p_chance") := {
  r <- lapply(gene, function(g) { ps <- kpool[sapply(signature_id, function(sid) g %in% pool_of[[sid]]), psel]; list(sum(ps), pb_tail(ps, n_sig[gene == g])) })
  list(sapply(r, `[[`, 1), sapply(r, `[[`, 2)) }]
cnt[in_universe == TRUE, `:=`(ratio_obs_exp = n_sig / expected, p_bh = p.adjust(p_chance, "BH"))]
cnt[, direction := fifelse(n_risk > n_prot, "risk", fifelse(n_prot > n_risk, "protective", "mixed"))]
setorder(cnt, -n_sig, p_chance)
fwrite(cnt, sprintf("results/step9_core_genes_%s.csv", date))
## signature 之間的基因重疊（非預先指定，描述性）：Jaccard
gs <- split(gl$gene, gl$signature_id)
jac <- rbindlist(lapply(seq_len(nrow(pairs)), function(p) { a <- gs[[pairs[p, 1]]]; b <- gs[[pairs[p, 2]]]
  data.table(sig_a = pairs[p, 1], sig_b = pairs[p, 2], n_a = length(a), n_b = length(b), n_shared = length(intersect(a, b)), jaccard = length(intersect(a, b)) / length(union(a, b))) }))
fwrite(jac, sprintf("results/step9_gene_overlap_%s.csv", date))

## C. consensus score
core <- cnt[n_sig >= 3 & in_universe == TRUE & direction != "mixed"]
w <- setNames(ifelse(core$direction == "risk", 1, -1), core$gene); k <- length(w)
logm("consensus genes:", k, "|", paste(names(w), collapse = ","))
set.seed(2026)
N1 <- list(genes = t(replicate(NSET, sample.int(length(U), k))), sign = matrix(sample(c(-1, 1), NSET * k, TRUE), NSET, k))
B <- 1000
cons <- list()
for (cn in c(cohorts, "TCGA")) {
  if (cn == "TCGA") { cl <- co$TCGA$clin; ok <- !is.na(cl$OS.time) & cl$OS.time > 0 & !is.na(cl$OS); t <- cl$OS.time[ok]; e <- cl$OS[ok]; samp <- cl$sample[ok]; ex <- co$TCGA$expr; X <- NULL; layer <- "training" }
  else { g <- get_cohort(cn, co); t <- g$t; e <- g$e; samp <- g$cl$sample; ex <- co[[g$def$src]]$expr; X <- g$def$covs(g$cl); layer <- g$def$layer }
  gg <- intersect(names(w), rownames(ex)); zz <- t(scale(t(as.matrix(ex[gg, ]))))[, samp, drop = FALSE]
  sc <- colSums(zz * w[gg]) / length(gg); z <- as.numeric(scale(sc))
  uc <- uno_c(t, e, z); bc <- quantile(replicate(B, { i <- sample(length(t), replace = TRUE); uno_c(t[i], e[i], z[i]) }), c(.025, .975))
  h <- if (is.null(X)) list(hr = NA, lo = NA, hi = NA, note = "TCGA unadjusted not computed") else adj_hr(t, e, z, X, g$def$single)
  Zu <- t(scale(t(as.matrix(ex[U, ]))))[, samp]
  nullC <- apply(N1$genes, 1, function(r) NA)
  Mn <- sparseMatrix(i = as.vector(N1$genes), j = rep(seq_len(NSET), k), x = as.vector(N1$sign), dims = c(length(U), NSET))
  Sn <- as.matrix(t(Zu) %*% Mn); nullC <- apply(Sn, 2, function(v) uno_c(t, e, v)); q95 <- quantile(nullC, .95)
  cons[[cn]] <- data.table(cohort = cn, layer = layer, n = length(t), events = sum(e), k_used = length(gg), uno_c = uc, uno_lo = bc[1], uno_hi = bc[2], harrell_c = har_c(t, e, z),
                           hr_sd = h$hr, hr_lo = h$lo, hr_hi = h$hi, covariates = h$note, null_p50 = median(nullC), null_p95 = q95, emp_p = (1 + sum(nullC >= uc)) / (1 + NSET))
  logm("consensus", cn, "Uno C", round(uc, 3))
}
cons <- rbindlist(cons)
cons[, c1 := uno_c >= 0.60][, c2 := !is.na(hr_lo) & hr_sd > 1 & hr_lo > 1][, c3 := uno_c > null_p95]
cons[, status := fifelse(layer == "training", "not_judged", fifelse(c1 & c2 & c3, "reproduced", fifelse(c1 | c2, "partial", "not_reproduced")))]
fwrite(cons, sprintf("results/step9_consensus_%s.csv", date))

options(width = 220)
cat("\n=== concordance summary ===\n"); print(summ, digits = 3)
cat("\n=== top10 pairs with |rho| beyond null (any cohort) ===\n"); print(pair_res[both_top10 == TRUE, .(n_cohorts_beyond = sum(beyond_null), med_rho = median(rho)), by = .(sig_a, sig_b)][order(-med_rho)][1:15], digits = 3)
cat("\n=== axes: median across cohorts ===\n"); print(axes[, .(med_rho_teff = median(rho_teff, na.rm = TRUE), med_rho_metapcna = median(rho_metapcna, na.rm = TRUE)), by = signature_id][order(-abs(med_rho_teff))][, .(n = .N, med_abs_teff = median(abs(med_rho_teff)), med_abs_pcna = median(abs(med_rho_metapcna)), n_abs_teff_ge05 = sum(abs(med_rho_teff) >= 0.5), n_abs_pcna_ge05 = sum(abs(med_rho_metapcna) >= 0.5))])
cat("\n=== core genes ===\n"); print(cnt[n_sig >= 3, .(gene, n_sig, n_risk, n_prot, direction, in_universe, expected = round(expected, 3), ratio = round(ratio_obs_exp, 1), p_chance = signif(p_chance, 2), p_bh = signif(p_bh, 2))])
cat("counts: >=2", cnt[n_sig >= 2, .N], "| >=3", cnt[n_sig >= 3, .N], "| >=5", cnt[n_sig >= 5, .N], "| total genes", nrow(cnt), "| BH<0.05 among n>=2:", cnt[n_sig >= 2 & p_bh < 0.05, .N], "\n")
cat("\n=== gene overlap ===\n"); print(c(pairs_any_shared = jac[n_shared > 0, .N], pairs_jaccard_ge_03 = jac[jaccard >= 0.3, .N], pairs_jaccard_ge_05 = jac[jaccard >= 0.5, .N], n_pairs = nrow(jac)))
print(jac[jaccard >= 0.3][order(-jaccard)], digits = 2)
cat("\nsignatures sharing >= 3 genes with Tang_2020_32763782:\n"); print(jac[(sig_a == "Tang_2020_32763782" | sig_b == "Tang_2020_32763782") & n_shared >= 3][order(-n_shared)])
cat("\n=== consensus ===\n"); print(cons, digits = 3)
logm("saved")
