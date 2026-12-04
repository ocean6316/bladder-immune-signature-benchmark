# 00c_prepare_new_cohorts.R
# 路線 C 計畫 v3 新增世代：E-MTAB-4321（UROMOL，NMIBC，PFS）與 GSE87304（Seiler 2017，MIBC，存活待補）。
# 輸入：analysis/data/raw/arrayexpress/UROMOL_gene_fpkm_gtf.txt、E-MTAB-4321.sdrf.txt
#       analysis/data/raw/geo/GSE87304_series_matrix.txt.gz
#       路線C/data/processed/cohorts_norm.rds（七世代，沿用路線 B）
# 輸出：路線C/data/processed/cohorts_norm_v3.rds（九世代）
#       路線C/results/new_cohorts_QC_20260920.md（陽性對照與 QC）
suppressPackageStartupMessages({
  library(data.table); library(survival); library(GEOquery); library(Biobase)
})
set.seed(2026)
rawdir <- "C:/專案/PDL1_manuscript/analysis/data/raw"
rc     <- "C:/專案/PDL1_manuscript/路線C_benchmark_20260919"
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
collapse_probes <- function(mat, sym) {
  ok <- !is.na(sym) & sym != ""
  mat <- mat[ok, , drop = FALSE]; sym <- sym[ok]
  m <- rowMeans(mat, na.rm = TRUE); o <- order(sym, -m)
  mat <- mat[o, ]; sym <- sym[o]; keep <- !duplicated(sym)
  out <- mat[keep, ]; rownames(out) <- sym[keep]; out
}
zs <- function(m) t(scale(t(m)))
teff <- c("CD8A","GZMA","GZMB","IFNG","CXCL9","CXCL10","PRF1","TBX21")
sig <- function(e, g) colMeans(zs(e[intersect(g, rownames(e)), , drop = FALSE]), na.rm = TRUE)

co <- readRDS(file.path(rc, "data/processed/cohorts_norm.rds"))
qc <- c("# 新增世代 QC 與陽性對照（2026-09-20）", "")

## ---------------- E-MTAB-4321 UROMOL ----------------
log("UROMOL")
fp <- fread(file.path(rawdir, "arrayexpress/UROMOL_gene_fpkm_gtf.txt"))
sdrf <- fread(file.path(rawdir, "arrayexpress/E-MTAB-4321.sdrf.txt"), check.names = FALSE)
sym <- fp$gene.name
mat <- as.matrix(fp[, -(1:4)]); rownames(mat) <- fp$tracking_id
mat <- log2(mat + 1)
mat <- collapse_probes(mat, sym)
cn <- colnames(mat)
src <- sdrf[["Source Name"]]
stopifnot(length(intersect(cn, src)) > 400)
sd1 <- sdrf[!duplicated(src), ]; src <- sd1[["Source Name"]]
g <- function(k) sd1[[grep(k, names(sd1), fixed = TRUE, value = TRUE)[1]]]
Tst <- g("Characteristics[disease staging]")
clin <- data.frame(
  sample = src,
  age = suppressWarnings(as.numeric(g("Characteristics[age]"))),
  sex = ifelse(tolower(g("Characteristics[sex]")) %in% c("male","m"), "M",
        ifelse(tolower(g("Characteristics[sex]")) %in% c("female","f"), "F", NA)),
  Tstage = Tst,
  stage = ifelse(Tst %in% c("Ta","T1","CIS"), "I", ifelse(Tst == "T2-4", "II", NA)),
  grade = g("Characteristics[tumor grading]"),
  EORTC = suppressWarnings(as.numeric(g("Characteristics[EORTC risk score NMIBC]"))),
  BCG = g("Characteristics[BCG treatment]"),
  PFS = as.numeric(tolower(g("Characteristics[progression to T2+]")) == "yes"),
  PFS.time = suppressWarnings(as.numeric(g("Characteristics[progression free survival]"))),
  stringsAsFactors = FALSE)
clin <- clin[clin$sample %in% cn & !is.na(clin$PFS.time) & clin$PFS.time > 0 & !is.na(clin$PFS), ]
# NMIBC 世代：排除 16 例 T2-4（主分析只放 NMIBC），保留欄位供敏感度
clin_nmibc <- clin[clin$Tstage %in% c("Ta","T1","CIS"), ]
ex <- mat[, clin_nmibc$sample]
co$UROMOL <- list(expr = ex, clin = clin_nmibc, type = "RNAseq_log2FPKM", endpoint = "PFS",
                  note = "Hedegaard 2016 UROMOL E-MTAB-4321; NMIBC only (T2-4 excluded); progression to T2+; months")
log("  UROMOL n =", ncol(ex), "genes =", nrow(ex), "events =", sum(clin_nmibc$PFS))
qc <- c(qc, "## E-MTAB-4321 UROMOL（NMIBC，PFS = progression to T2+）",
        sprintf("- n = %d（原 476，排除 T2-4 16 例與缺 PFS 者），事件 %d，基因 %d。", ncol(ex), sum(clin_nmibc$PFS), nrow(ex)),
        sprintf("- FPKM 取 log2(FPKM+1)，同名基因取平均表現最高者；表現值範圍 %.2f 到 %.2f。", min(ex), max(ex)))
cl <- clin_nmibc
f1 <- coxph(Surv(PFS.time, PFS) ~ I(Tstage == "T1"), data = cl)
f2 <- coxph(Surv(PFS.time, PFS) ~ I(grade == "high grade"), data = cl)
f3 <- coxph(Surv(PFS.time, PFS) ~ EORTC, data = cl[!is.na(cl$EORTC), ])
s <- sig(ex, teff); f4 <- coxph(Surv(PFS.time, PFS) ~ scale(s), data = cl)
fmt <- function(f) sprintf("HR %.2f (%.2f-%.2f), p = %.2g", exp(coef(f))[1], exp(confint(f))[1,1], exp(confint(f))[1,2], summary(f)$coef[1,5])
qc <- c(qc, "- 陽性對照（應為顯著不良預後）：",
        sprintf("  - T1 vs Ta/CIS：%s", fmt(f1)),
        sprintf("  - high grade vs low：%s", fmt(f2)),
        sprintf("  - EORTC 高風險：%s", fmt(f3)),
        sprintf("- T-effector 8 基因（NMIBC 中方向不定，僅記錄）：%s", fmt(f4)), "")
cat(qc[-(1:2)], sep = "\n")

## ---------------- GSE87304 Seiler 2017 ----------------
log("GSE87304")
gse <- getGEO(filename = file.path(rawdir, "geo/GSE87304_series_matrix.txt.gz"), getGPL = FALSE)
ex87 <- exprs(gse); pd <- pData(gse)
log("  raw range", range(ex87, na.rm = TRUE))
if (max(ex87, na.rm = TRUE) > 100) ex87 <- log2(pmax(ex87, 1))
ex87 <- collapse_probes(ex87, rownames(ex87))
getch <- function(k) {
  cc <- pd[, grep("^characteristics_ch1", colnames(pd)), drop = FALSE]
  apply(cc, 1, function(r) { z <- grep(paste0("^", k, ":"), r, value = TRUE); if (length(z)) trimws(sub(paste0("^", k, ":"), "", z[1])) else NA_character_ })
}
clin87 <- data.frame(sample = rownames(pd), age = as.numeric(getch("age")), sex = NA_character_,
                     Tstage = getch("cstage"), cnode = getch("cnode"), subtype = getch("bca_subtype"),
                     OS = NA_real_, OS.time = NA_real_, stringsAsFactors = FALSE)
clin87$stage <- ifelse(clin87$Tstage %in% c("T2","T2a","T2b"), "II", ifelse(grepl("^T3", clin87$Tstage), "III", ifelse(grepl("^T4", clin87$Tstage), "IV", NA)))
clin87$stage[clin87$cnode %in% c("1","2","3")] <- "IV"
co$GSE87304 <- list(expr = ex87[, clin87$sample], clin = clin87, type = "array_log2_customCDF", endpoint = "OS (pending)",
                    note = "Seiler 2017 Eur Urol; 305 MIBC pre-NAC TURBT; HuEx-1_0-st custom CDF gene-level; survival NOT in GEO, needs Seiler 2017 supplement")
s <- sig(ex87, teff)
tab <- tapply(s, clin87$subtype, median)
qc <- c(qc, "## GSE87304 Seiler 2017（MIBC，pre-NAC）",
        sprintf("- n = %d，基因 %d，表現值範圍 %.2f 到 %.2f（series matrix 已為 gene-level）。", ncol(ex87), nrow(ex87), min(ex87, na.rm = TRUE), max(ex87, na.rm = TRUE)),
        "- 存活資料不在 GEO，需使用者提供 Seiler 2017 Eur Urol 補充表（含 OS）後回填 clin$OS、clin$OS.time。",
        "- 陽性對照（T-effector 分數依 bca_subtype 中位數，Basal/Claudin-low 應高於 Luminal）：",
        paste0("  - ", names(tab), ": ", round(tab, 2)), "")
cat(qc[grep("GSE87304", qc)[1]:length(qc)], sep = "\n")

saveRDS(co, file.path(rc, "data/processed/cohorts_norm_v3.rds"))
writeLines(qc, file.path(rc, "results/new_cohorts_QC_20260920.md"))
log("saved cohorts_norm_v3.rds with", paste(names(co), collapse = ", "))
