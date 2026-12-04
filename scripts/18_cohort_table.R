# 18_cohort_table.R — 世代特徵表（TRIPOD+AI 5a、6b、6c、7、10、11、20a；投稿補充表 Table S2）。
# 每個世代：角色、平台、分析人數、終點與事件數、中位追蹤（反向 Kaplan–Meier，月）、年齡中位數（IQR）、男性比例、分期分布、高分級比例、
#   各共變項缺失數。存活世代的分析樣本同 Step 2（lib_step2 get_cohort：存活時間 > 0 且有事件狀態）；TCGA 為 OS；ICI 世代列反應與 OS；GSE87304 只描述。
# 用法：Rscript 18_cohort_table.R <date>
# 輸出：results/tables/supplement/TableS_cohorts_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261004"
source("scripts/lib_step2.R")
co <- readRDS("data/processed/cohorts_norm_v3.rds")
medfu <- function(t, e) { f <- survfit(Surv(t, 1 - e) ~ 1); s <- summary(f)$table; sprintf("%.0f", s[["median"]]) }
agef <- function(a) { a <- suppressWarnings(as.numeric(a)); if (all(is.na(a))) return("NA"); q <- quantile(a, c(.5, .25, .75), na.rm = TRUE); sprintf("%.0f (%.0f–%.0f)", q[1], q[2], q[3]) }
malef <- function(s) { if (is.null(s)) return("not available"); s <- tolower(as.character(s)); ok <- !is.na(s) & s != ""; if (!any(ok)) return("not available"); m <- sum(grepl("^m", s[ok])); sprintf("%d (%.0f%%)", m, 100 * m / sum(ok)) }
tab <- function(x) { x <- as.character(x); x[is.na(x) | x == ""] <- "missing"; t <- table(x); paste(sprintf("%s %d", names(t), as.integer(t)), collapse = "; ") }
miss <- function(cl, v) paste(sprintf("%s %d", v, sapply(v, function(z) if (z %in% names(cl)) sum(is.na(cl[[z]]) | cl[[z]] == "") else NA_integer_)), collapse = "; ")
plat <- c(TCGA = "RNA-seq (Illumina; STAR counts)", GSE31684 = "Affymetrix HG-U133 Plus 2.0", GSE48075 = "Illumina HumanHT-12 v3", GSE32894 = "Illumina HumanHT-12 v3",
          GSE13507_all = "Illumina Human-6 v2", UROMOL = "RNA-seq (FPKM)", IMvigor210 = "RNA-seq (counts)", GSE176307 = "RNA-seq (TPM)", GSE87304 = "Affymetrix Human Exon 1.0 ST")
role <- c(TCGA = "Training (fidelity only)", GSE31684 = "Validation, MIBC", GSE48075 = "Validation, MIBC", GSE32894 = "Validation, mixed", GSE13507_all = "Validation, mixed",
          UROMOL = "Transportability, NMIBC", IMvigor210 = "ICI-treated", GSE176307 = "ICI-treated", GSE87304 = "Exploratory, MIBC (no survival)")
rows <- list()
for (cn in c("GSE31684", "GSE48075", "GSE32894", "GSE13507_all", "UROMOL")) {
  g <- get_cohort(cn, co); cl <- g$cl
  rows[[cn]] <- data.table(Cohort = sub("_all", "", cn), Role = role[[cn]], Platform = plat[[cn]], `n analysed` = nrow(cl), Endpoint = g$def$ep[1], Events = sum(g$e),
    `Median follow-up, months` = medfu(g$t, g$e), `Age, median (IQR)` = agef(cl$age), `Male, n (%)` = malef(cl$sex),
    `Stage / T category` = if ("Tstage" %in% names(cl) && mean(is.na(mk_T3(cl$Tstage))) < 0.5) paste("T:", tab(mk_T3(cl$Tstage))) else paste("Stage:", tab(cl$stage)), Grade = if ("grade" %in% names(cl)) tab(cl$grade) else "not available",
    `Missing values` = miss(cl, intersect(c("age", "sex", "stage", "Tstage", "grade", "EORTC", "BCG"), names(cl)))) }
cl <- co$TCGA$clin; ok <- !is.na(cl$OS.time) & cl$OS.time > 0 & !is.na(cl$OS)
rows$TCGA <- data.table(Cohort = "TCGA-BLCA", Role = role[["TCGA"]], Platform = plat[["TCGA"]], `n analysed` = sum(ok), Endpoint = "OS", Events = sum(cl$OS[ok]),
  `Median follow-up, months` = medfu(cl$OS.time[ok], cl$OS[ok]), `Age, median (IQR)` = agef(cl$age[ok]), `Male, n (%)` = malef(cl$sex[ok]), `Stage / T category` = tab(cl$stage[ok]),
  Grade = "not used", `Missing values` = miss(cl[ok, ], c("age", "sex", "stage")))
for (cn in c("IMvigor210", "GSE176307")) { cl <- co[[cn]]$clin; ok <- !is.na(cl$OS.time) & cl$OS.time > 0
  rr <- !is.na(cl$responder)
  rows[[cn]] <- data.table(Cohort = cn, Role = role[[cn]], Platform = plat[[cn]], `n analysed` = sprintf("%d (response %d)", sum(ok), sum(rr)),
    Endpoint = "Response (CR/PR vs SD/PD); OS", Events = sprintf("%d responders; %d deaths", sum(cl$responder[rr] == 1), sum(cl$OS[ok])),
    `Median follow-up, months` = medfu(cl$OS.time[ok], cl$OS[ok]), `Age, median (IQR)` = if ("age" %in% names(cl)) agef(cl$age) else "not available", `Male, n (%)` = malef(cl$sex),
    `Stage / T category` = "metastatic or locally advanced", Grade = "not used", `Missing values` = miss(cl, intersect(c("age", "sex", "TMB", "tmb", "IC"), names(cl)))) }
cl <- co$GSE87304$clin
rows$GSE87304 <- data.table(Cohort = "GSE87304", Role = role[["GSE87304"]], Platform = plat[["GSE87304"]], `n analysed` = nrow(cl), Endpoint = "none (subtype, clinical T)", Events = "—",
  `Median follow-up, months` = "—", `Age, median (IQR)` = agef(cl$age), `Male, n (%)` = malef(cl$sex), `Stage / T category` = tab(cl$Tstage), Grade = "not available",
  `Missing values` = miss(cl, c("age", "sex", "Tstage")))
out <- rbindlist(rows[c("TCGA", "GSE31684", "GSE48075", "GSE32894", "GSE13507_all", "UROMOL", "IMvigor210", "GSE176307", "GSE87304")], fill = TRUE)
out[] <- lapply(out, as.character)
# 原始文獻的收案場域、設計、期間、檢體、治療、納入條件（cohort_source_details：subagent 自原始論文與 GEO／ArrayExpress 紀錄抽取，原文未寫者為 not reported）
src <- fread("results/tables/supplement/cohort_source_details_20261004.csv", encoding = "UTF-8")
src <- src[, .(Cohort = cohort, Setting = setting, Design = design, `Enrolment period` = enrolment_period, Specimen = specimen, Treatment = treatment, `Eligibility (original study)` = inclusion_criteria)]
out <- merge(out, src, by = "Cohort", all.x = TRUE, sort = FALSE)
setcolorder(out, c("Cohort", "Role", "Setting", "Design", "Enrolment period", "Eligibility (original study)", "Specimen", "Treatment", "Platform"))
fwrite(out, sprintf("results/tables/supplement/TableS_cohorts_%s.csv", date))
print(out[, 1:8])
