# 00e_gene_universe.R — 由 cohorts_norm_v3.rds 重建 data/processed/gene_universe.csv（每個基因在九個世代是否可測）。
# 原檔於 2026-09-20 世代整理時以互動方式產生、未留腳本；2026-10-04 為生資審查補寫本腳本，並與原檔逐格比對。
# 「可測」= 基因符號出現在該世代表現矩陣的列名（零變異基因的排除在 03_random_null.R 內處理）。
# 用法：Rscript scripts/00e_gene_universe.R [check|write]（預設 check：只比對不覆寫）
suppressPackageStartupMessages(library(data.table))
set.seed(2026)
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
mode <- commandArgs(trailingOnly = TRUE)[1]; if (is.na(mode)) mode <- "check"
co <- readRDS("data/processed/cohorts_norm_v3.rds")
cn <- c("TCGA", "GSE13507", "GSE31684", "GSE32894", "GSE48075", "IMvigor210", "GSE176307", "UROMOL", "GSE87304")
ex <- lapply(cn, function(n) if (!is.null(co[[n]]$expr)) co[[n]]$expr else co[[n]]$expr_counts)
g <- sort(unique(unlist(lapply(ex, rownames))))
u <- data.table(gene_symbol = g)
for (i in seq_along(cn)) u[, (cn[i]) := as.integer(gene_symbol %in% rownames(ex[[i]]))]
u[, n_cohorts := rowSums(.SD), .SDcols = cn]; setcolorder(u, c("gene_symbol", "n_cohorts", cn))
if (mode == "write") { fwrite(u, "data/processed/gene_universe.csv"); cat("written", nrow(u), "\n") } else {
  o <- fread("data/processed/gene_universe.csv", colClasses = list(character = "gene_symbol"))
  m <- merge(o, u, by = "gene_symbol", all = TRUE, suffixes = c(".orig", ".new"))
  cat("genes orig", nrow(o), "new", nrow(u), "| only orig", sum(is.na(m$n_cohorts.new)), "| only new", sum(is.na(m$n_cohorts.orig)), "\n")
  diff <- sapply(c("n_cohorts", cn), function(v) sum(m[[paste0(v, ".orig")]] != m[[paste0(v, ".new")]], na.rm = TRUE))
  print(diff)
  cat("n_cohorts == 9: orig", sum(o$n_cohorts == 9), "new", sum(u$n_cohorts == 9), "\n")
}
