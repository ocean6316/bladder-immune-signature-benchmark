# 01_prepare_data.R
# Build standardized cohort objects: list(expr = gene x sample matrix (symbols), clin = data.frame)
# Output: analysis/data/processed/cohorts.rds
suppressPackageStartupMessages({
  library(data.table); library(dplyr); library(Biobase); library(GEOquery)
  library(AnnotationDbi); library(org.Hs.eg.db)
})
set.seed(2026)
root <- "C:/專案/PDL1_manuscript/analysis"
raw  <- file.path(root, "data/raw"); proc <- file.path(root, "data/processed")
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")

## helper: collapse probes -> symbol by max mean expression
collapse_probes <- function(mat, sym) {
  ok <- !is.na(sym) & sym != ""
  mat <- mat[ok, , drop = FALSE]; sym <- sym[ok]
  m <- rowMeans(mat, na.rm = TRUE)
  o <- order(sym, -m)
  mat <- mat[o, ]; sym <- sym[o]
  keep <- !duplicated(sym)
  out <- mat[keep, ]; rownames(out) <- sym[keep]; out
}
parse_chars <- function(pd) {
  cc <- pd[, grep("^characteristics_ch1", colnames(pd)), drop = FALSE]
  res <- list()
  for (j in seq_len(ncol(cc))) {
    x <- as.character(cc[[j]])
    kv <- strsplit(x, ": ", fixed = TRUE)
    for (i in seq_along(kv)) {
      if (length(kv[[i]]) >= 2) {
        k <- trimws(kv[[i]][1]); v <- trimws(paste(kv[[i]][-1], collapse = ": "))
        if (is.null(res[[k]])) res[[k]] <- rep(NA_character_, nrow(pd))
        res[[k]][i] <- v
      }
    }
  }
  as.data.frame(res, stringsAsFactors = FALSE, check.names = FALSE)
}
cohorts <- list()

## ---------------- TCGA-BLCA ----------------
log("TCGA")
cnt <- fread(file.path(raw, "tcga/TCGA-BLCA.star_counts.tsv.gz"))
pm  <- fread(file.path(raw, "tcga/gencode.v36.annotation.gtf.gene.probemap"))
ens <- cnt$Ensembl_ID; cnt$Ensembl_ID <- NULL
mat <- as.matrix(cnt); rownames(mat) <- ens
mat <- round(2^mat - 1)                       # Xena stores log2(count+1)
sym <- pm$gene[match(ens, pm$id)]
mat <- collapse_probes(mat, sym)
stype <- substr(colnames(mat), 14, 15)
tumor  <- mat[, stype == "01"]; normal <- mat[, stype == "11"]
tumor <- tumor[, order(colnames(tumor))]; pt <- substr(colnames(tumor), 1, 12)
tumor <- tumor[, !duplicated(pt)]; colnames(tumor) <- substr(colnames(tumor), 1, 12)
cdr <- fread(file.path(raw, "tcga/TCGA-CDR_Survival_SupplementalTable_S1.tsv"))
cdr <- cdr[cdr$`cancer type abbreviation` == "BLCA", ]
cdr <- cdr[!duplicated(cdr$`_PATIENT`), ]
clin <- data.frame(
  sample = cdr$`_PATIENT`,
  age = as.numeric(cdr$age_at_initial_pathologic_diagnosis),
  sex = ifelse(cdr$gender == "MALE", "M", ifelse(cdr$gender == "FEMALE", "F", NA)),
  stage_raw = cdr$ajcc_pathologic_tumor_stage,
  OS = as.numeric(cdr$OS), OS.time = as.numeric(cdr$OS.time) / 30.4375,
  DSS = as.numeric(cdr$DSS), DSS.time = as.numeric(cdr$DSS.time) / 30.4375,
  PFI = as.numeric(cdr$PFI), PFI.time = as.numeric(cdr$PFI.time) / 30.4375,
  stringsAsFactors = FALSE)
clin$stage <- gsub("Stage ", "", clin$stage_raw); clin$stage[!clin$stage %in% c("I","II","III","IV")] <- NA
clin <- clin[clin$sample %in% colnames(tumor) & !is.na(clin$OS.time) & clin$OS.time > 0, ]
tumor <- tumor[, clin$sample]
cohorts$TCGA <- list(expr_counts = tumor, normal_counts = normal, clin = clin,
                     type = "RNAseq_counts", endpoint = "OS", note = "TCGA-BLCA MIBC; time in months")
log("  tumor", ncol(tumor), "normal", ncol(normal), "genes", nrow(tumor))

## ---------------- GEO array cohorts ----------------
read_gse <- function(id) {
  getGEO(filename = file.path(raw, "geo", paste0(id, "_series_matrix.txt.gz")), getGPL = FALSE)
}
annot_map <- function(ids, pkg) {
  suppressPackageStartupMessages(library(pkg, character.only = TRUE))
  db <- get(pkg)
  s <- suppressMessages(mapIds(db, keys = ids, column = "SYMBOL", keytype = "PROBEID", multiVals = "first"))
  unname(s[ids])
}
get_stage_str <- function(pd) {
  apply(pd[, grep("^characteristics_ch1", colnames(pd)), drop = FALSE], 1, function(r) {
    z <- grep("^stage:", r, value = TRUE); if (length(z)) sub("stage:", "", z[1]) else NA_character_ })
}

## GSE13507 (Illumina human-6 v2, GPL6102) OS + CSS; 165 primary
log("GSE13507")
g <- read_gse("GSE13507"); pd <- pData(g); ch <- parse_chars(pd)
ex <- exprs(g); if (max(ex, na.rm = TRUE) > 100) ex <- log2(pmax(ex, 1))
sym <- annot_map(rownames(ex), "illuminaHumanv2.db")
ex <- collapse_probes(ex, sym)
keep <- pd$source_name_ch1 == "Primary bladder cancer"
stage_str <- get_stage_str(pd)
Tst <- sub("N.*", "", stage_str)
stg <- ifelse(Tst %in% c("Ta","T1"), "I",
       ifelse(Tst %in% c("T2","T2a","T2b"), "II",
       ifelse(Tst %in% c("T3","T3a","T3b"), "III",
       ifelse(grepl("^T4", Tst), "IV", NA))))
stg[grepl("N[1-3]|M1", stage_str)] <- "IV"
clin <- data.frame(sample = rownames(pd), age = as.numeric(ch$AGE), sex = ifelse(ch$SEX == "M", "M", "F"),
                   stage = stg, Tstage = Tst,
                   OS = as.numeric(ch$`overall survival` == "death"), OS.time = as.numeric(ch$`survival month`),
                   CSS = as.numeric(ch$`cancer specific survival` == "death"), CSS.time = as.numeric(ch$`survival month`),
                   invasiveness = ch$invasiveness, grade = ch$grade, stringsAsFactors = FALSE)
print(table(ch$`overall survival`[keep], useNA = "ifany")); print(table(ch$`cancer specific survival`[keep], useNA = "ifany"))
clin <- clin[keep & !is.na(clin$OS.time) & clin$OS.time > 0, ]
cohorts$GSE13507 <- list(expr = ex[, clin$sample], clin = clin, type = "array_log2", endpoint = "OS/CSS",
                         note = "Kim 2010; 62% NMIBC; time in months")
log("  n", nrow(clin), "genes", nrow(ex))

## GSE31684 (HG-U133 Plus 2) MSKCC, cystectomy, OS  n=93
log("GSE31684")
g <- read_gse("GSE31684"); pd <- pData(g); ch <- parse_chars(pd)
ex <- exprs(g); if (max(ex, na.rm = TRUE) > 100) ex <- log2(pmax(ex, 1))
sym <- annot_map(rownames(ex), "hgu133plus2.db"); ex <- collapse_probes(ex, sym)
rc <- ch$rc_stage
stg <- ifelse(grepl("pT[01a]|pTis", rc), "I", ifelse(grepl("pT2", rc), "II", ifelse(grepl("pT3", rc), "III", ifelse(grepl("pT4", rc), "IV", NA))))
stg[ch$`plnd result` == "Positive"] <- "IV"
status <- ch$`last known status`
clin <- data.frame(sample = rownames(pd), age = as.numeric(ch$`age at rc`), sex = ifelse(ch$gender == "male", "M", "F"),
                   stage = stg, Tstage = rc, OS = as.numeric(status %in% c("DOD","DOC")), OS.time = as.numeric(ch$survival.months),
                   DSS = as.numeric(status == "DOD"), DSS.time = as.numeric(ch$survival.months), stringsAsFactors = FALSE)
print(table(status, useNA = "ifany"))
clin <- clin[!is.na(clin$OS.time) & clin$OS.time > 0, ]
cohorts$GSE31684 <- list(expr = ex[, clin$sample], clin = clin, type = "array_log2", endpoint = "OS/DSS", note = "Riester 2012 MSKCC cystectomy; months")
log("  n", nrow(clin), "genes", nrow(ex))

## GSE32894 (Illumina v3) Lund, DSS  n=308 (224 with DOD data)
log("GSE32894")
g <- read_gse("GSE32894"); pd <- pData(g); ch <- parse_chars(pd)
ex <- exprs(g); if (max(ex, na.rm = TRUE) > 100) ex <- log2(pmax(ex, 1))
sym <- annot_map(rownames(ex), "illuminaHumanv3.db"); ex <- collapse_probes(ex, sym)
Tst <- ch$tumor_stage
stg <- ifelse(Tst %in% c("Ta","T1","Tis"), "I", ifelse(Tst %in% c("T2","T2a","T2b"), "II", ifelse(grepl("^T3", Tst), "III", ifelse(grepl("^T4", Tst), "IV", NA))))
clin <- data.frame(sample = rownames(pd), age = as.numeric(ch$age), sex = ifelse(ch$gender == "M", "M", "F"), stage = stg, Tstage = Tst,
                   grade = ch$tumor_grade, subtype = ch$molecular_subtype,
                   DSS = as.numeric(ch$`dod_event_(yes/no)` == "yes"), DSS.time = as.numeric(ch$`time_to_dod_(months)`), stringsAsFactors = FALSE)
clin <- clin[!is.na(clin$DSS.time) & clin$DSS.time > 0 & !is.na(clin$DSS), ]
cohorts$GSE32894 <- list(expr = ex[, clin$sample], clin = clin, type = "array_log2", endpoint = "DSS", note = "Sjodahl 2012 Lund; mixed NMIBC/MIBC; months")
log("  n", nrow(clin), "genes", nrow(ex)); print(table(clin$stage, useNA = "ifany"))

## GSE48075 (Illumina v3) MDA, OS n=73 with survival
log("GSE48075")
g <- read_gse("GSE48075"); pd <- pData(g); ch <- parse_chars(pd)
ex <- exprs(g); if (max(ex, na.rm = TRUE) > 100) ex <- log2(pmax(ex, 1))
sym <- annot_map(rownames(ex), "illuminaHumanv3.db"); ex <- collapse_probes(ex, sym)
cs <- ch$cstage
stg <- ifelse(grepl("^cT[1a]", cs), "I", ifelse(grepl("^cT2", cs), "II", ifelse(grepl("^cT3", cs), "III", ifelse(grepl("^cT4", cs), "IV", NA))))
stg[grepl("N[1-3]|M1", cs)] <- "IV"
clin <- data.frame(sample = rownames(pd), age = as.numeric(ch$`age (at specimen collection)`), sex = ifelse(ch$gender == "Male", "M", ifelse(ch$gender == "Female", "F", NA)),
                   stage = stg, Tstage = cs, OS = as.numeric(ch$`os censor` == "uncensored"), OS.time = as.numeric(ch$`survival (mo)`),
                   DSS = as.numeric(ch$`dss censor` == "uncensored"), DSS.time = as.numeric(ch$`survival (mo)`), stringsAsFactors = FALSE)
clin <- clin[!is.na(clin$OS.time) & clin$OS.time > 0, ]
cohorts$GSE48075 <- list(expr = ex[, clin$sample], clin = clin, type = "array_log2", endpoint = "OS/DSS", note = "Choi 2014 MDA MIBC; months")
log("  n", nrow(clin), "genes", nrow(ex)); print(table(clin$stage, useNA = "ifany"))

## ---------------- IMvigor210 (atezolizumab, RNA-seq counts) ----------------
log("IMvigor210")
im <- readRDS(file.path(proc, "imvigor210_raw.rds"))
cnt <- im$counts; sym <- im$feat$symbol[match(rownames(cnt), rownames(im$feat))]
cnt <- collapse_probes(cnt, sym)
pd <- im$pheno
clin <- data.frame(sample = rownames(pd), sex = ifelse(pd$Sex == "M", "M", "F"),
                   response = as.character(pd$`Best Confirmed Overall Response`),
                   binaryResponse = as.character(pd$binaryResponse),
                   IC = as.character(pd$`IC Level`), TC = as.character(pd$`TC Level`), phenotype = as.character(pd$`Immune phenotype`),
                   TMB = as.numeric(pd$`FMOne mutation burden per MB`), ECOG = as.character(pd$`Baseline ECOG Score`),
                   platinum = as.character(pd$`Received platinum`), tissue = as.character(pd$Tissue),
                   lund = as.character(pd$Lund2), tcga_subtype = as.character(pd$`TCGA Subtype`),
                   OS = as.numeric(pd$censOS), OS.time = as.numeric(pd$os), stringsAsFactors = FALSE)
clin$responder <- ifelse(clin$response %in% c("CR","PR"), 1L, ifelse(clin$response %in% c("SD","PD"), 0L, NA_integer_))
cohorts$IMvigor210 <- list(expr_counts = cnt[, clin$sample], clin = clin, type = "RNAseq_counts", endpoint = "OS + response",
                           note = "Mariathasan 2018; atezolizumab mUC; months")
log("  n", nrow(clin), "genes", nrow(cnt))

## ---------------- GSE176307 BACI (ICI, RNA-seq TPM) ----------------
log("GSE176307")
g <- read_gse("GSE176307"); pd <- pData(g); ch <- parse_chars(pd)
key <- fread(file.path(raw, "geo/GSE176307_BACI_Omniseq_Sample_Name_Key_submitted_GEO_v2.csv.gz"))
tpm <- fread(file.path(raw, "geo/GSE176307_salmon_tpm_gene.matrix.tsv.gz"))
gn <- tpm[[1]]; tpm[[1]] <- NULL; tpm <- as.matrix(tpm); rownames(tpm) <- gn
tpm <- collapse_probes(tpm, gn)
baci <- sub("Patient sample ", "", pd$title)
rs <- key$`Omniseq_RS_ID (RNAseq)`[match(baci, key$`Sample ID`)]
ok <- !is.na(rs) & rs %in% colnames(tpm)
clin <- data.frame(sample = baci, rs_id = rs, age = as.numeric(ch$age), sex = ifelse(ch$gender == "M", "M", "F"),
                   response = ch$io.response, io = ch$io.therapy, line = ch$io.lot, ecog = ch$ecog, tmb = as.numeric(ch$tmb),
                   primary = ch$`primary tumor location`,
                   OS = as.numeric(ch$alive == "No"), OS.time = as.numeric(ch$`overall survival`) / 30.4375,
                   PFS = as.numeric(ch$progressed == "Yes"), PFS.time = as.numeric(ch$pfs) / 30.4375, stringsAsFactors = FALSE)
clin$responder <- ifelse(clin$response %in% c("CR","PR"), 1L, ifelse(clin$response %in% c("SD","PD"), 0L, NA_integer_))
clin <- clin[ok & !is.na(clin$OS.time) & clin$OS.time > 0, ]
ex <- log2(tpm[, clin$rs_id] + 1); colnames(ex) <- clin$sample
cohorts$GSE176307 <- list(expr = ex, clin = clin, type = "RNAseq_log2TPM", endpoint = "OS + response", note = "Rose 2021 BACI; atezolizumab/pembrolizumab mUC; months")
log("  n", nrow(clin), "genes", nrow(ex)); print(table(clin$response, useNA = "ifany")); print(table(clin$io))

saveRDS(cohorts, file.path(proc, "cohorts.rds"))
log("saved cohorts.rds")
