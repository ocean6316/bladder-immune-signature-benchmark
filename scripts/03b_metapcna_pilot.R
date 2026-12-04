# 03b_metapcna_pilot.R — Step 3 敏感度前置：meta-PCNA 指數試跑（設計 v2.1：先在 GSE13507 試跑確認 array 世代可穩定計算）
# meta-PCNA 基因：Venet 2011 PLoS Comput Biol Table S1（131 基因，data/reference/metaPCNA_Venet2011_TableS1.csv），以 Entrez ID 對應現行 symbol。
# 指數：世代內 gene-wise z-score 後取樣本中位數（Venet 原文為 median expression；先 z-score 避免 array 探針基線差異主導）。
# 檢查：各世代基因覆蓋、與 PCNA/MKI67/TOP2A 的相關、指數本身的 Uno C、各 signature 分數與指數的 Spearman 相關、
#       殘差化後 signature Uno C 的變化（GSE13507 先看，其餘世代一併列出）。
# 輸出：results/metapcna_genes_mapped_<date>.csv、results/metapcna_pilot_<date>.csv、results/metapcna_pilot_cohorts_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(org.Hs.eg.db) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260929"
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
source("scripts/lib_step2.R")
co <- readRDS("data/processed/cohorts_norm_v3.rds")
perf <- fread(sprintf("results/step2_performance_%s.csv", date))
SC <- readRDS(sprintf("results/scores_%s.rds", date))

mp <- fread("data/reference/metaPCNA_Venet2011_TableS1.csv", colClasses = list(character = "entrez"))
mp[, symbol := suppressMessages(mapIds(org.Hs.eg.db, entrez, "SYMBOL", "ENTREZID"))]
mp[is.na(symbol), symbol := symbol_2011]
fwrite(mp, sprintf("results/metapcna_genes_mapped_%s.csv", date))
log("meta-PCNA genes", nrow(mp), "| symbol changed since 2011:", sum(mp$symbol != mp$symbol_2011))

mpi <- function(ex) { g <- intersect(mp$symbol, rownames(ex)); m <- as.matrix(ex[g, ]); z <- (m - rowMeans(m)) / apply(m, 1, sd)
  z <- z[apply(m, 1, sd) > 0, , drop = FALSE]; list(index = apply(z, 2, median), n = nrow(z)) }

cst <- list(); sst <- list()
for (cn in unique(perf$cohort)) {
  g <- get_cohort(cn, co); src <- g$def$src; ex <- co[[src]]$expr
  pi_all <- mpi(ex); pc <- pi_all$index[g$cl$sample]
  cor_m <- sapply(c("PCNA", "MKI67", "TOP2A"), function(x) if (x %in% rownames(ex)) cor(pc, as.numeric(ex[x, g$cl$sample]), method = "spearman") else NA)
  # 拆半穩定度：隨機分兩半基因各算指數，相關越高越穩定
  gs <- intersect(mp$symbol, rownames(ex)); h <- sample(gs, floor(length(gs) / 2))
  sp <- cor(mpi(ex[h, ])$index[g$cl$sample], mpi(ex[setdiff(gs, h), ])$index[g$cl$sample])
  cst[[cn]] <- data.table(cohort = cn, n = length(g$t), events = sum(g$e), genes_covered = pi_all$n, genes_total = nrow(mp),
                          rho_PCNA = cor_m[1], rho_MKI67 = cor_m[2], rho_TOP2A = cor_m[3], split_half_r = sp,
                          index_uno_c = uno_c(g$t, g$e, pc))
  log(cn, "covered", pi_all$n, "/", nrow(mp), "| rho PCNA/MKI67/TOP2A", paste(round(cor_m, 2), collapse = "/"), "| split-half r", round(sp, 3), "| index Uno C", round(cst[[cn]]$index_uno_c, 3))
  for (sid in perf[cohort == cn & variant == "zscore", signature_id]) {
    s <- SC[[sid]][[src]]; sco <- s$score[match(g$cl$sample, s$sample)]; ok <- !is.na(sco)
    r <- resid(lm(sco[ok] ~ pc[ok]))
    sst[[length(sst) + 1]] <- data.table(signature_id = sid, cohort = cn, rho_score_index = cor(sco[ok], pc[ok], method = "spearman"),
      uno_c = uno_c(g$t[ok], g$e[ok], sco[ok]), uno_c_resid = uno_c(g$t[ok], g$e[ok], r))
  }
}
cst <- rbindlist(cst); sst <- rbindlist(sst)
fwrite(cst, sprintf("results/metapcna_pilot_cohorts_%s.csv", date))
fwrite(sst, sprintf("results/metapcna_pilot_%s.csv", date))
print(cst)
print(sst[, .(n = .N, med_rho = round(median(rho_score_index), 2), med_absrho = round(median(abs(rho_score_index)), 2),
              med_C = round(median(uno_c), 3), med_C_resid = round(median(uno_c_resid), 3), med_dC = round(median(uno_c_resid - uno_c), 3)), by = cohort])
log("saved")
