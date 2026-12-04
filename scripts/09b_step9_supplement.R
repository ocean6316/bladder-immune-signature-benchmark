# 09b_step9_supplement.R — Step 9 補充（依獨立審查，2026-10-03；描述性、非預先指定）
# 1. 頂尖 10 名單與 MIBC pooled C；頂尖 10 彼此 vs 非頂尖配對的相關，分「挑選世代」（GSE31684、GSE48075）與「未參與挑選的世代」。
# 2. 核心基因 leave-cluster-out：移除與 Tang 2020 結構相近的 signature 後，仍 ≥ 3 次的基因數。
# 3. 核心基因中不在現行 ImmPort 清單者。
# 4. consensus 在各世代 Uno C 相對個別 signature 的名次；貢獻核心基因的 signature 中原文用過各世代者的數目。
# 5. 與 T-effector、增殖指數在「任一世代」|rho| ≥ 0.5 的 signature 數。
# 輸出：results/step9_supplement_<date>.csv（長表）與螢幕摘要
set.seed(2026)
suppressPackageStartupMessages(library(data.table))
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"
pc <- fread(sprintf("results/step9_pair_concordance_%s.csv", date)); cg <- fread(sprintf("results/step9_core_genes_%s.csv", date))
cons <- fread(sprintf("results/step9_consensus_%s.csv", date)); ax <- fread(sprintf("results/step9_sig_axes_%s.csv", date))
ma <- fread("results/step4b_meta_logitC_20260929.csv")[layer == "MIBC"][order(-C, -C_lo)]
perf <- fread("results/step2_performance_20260929.csv")[variant == "zscore"]
flags <- fread("signatures/cohort_overlap_flags_20260929.csv", colClasses = list(character = "pmid"))
out <- list()

top10 <- head(ma, 10)[, .(rank = .I, signature_id, k, method, C, C_lo, C_hi)]
cat("=== top10 ===\n"); print(top10, digits = 4); cat("rank 10 vs 11 C:", ma$C[10], ma$C[11], "\n")
pc[, n_top := (sig_a %in% top10$signature_id) + (sig_b %in% top10$signature_id)]
pc[, sel := fifelse(cohort %in% c("GSE31684", "GSE48075"), "selection", "non_selection")]
t1 <- pc[, .(n_pairs = .N, median_rho = median(rho), prop_beyond_null = mean(beyond_null)), by = .(cohort, sel, n_top)][order(cohort, n_top)]
cat("\n=== concordance by top10 membership ===\n"); print(t1, digits = 3); out$top10_pairs <- t1

cl1 <- c("Tang_2020_32763782", "Qiu_2020_32117435", "Xing_2020_33209669", "Jin_2021_33465047", "Liu_2020_32570217")
ov <- fread(sprintf("results/step9_gene_overlap_%s.csv", date))
cl2 <- unique(c("Tang_2020_32763782", ov[(sig_a == "Tang_2020_32763782" | sig_b == "Tang_2020_32763782") & n_shared >= 3, c(sig_a, sig_b)]))
lco <- function(drop) { s <- strsplit(cg$signatures, ";"); n <- sapply(s, function(x) length(setdiff(x, drop))); c(core_ge3 = sum(n >= 3), core_ge5 = sum(n >= 5)) }
t2 <- rbind(data.table(set = "all", t(lco(character(0)))), data.table(set = "drop_5_similar", t(lco(cl1))), data.table(set = paste0("drop_", length(cl2), "_sharing_ge3_with_Tang"), t(lco(cl2))))
cat("\n=== leave-cluster-out core genes ===\n"); print(t2); out$leave_cluster_out <- t2
tang_genes <- c("MMP9", "RBP7", "PDGFRA", "AHNAK", "OAS1", "OLR1", "RAC3", "SLIT2", "IGF1", "AGTR1")
cat("core >=5 in Tang:", cg[n_sig >= 5, sum(gene %in% tang_genes)], "of", cg[n_sig >= 5, .N], "| not in Tang:", paste(cg[n_sig >= 5 & !gene %in% tang_genes, gene], collapse = ","), "\n")
cat("core >=3 in Tang:", cg[n_sig >= 3, sum(gene %in% tang_genes)], "of", cg[n_sig >= 3, .N], "\n")
cat("max shared genes among the 5 similar:", ov[sig_a %in% cl1 & sig_b %in% cl1, max(n_shared)], "\n")

imm <- unique(unlist(lapply(strsplit(readLines("data/reference/ImmPort_all_gene_lists_20260929.gmt"), "\t"), function(x) x[-(1:2)])))
cat("core >=3 not in current ImmPort list:", cg[n_sig >= 3, sum(!gene %in% imm)], "of", cg[n_sig >= 3, .N], ":", paste(cg[n_sig >= 3 & !gene %in% imm, gene], collapse = ","), "\n")
cat("BH: n=2 significant", cg[n_sig == 2 & p_bh < 0.05, .N], "of", cg[n_sig == 2 & in_universe == TRUE, .N], "| n=1 significant", cg[n_sig == 1 & p_bh < 0.05, .N], "| genes outside universe", cg[in_universe == FALSE, .N], "\n")

rk <- rbindlist(lapply(setdiff(cons$cohort, "TCGA"), function(cn) { v <- perf[cohort == cn, uno_c]; c0 <- cons[cohort == cn, uno_c]
  data.table(cohort = cn, consensus_uno_c = c0, best_individual = max(v), rank = 1 + sum(v > c0), n_sig = length(v)) }))
cat("\n=== consensus rank vs individual signatures (Step 2 zscore) ===\n"); print(rk, digits = 3); out$consensus_rank <- rk
core_sigs <- unique(unlist(strsplit(cg[n_sig >= 3 & in_universe == TRUE & direction != "mixed", signatures], ";")))
fl <- flags[pmid %in% sub(".*_", "", core_sigs) & cohort %in% c("GSE13507", "GSE31684", "GSE32894", "GSE48075", "UROMOL")]
t4 <- fl[, .(n_used = sum(independence != "independent"), n_sig = uniqueN(pmid)), by = cohort]
cat("\n=== contributing signatures used each cohort in original paper ===\n"); print(t4); out$consensus_independence <- t4

t5 <- ax[, .(teff_any_ge05 = any(abs(rho_teff) >= 0.5, na.rm = TRUE), pcna_any_ge05 = any(abs(rho_metapcna) >= 0.5, na.rm = TRUE),
             teff_med = median(rho_teff, na.rm = TRUE), pcna_med = median(rho_metapcna, na.rm = TRUE)), by = signature_id]
cat("\naxes: any cohort |rho|>=0.5: Teff", sum(t5$teff_any_ge05), "| meta-PCNA", sum(t5$pcna_any_ge05), "| median-of-cohort |rho|>=0.5: Teff", sum(abs(t5$teff_med) >= 0.5), "| PCNA", sum(abs(t5$pcna_med) >= 0.5), "\n")
cat("pairs per cohort:\n"); print(pc[, .N, by = cohort])
res <- rbindlist(lapply(names(out), function(n) { d <- copy(out[[n]]); d[, table := n]; d }), fill = TRUE)
fwrite(res, sprintf("results/step9_supplement_%s.csv", date)); fwrite(top10, sprintf("results/step9_top10_%s.csv", date))
