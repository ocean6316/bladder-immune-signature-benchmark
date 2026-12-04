# Verbatim excerpt of the upstream route B script 02_build_signature.R (original lines 4-9, 19 and 35-43).
# It applies DESeq2 VST to TCGA-BLCA tumours and IMvigor210 and writes cohorts_norm.rds, which 00c_prepare_new_cohorts.R extends to cohorts_norm_v3.rds.
# The omitted lines perform differential expression and train a different signature for another study; they do not affect this study.

suppressPackageStartupMessages({
  library(DESeq2); library(glmnet); library(survival); library(timeROC); library(data.table); library(dplyr)
})
set.seed(2026)
root <- "C:/專案/PDL1_manuscript/analysis"; setwd(root)
co <- readRDS("data/processed/cohorts.rds")

tc <- co$TCGA
# VST for tumors only (modelling matrix)
dds_t <- DESeqDataSetFromMatrix(tc$expr_counts[rowSums(tc$expr_counts) >= 10, ], data.frame(row.names = colnames(tc$expr_counts)), ~ 1)
vst_t <- assay(vst(dds_t, blind = TRUE))
co$TCGA$expr <- vst_t
# IMvigor210 VST
im <- co$IMvigor210
dds_i <- DESeqDataSetFromMatrix(im$expr_counts[rowSums(im$expr_counts) >= 10, ], data.frame(row.names = colnames(im$expr_counts)), ~ 1)
co$IMvigor210$expr <- assay(vst(dds_i, blind = TRUE))
saveRDS(co, "data/processed/cohorts_norm.rds")
