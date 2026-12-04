# 路線 F Step F8：敏感度分析（凍結計畫 v4 第六節 6.1–6.18；附錄 B 09）
# 用法：Rscript --encoding=UTF-8 scripts/09_sensitivity.R <cancer: bladder|kidney> <out_date> [versions=all] [nset=1000] [ncore=14] [step4_date=20261104] [step3_date=20261106]
#   versions：all（主判定重用 05 的隨機組結果，加全部適用於該癌別的 6.x）或逗號分隔的版本編號（例 "6.1,6.11"）；main_check 為流程自檢：以本腳本重跑主版本（含隨機組）並與 04、05 逐欄比對。
# 讀：凍結世代物件（保留世代的表現量、終點、分期）、歸屬表（主版 m；門檻版 m40、m60；確認資料集版 mg／mk）、隨機池（HGNC 版，三個門檻各一欄）、單細胞每基因每大類表（6.6、6.7 的池重歸屬）、
#     成分效度摘要（6.10）、路線 C／D 旗標與範圍表（合格世代）、04 的 summary（主判定）、05 的隨機組表 rds 與逐組長表（重用）、meta-PCNA 基因（6.8）、MCP-counter 標記集（6.3）。
# 每個版本：依該版本的歸屬／成分規則重建成分與層 → 合格世代 ∩ 3.4 可評世代 → pooled 三模型與 4.3 判定（真實 signature）→ N4／N5 隨機組（結構與主版相同且池不變者重用 05 的隨機組；否則以 seed 2026 重抽）→ 虛擬面板 → 判定。
# 穩健判準（第六節）：F-H1a、F-H1b 各自在適用版本中與主判定相同的版本數 ≥ ceiling(0.8 × 適用數)。
# 輸出：results/step9_versions_<cancer>_<date>.csv     每版本一列：規格、分母、觀察數、N4／N5 面板分布、判定、與主判定是否相同
#       results/step9_judgement_<cancer>_<date>.csv    每版本 × 空分布 × 分層 × 統計量（格式同 05 的 step3_judgement）
#       results/step9_summary_<cancer>_<date>.csv      每版本 × signature：層、K、世代、可估計、M0 HR、LRT、對立、次型、部分對立、不排共線、隨機組是否重用
#       results/step9_panels_<cancer>_<date>.csv       每版本 × 空分布 × 分層 × 面板
#       results/step9_null_sets_<cancer>_<version>_<date>.csv  各版本逐組長表（不進 git）
#       results/step9_robust_<cancer>_<date>.csv       穩健判準
#       results/step9_harrell_<cancer>_<date>.csv      6.15：Harrell C 合併、整體訊號分層格的變動
#       results/step9_inputs_<cancer>_<date>.csv       輸入檔 md5
set.seed(2026)
t_start <- Sys.time()
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; odate <- args[2]
VERS <- if (length(args) >= 3) args[3] else "all"
NSET <- if (length(args) >= 4) as.integer(args[4]) else 1000L
NCORE <- if (length(args) >= 5) as.integer(args[5]) else 14L
s4date <- if (length(args) >= 6) args[6] else "20261104"
s3date <- if (length(args) >= 7) args[7] else "20261106"
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R")
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_models.R")
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_null.R")
options(width = 230)
cfg <- rf_cfg(cancer)
out <- function(stem, ext = "csv") file.path(RF, "results", sprintf("%s_%s_%s.%s", stem, cancer, odate, ext))
PLAN_DENOM <- c(bladder = 27, kidney = 35)[[cancer]]
VALID_A <- RF_VALID_A[[cancer]]
REF_CLS <- c("lymphoid", "myeloid", "stromal", "endothelial", "proliferation")

## ---- 輸入檔 ----
att_file <- function(tag) file.path(RF, "data/processed", sprintf("gene_attribution_%s_%s.csv", cancer, tag))
confirm_tag <- c(bladder = "20261103mg", kidney = "20261103mk")[[cancer]]
pool_file <- file.path(RF, "data/processed", sprintf("pool_attribution_%s_hgnc_%s.csv", cancer, RF_FREEZE_DATE))
lay_file <- file.path(RF, "results", sprintf("step1_layers_%s_%s.csv", cancer, RF_FREEZE_DATE))
elig_file <- file.path(RF, "results", sprintf("step1_eligible_cohorts_%s.csv", RF_FREEZE_DATE))
val_file <- file.path(RF, "results", sprintf("step1_component_validity_summary_%s_%s.csv", cancer, RF_FREEZE_DATE))
lst_file <- file.path(RF, "data/reference", sprintf("signature_list_F_%s.csv", RF_FREEZE_DATE))
sc_main_file <- file.path(RF, "data/processed", c(bladder = "sc_gene_by_class_bladder_Chen2020_20261103.csv", kidney = "sc_gene_by_class_kidney_Li2022_20261103.csv")[[cancer]])
sc_conf_file <- file.path(RF, "data/processed", c(bladder = "sc_gene_by_class_bladder_Gouin2021_20261103.csv", kidney = "sc_gene_by_class_kidney_Krishna2021_20261103.csv")[[cancer]])
s4_file <- file.path(RF, "results", sprintf("step4_summary_%s_%s.csv", cancer, s4date))
ns3_file <- file.path(RF, "results", sprintf("step3_null_sets_%s_%s.csv", cancer, s3date))
sets_file <- file.path(RF, "data/processed", sprintf("step3_random_sets_%s_%s.rds", cancer, s3date))
pcna_file <- file.path(RF_BASE, "companion_project/data/reference/metaPCNA_Venet2011_TableS1.csv")
pcna_map_file <- file.path(RF_BASE, "路線C_benchmark_20260919/results/metapcna_genes_mapped_20260929.csv")   # 路線 C 的對照後符號（膀胱）；腎沿用companion project 直接用 2011 符號
mcp_file <- file.path(RF_BASE, "companion_project_2/data/reference/MCPcounter_genes_20261005.txt")
if (cancer == "bladder") { flags_file <- file.path(RF_BASE, "路線C_benchmark_20260919/signatures/cohort_overlap_flags_20260929.csv"); scope_file <- file.path(RF_BASE, "路線C_benchmark_20260919/results/signature_scope_20260929.csv") } else { flags_file <- file.path(RF_BASE, "companion_project/signatures/cohort_overlap_flags_20261011.csv"); scope_file <- NA }
all_inputs <- c(cfg$cohorts, att_file("20261103m"), att_file("20261103m40"), att_file("20261103m60"), att_file(confirm_tag), pool_file, lay_file, elig_file, val_file, lst_file, sc_main_file, sc_conf_file, s4_file, ns3_file, sets_file, pcna_file, pcna_map_file, mcp_file, flags_file, scope_file)
all_inputs <- all_inputs[!is.na(all_inputs)]
man <- fread(RF_MANIFEST); rel <- function(p) sub(paste0("^", RF, "/"), "", gsub("\\\\", "/", p))
in_man <- all_inputs[rel(all_inputs) %in% man$path]
rf_md5_check(in_man)
rf_lg("凍結清單外的輸入檔（md5 記入 inputs）：", paste(basename(setdiff(all_inputs, in_man)), collapse = ", "))
fwrite(data.table(file = all_inputs, in_freeze_manifest = all_inputs %in% in_man, md5 = unname(tools::md5sum(all_inputs))), out("step9_inputs"))

## ---- 版本規格（第六節）----
V <- function(id, label, hyp, in_denom, att = "m", pool = "attribution", min_named = 2L, drop_nominal = FALSE, center_only = FALSE, resid_pcna = FALSE,
              adjust_stage = TRUE, cohort_filter = "none", judge = "opposing", pct = 0.95, subset = "all", stratum = "all", needs_null = TRUE, reuse_main_null = FALSE)
  list(id = id, label = label, hyp = hyp, in_denom = in_denom, att = att, pool = pool, min_named = min_named, drop_nominal = drop_nominal, center_only = center_only, resid_pcna = resid_pcna,
       adjust_stage = adjust_stage, cohort_filter = cohort_filter, judge = judge, pct = pct, subset = subset, stratum = stratum, needs_null = needs_null, reuse_main_null = reuse_main_null)
SPECS <- list(
  main = V("main", "主判定（重用 04、05 結果）", "F-H1a;F-H1b", FALSE, needs_null = FALSE, reuse_main_null = TRUE),
  main_check = V("main_check", "流程自檢：主版本以本腳本重跑（含隨機組），與 04、05 比對", "check", FALSE),
  `6.1` = V("6.1", "只置中分數（基因層不除以標準差）", "F-H1a;F-H1b", TRUE, center_only = TRUE),
  `6.2` = V("6.2", "具名成分最少基因數 3", "F-H1a;F-H1b", TRUE, min_named = 3L),
  `6.3` = V("6.3", "標記集歸屬（MCP-counter 加 meta-PCNA；只描述）", "descriptive", FALSE, att = "marker", pool = "marker"),
  `6.4` = V("6.4", "歸屬門檻 40%／0.5（池同步重建）", "F-H1a;F-H1b", TRUE, att = "20261103m40", pool = "attribution_40_0.5"),
  `6.5` = V("6.5", "歸屬門檻 60%／1.5（池同步重建）", "F-H1a;F-H1b", TRUE, att = "20261103m60", pool = "attribution_60_1.5"),
  `6.6` = V("6.6", sprintf("確認資料集歸屬（%s；池同步重歸屬）", c(bladder = "Gouin 2021", kidney = "Krishna 2021")[[cancer]]), "F-H1a;F-H1b", TRUE, att = confirm_tag, pool = "sc_confirm"),
  `6.7` = V("6.7", "增殖不優先（meta-PCNA 基因依單細胞歸屬；池同步）", "F-H1a;F-H1b", TRUE, att = "noprolif", pool = "noprolif"),
  `6.8` = V("6.8", "meta-PCNA 殘差化（S 與各成分在分析樣本內對增殖指數 OLS 殘差；隨機組同步）", "F-H1a;F-H1b", TRUE, resid_pcna = TRUE),
  `6.9` = V("6.9", "腎不含 RECA-EU", "F-H1a;F-H1b", TRUE, cohort_filter = "noreca"),
  `6.10` = V("6.10", "排除名義成分（有參考的具名成分未通過 3.2 效度者併入殘餘；層重判）", "F-H1a;F-H1b", TRUE, drop_nominal = TRUE),
  `6.11` = V("6.11", "未校正分期（樣本同主分析）", "F-H1a;F-H1b", TRUE, adjust_stage = FALSE),
  `6.12` = V("6.12", "膀胱只用 MIBC 層（GSE31684、GSE48075）", "F-H1a;F-H1b", TRUE, cohort_filter = "mibc"),
  `6.13` = V("6.13", "判準第 1 項只要求方向相反（部分對立）", "F-H1a;F-H1b", TRUE, judge = "partial_opposing", needs_null = FALSE, reuse_main_null = TRUE),
  `6.14` = V("6.14", "不套用第 4 項共線排除", "F-H1a;F-H1b", TRUE, judge = "opposing_nocollin", needs_null = FALSE, reuse_main_null = TRUE),
  `6.15` = V("6.15", "Harrell C 取代 Uno C（只影響整體訊號分層）", "stratification", FALSE, needs_null = FALSE, reuse_main_null = TRUE),
  `6.16` = V("6.16", "面板第 97.5 百分位", "F-H1a;F-H1b", TRUE, pct = 0.975, needs_null = FALSE, reuse_main_null = TRUE),
  `6.17` = V("6.17", "全部具名成分皆同號的 signature 子集（殘餘不計）", "F-H1b", TRUE, subset = "samesign", needs_null = FALSE, reuse_main_null = TRUE),
  `6.18` = V("6.18", "層 A 全部（非只有效子集）於 N4", "F-H1b layer A (descriptive)", FALSE, stratum = "A", needs_null = FALSE, reuse_main_null = TRUE))
if (cancer == "bladder") SPECS[["6.9"]] <- NULL else SPECS[["6.12"]] <- NULL
DENOM <- list(`F-H1a` = setdiff(c("6.1", "6.2", "6.4", "6.5", "6.6", "6.7", "6.8", "6.9", "6.10", "6.11", "6.12", "6.13", "6.14", "6.16"), if (cancer == "bladder") "6.9" else "6.12"))
DENOM[["F-H1b"]] <- c(DENOM[["F-H1a"]], "6.17")
run_ids <- if (VERS == "all") setdiff(names(SPECS), "main_check") else strsplit(VERS, ",")[[1]]
stopifnot(all(run_ids %in% names(SPECS)))
rf_lg(cancer, "| 版本：", paste(run_ids, collapse = " "), "| nset:", NSET, "| ncore:", NCORE)

## ---- 共用資料 ----
lst <- fread(lst_file)[cancer == cfg$cancer, signature_id]
S4 <- fread(s4_file); E4 <- S4[estimable == TRUE]
if (nrow(E4) != PLAN_DENOM) stop("04 分母與凍結計畫不一致")
LAY <- fread(lay_file); VAL <- fread(val_file)
pool0 <- fread(pool_file); pool0[, gene := toupper(gene)]; pool0[, gene_used := toupper(gene_used)]
pcna <- unique(toupper(fread(pcna_file)[[1]]))
pcna_map <- if (cancer == "bladder") unique(toupper(fread(pcna_map_file)$symbol)) else pcna
read_sc <- function(f) { sc <- fread(f); sc[, gene := toupper(gene)]; sc <- sc[!duplicated(gene)]; sc }
SC_MAIN <- read_sc(sc_main_file); SC_CONF <- read_sc(sc_conf_file)
mcp <- fread(mcp_file); setnames(mcp, 1:2, c("gene", "pop")); mcp[, gene := toupper(gene)]
BIG6 <- c("T cells" = "lymphoid", "CD8 T cells" = "lymphoid", "Cytotoxic lymphocytes" = "lymphoid", "NK cells" = "lymphoid", "B lineage" = "lymphoid",
          "Monocytic lineage" = "myeloid", "Myeloid dendritic cells" = "myeloid", "Neutrophils" = "myeloid", "Fibroblasts" = "stromal", "Endothelial cells" = "endothelial")
MARKER <- setNames(BIG6[mcp$pop], mcp$gene)

## 單細胞歸屬規則（與 02b／02g 相同：meta-PCNA 優先 → 增殖；某類 mean 占五類總和 ≥ share 且 log2FC ≥ lfc → 該類；否則非特異；不在表或全 0 → 未偵測）
SC_CLASSES <- c("lymphoid", "myeloid", "stromal", "endothelial", "tumor_epithelial")
sc_attr <- function(genes, SC, share_thr = 0.5, lfc_thr = 1, pcna_set = pcna) {
  M <- as.matrix(SC[, paste0("mean_", SC_CLASSES), with = FALSE]); rownames(M) <- SC$gene
  vapply(genes, function(g) {
    if (g %in% pcna_set) return("proliferation")
    if (!g %in% rownames(M)) return("not_detected")
    m <- M[g, ]; tot <- sum(m); if (tot <= 0) return("not_detected")
    k <- which.max(m); share <- m[k] / tot; rest <- mean(m[-k]); lfc <- log2((m[k] + 1e-3) / (rest + 1e-3))
    if (share >= share_thr && lfc >= lfc_thr) SC_CLASSES[k] else "nonspecific" }, character(1), USE.NAMES = FALSE)
}
marker_attr <- function(genes) { a <- unname(MARKER[genes]); a[is.na(a)] <- "nonspecific"; a[genes %in% pcna] <- "proliferation"; a }
## 自我檢查：R 版規則重現 02g 的池歸屬與 02b 的主歸屬表
chk_pool <- sc_attr(pool0$gene_used, SC_MAIN); chk_pool[pool0$gene %in% pcna] <- "proliferation"
rf_lg("自我檢查：R 版單細胞規則 vs 02g 池歸屬一致", sum(chk_pool == pool0$attribution), "/", nrow(pool0))
if (!all(chk_pool == pool0$attribution)) stop("池歸屬規則重現失敗")

## 歸屬表（版本）
load_att <- function(tag) { a <- fread(att_file(tag), colClasses = list(character = "pmid")); a <- a[signature_id %in% lst & !is.na(coefficient)]; a[, gene := toupper(gene)]; a[, gene_used := toupper(gene_used)]; a[, .(signature_id, gene, gene_used, coefficient, attribution)] }
ATT_MAIN <- load_att("20261103m")
chk_att <- sc_attr(ATT_MAIN$gene_used, SC_MAIN); chk_att[ATT_MAIN$gene %in% pcna] <- "proliferation"
rf_lg("自我檢查：R 版單細胞規則 vs 02b 主歸屬表一致", sum(chk_att == ATT_MAIN$attribution), "/", nrow(ATT_MAIN))
if (!all(chk_att == ATT_MAIN$attribution)) stop("主歸屬表規則重現失敗")
get_att <- function(sp) {
  if (sp$att == "noprolif") { a <- copy(ATT_MAIN); i <- which(a$attribution == "proliferation"); a[i, attribution := sc_attr(gene_used, SC_MAIN, pcna_set = character(0))]; return(a) }
  if (sp$att == "marker") { a <- copy(ATT_MAIN); a[, attribution := marker_attr(gene_used)]; return(a) }
  if (sp$att == "m") return(copy(ATT_MAIN))
  load_att(sp$att)
}
get_pool <- function(sp) {
  p <- pool0[, .(gene, gene_used)]
  p[, attribution := switch(sp$pool,
    attribution = pool0$attribution, attribution_40_0.5 = pool0$attribution_40_0.5, attribution_60_1.5 = pool0$attribution_60_1.5,
    sc_confirm = { a <- sc_attr(pool0$gene_used, SC_CONF); a[pool0$gene %in% pcna] <- "proliferation"; a },
    noprolif = { a <- pool0$attribution; i <- which(a == "proliferation"); a[i] <- sc_attr(pool0$gene_used[i], SC_MAIN, pcna_set = character(0)); a },
    marker = marker_attr(pool0$gene_used))]
  p
}

## 成分指派（3.3 加版本規則）：具名類別 ≥ min_named 基因；drop_nominal 時有參考的具名成分未通過效度（valid_v3）者併入殘餘；回傳含 comp 欄的歸屬表
comp_assign <- function(d, sp) {
  d <- copy(d); d[, comp := ifelse(attribution %in% RF_NAMED, attribution, "residual")]
  cnt <- d[, .N, by = comp]; d[comp %in% cnt[comp != "residual" & N < sp$min_named, comp], comp := "residual"]
  if (sp$drop_nominal) { v <- VAL[signature_id == d$signature_id[1] & valid_v3 == TRUE, component]; d[comp %in% REF_CLS & !comp %in% v, comp := "residual"] }
  d
}
layer_of <- function(d) { cnt <- d[, .N, by = comp]; named <- cnt[comp != "residual", comp]; n_res <- cnt[comp == "residual", sum(N)]
  list(layer = if (length(named) >= 2) "A" else if (length(named) == 1 && n_res >= 2) "B" else "none", named = sort(named), n_res = n_res,
       samesign = all(d[comp != "residual", .(ss = all(coefficient > 0) || all(coefficient < 0)), by = comp]$ss)) }

## 合格世代（2.2、2.3；與 02f 相同：旗標 independent、範圍一致；各候選世代事件數皆 ≥ 20）
if (cancer == "bladder") {
  fl <- fread(flags_file, colClasses = "character"); FLAG <- dcast(fl, signature_id ~ cohort, value.var = "independence")
  SCOPE <- fread(scope_file, colClasses = "character")
  MIBC <- c("GSE31684", "GSE48075")
  elig_of <- function(sid) { sc <- SCOPE[signature_id == sid, scope_claim]; sc <- if (length(sc)) sc[1] else "all_BLCA"
    cand <- if (sc == "MIBC") MIBC else cfg$holdout; r <- FLAG[signature_id == sid]; if (!nrow(r)) return(character(0)); cand[sapply(cand, function(cn) identical(r[[cn]], "independent"))] }
} else {
  FLAG <- fread(flags_file, colClasses = "character")
  elig_of <- function(sid) { r <- FLAG[signature_id == sid]; if (!nrow(r)) return(character(0)); cfg$holdout[sapply(cfg$holdout, function(cn) identical(r[[cn]], "independent"))] }
}
ELIG <- fread(elig_file)[cancer == cfg$cancer]
chk_e <- sapply(ELIG$signature_id, function(sid) identical(paste(elig_of(sid), collapse = ";"), ELIG[signature_id == sid, eligible_cohorts]))
rf_lg("自我檢查：合格世代重現 02f", sum(chk_e), "/", length(chk_e)); if (!all(chk_e)) stop("合格世代規則重現失敗")

## 世代：保留世代的表現量、Z（z 與只置中兩版）、存活、增殖指數
co <- readRDS(cfg$cohorts)
EX <- lapply(co[cfg$holdout], function(x) { M <- as.matrix(x$expr); rownames(M) <- toupper(rownames(M)); M })
SURV <- setNames(lapply(cfg$holdout, function(cn) rf_surv_cohort(cancer, cn, co)), cfg$holdout)
rm(co); invisible(gc())
rf_crow <- function(m) { m <- as.matrix(m); rownames(m) <- toupper(rownames(m)); s <- apply(m, 1, sd); m <- m[is.finite(s) & s > 0, , drop = FALSE]; m - rowMeans(m) }   # 6.1：只置中
Z_Z <- lapply(EX, rf_zrow); Z_C <- lapply(EX, rf_crow)
Zrows <- lapply(Z_Z, rownames)
univ <- unique(pool0$gene)
for (cn in cfg$holdout) if (!all(univ %in% Zrows[[cn]])) stop("池基因在世代 ", cn, " 不全可測")
## 增殖指數（路線 C metapcna 模式：Venet 2011 基因世代內 z 後樣本中位數；不剔除 signature 自身基因）
PC <- lapply(EX, function(M) { g <- intersect(pcna_map, rownames(M)); z <- rf_zrow(M[g, , drop = FALSE]); apply(z, 2, median) })
rf_lg("增殖指數基因數：", paste(sprintf("%s %d", names(PC), sapply(cfg$holdout, function(cn) length(intersect(pcna_map, rownames(EX[[cn]]))))), collapse = "; "))
resid_post <- function(d, comps) { for (cn in unique(as.character(d$cohort))) { i <- which(d$cohort == cn); Q <- qr(cbind(1, PC[[cn]][d$sample[i]])); for (v in c("S", comps)) d[i, (v) := qr.resid(Q, d[[v]][i])] }; d }

## 05 的隨機組表與逐組長表（重用）
SETS0 <- readRDS(sets_file); NS0 <- fread(ns3_file, na.strings = c("", "NA"))   # 05 的空字串為 NA（次型、被追蹤的對）
rf_lg("05 隨機組表：", length(SETS0), "signatures ×", ncol(SETS0[[1]]$N4), "位置；逐組長表", nrow(NS0), "列")
if (NSET > nrow(SETS0[[1]]$N4)) stop("nset 大於 05 的組數")

## ---- 面板與判定（與 05 相同的統計量與欄位）----
STRATA <- c(all = "all", A = "stratum_A", B = "stratum_B", validA = "stratum_V", samesign = "stratum_S")
STATS <- c("opposing", "a_summation", "b_masking", "partial_opposing", "opposing_nocollin")
count_stat <- function(x, s) x[get(s) == TRUE, .(opposing = sum(opposing), a_summation = sum(opposing & subtype == "a_summation", na.rm = TRUE), b_masking = sum(opposing & subtype == "b_masking", na.rm = TRUE),
                                               partial_opposing = sum(partial_opposing), opposing_nocollin = sum(opposing_nocollin), inestimable = sum(!estimable), n_signatures = .N), by = .(null, set)]
obs_stat <- function(E, s) { x <- E[get(s) == TRUE]
  data.table(stratum = s, statistic = STATS, n_signatures = nrow(x), observed = c(sum(x$opposing), sum(x$opposing & x$subtype == "a_summation", na.rm = TRUE), sum(x$opposing & x$subtype == "b_masking", na.rm = TRUE), sum(x$partial_opposing), sum(x$opposing_nocollin))) }
## NS：逐組長表（含 null、set、estimable、opposing、subtype、partial_opposing、opposing_nocollin、各分層旗標）；E：真實 signature 表（同欄位加 all）
judge_version <- function(NS, E, vid) {
  NS <- copy(NS); E <- copy(E); NS[, all := TRUE]; E[, all := TRUE]
  for (s in c("stratum_A", "stratum_B", "stratum_V", "stratum_S")) { if (!s %in% names(NS)) NS[, (s) := FALSE]; if (!s %in% names(E)) E[, (s) := FALSE] }
  PAN <- rbindlist(lapply(names(STRATA), function(s) { x <- count_stat(NS, STRATA[[s]]); if (!nrow(x)) return(NULL); x[, stratum := s]; x }))
  OBS <- rbindlist(lapply(names(STRATA), function(s) { o <- obs_stat(E, STRATA[[s]]); o[, stratum := s]; o }))
  PANL <- melt(PAN, id.vars = c("null", "stratum", "set", "n_signatures"), measure.vars = STATS, variable.name = "statistic", value.name = "count")
  JUD <- merge(PANL[, .(n_panels = .N, mean = mean(count), sd = sd(count), p5 = quantile(count, .05), p50 = quantile(count, .5), p95 = quantile(count, .95), p975 = quantile(count, .975), max = max(count),
                        P_ge1 = mean(count >= 1), P_ge2 = mean(count >= 2)), by = .(null, stratum, statistic)], OBS[, .(stratum, statistic, n_signatures, observed)], by = c("stratum", "statistic"))
  PO <- merge(PANL, OBS[, .(stratum, statistic, observed)], by = c("stratum", "statistic"))
  JUD <- merge(JUD, PO[, .(P_ge_obs = mean(count >= observed)), by = .(null, stratum, statistic)], by = c("null", "stratum", "statistic"))
  JUD[, supported_p95 := observed > p95]; JUD[, supported_p975 := observed > p975]
  JUD[, version := vid]; PAN[, version := vid]
  setcolorder(JUD, c("version", "null", "stratum", "statistic", "n_signatures", "observed")); setcolorder(PAN, c("version", "null", "stratum", "set"))
  list(JUD = JUD, PAN = PAN)
}
## 真實 signature 的分層旗標
add_strata <- function(E) { E[, stratum_A := layer == "A"]; E[, stratum_B := layer == "B"]; E[, stratum_V := signature_id %in% VALID_A]; if (!"stratum_S" %in% names(E)) E[, stratum_S := FALSE]; E }

## ---- 主版本（重用 04、05）----
E_MAIN <- E4[, .(signature_id, layer, K, comps, cohorts, k, n, events, estimable, m0_hr_sd, m0_hr_lo, m0_hr_hi, lrt_p, opposing, tracked_pair, subtype, partial_opposing, opposing_nocollin, max_abs_r_within, max_vif, overall_signal, signal_cell, pooled_c)]
## 6.17 子集：全部具名成分皆同號（以主歸屬表判）
SS <- sapply(E_MAIN$signature_id, function(sid) layer_of(comp_assign(ATT_MAIN[signature_id == sid], SPECS$main))$samesign)
E_MAIN[, stratum_S := SS[signature_id]]; E_MAIN <- add_strata(E_MAIN)
NS_MAIN <- merge(NS0[, .(signature_id, null, set, estimable, opposing, subtype, partial_opposing, opposing_nocollin, lrt_p, status)], E_MAIN[, .(signature_id, layer, stratum_A, stratum_B, stratum_V, stratum_S)], by = "signature_id")
rf_lg("主版本：分母", nrow(E_MAIN), "| 層 A", sum(E_MAIN$stratum_A), "| 層 B", sum(E_MAIN$stratum_B), "| 有效子集", sum(E_MAIN$stratum_V), "| 同號子集（6.17）", sum(E_MAIN$stratum_S))

## ---- 版本執行（重算真實 signature 與隨機組）----
need_cluster <- any(sapply(run_ids, function(v) SPECS[[v]]$needs_null))
if (need_cluster) { CL <- parallel::makeCluster(NCORE)
  invisible(parallel::clusterEvalQ(CL, { source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R"); source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_models.R"); source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_null.R"); NULL })) }
run_version <- function(sp) {
  vid <- sp$id; t0 <- Sys.time()
  ATT <- get_att(sp); Zl <- if (sp$center_only) Z_C else Z_Z
  post <- if (sp$resid_pcna) resid_post else NULL
  sids <- sort(unique(ATT$signature_id))
  rows <- list(); ST <- list(); CS <- list(); EPV <- list()
  for (sid in sids) {
    d <- comp_assign(ATT[signature_id == sid], sp); L <- layer_of(d)
    base <- data.table(version = vid, signature_id = sid, layer = L$layer, n_genes = nrow(d), K = uniqueN(d$comp), comps = paste(unique(d$comp), collapse = ";"), named = paste(L$named, collapse = ";"), samesign = L$samesign)
    if (L$layer == "none") { rows[[sid]] <- cbind(base, data.table(status = "not_applicable", estimable = FALSE)); next }
    ec <- elig_of(sid)
    if (sp$cohort_filter == "mibc") ec <- intersect(ec, MIBC)
    if (sp$cohort_filter == "noreca") ec <- setdiff(ec, "RECA")
    if (!length(ec)) { rows[[sid]] <- cbind(base, data.table(status = "no_eligible_cohort", estimable = FALSE)); next }
    dsc <- copy(d)[, attribution := comp]   # 讓 rf_build_scores 的成分與本版本規則一致（原歸屬保留在 d$attribution 供 N4 配對）
    B <- rf_build_scores(dsc, Zl, ec, sid)
    cs <- ec[B$log[match(ec, cohort), status] == "ok"]; k <- length(cs); K <- length(B$comps)
    base[, `:=`(eligible_cohorts = paste(ec, collapse = ";"), cohorts = paste(cs, collapse = ";"), k = k, exit_cohorts = paste(B$log[status != "ok", paste0(cohort, ":", status)], collapse = ";"))]
    if (k == 0) { rows[[sid]] <- cbind(base, data.table(status = "no_evaluable_cohort", estimable = FALSE)); next }
    epv_req <- 10 * (K + k); ev_pub <- sum(cfg$events[cs])
    if (ev_pub < epv_req) { rows[[sid]] <- cbind(base, data.table(status = "epv_published", estimable = FALSE, epv_required = epv_req, events_published = ev_pub)); next }
    P <- rf_pool_data(B$df, SURV, cs, B$comps); dd <- P$d; if (!is.null(post)) dd <- post(dd, B$comps)
    R <- rf_models(dd, B$comps, if (sp$adjust_stage) P$covs else character(0), do_zph = TRUE)
    est <- isTRUE(sum(dd$e) >= epv_req) && R$M0$ok && R$M2$ok
    J <- rf_judge(R, B$comps); m0 <- R$M0$tab
    rows[[sid]] <- cbind(base, data.table(status = if (est) "ok" else if (!isTRUE(sum(dd$e) >= epv_req)) "epv" else "nonconvergence", estimable = est, epv_required = epv_req, events_published = ev_pub,
      n = R$n, events = R$events, m0_hr_sd = m0$hr_sd, m0_hr_lo = m0$hr_lo, m0_hr_hi = m0$hr_hi, lrt_p = R$lrt_p, max_abs_r_within = max(abs(R$r_within[upper.tri(R$r_within)])), max_vif = max(R$vif),
      zph_M2 = R$zph_M2, n_pairs_item1 = J$n_item1, n_pairs_qualifying = J$n_qual, opposing = if (est) J$opposing else NA, tracked_pair = J$tracked, subtype = J$subtype,
      partial_opposing = if (est) J$partial_opposing else NA, opposing_nocollin = if (est) J$opposing_nocollin else NA))
    if (est) { ST[[sid]] <- rf_sig_struct(d); CS[[sid]] <- cs; EPV[[sid]] <- epv_req }
  }
  SUMM <- rbindlist(rows, fill = TRUE); E <- SUMM[estimable == TRUE]; E[, stratum_S := samesign]; E <- add_strata(E)
  rf_lg(sprintf("[%s] %s | 可套用 %d | 分母 %d（層 A %d、層 B %d）| 觀察對立 %d | 部分對立 %d | 不排共線 %d", vid, sp$label, sum(SUMM$layer != "none"), nrow(E), sum(E$stratum_A), sum(E$stratum_B), sum(E$opposing), sum(E$partial_opposing), sum(E$opposing_nocollin)))
  if (!sp$needs_null || !nrow(E)) return(list(SUMM = SUMM, E = E, NS = NULL))
  ## 隨機組：結構與主版相同且池不變者重用 05；否則 seed 2026 重抽（依 signature id 排序，依序 N4 基因、N5 基因、N4 遮蔽、N5 遮蔽）
  pool <- get_pool(sp); Zp <- lapply(Zl, function(Z) Z[univ, , drop = FALSE])
  same_pool <- sp$pool == "attribution"
  set.seed(2026); SETS <- list(); reuse <- c()
  for (sid in sort(E$signature_id)) {
    st <- ST[[sid]]; st0 <- SETS0[[sid]]$st
    can_reuse <- same_pool && !is.null(st0) && identical(st$comp, st0$comp) && identical(st$coef, st0$coef) && identical(st$pos_class, st0$pos_class) && identical(st$genes, st0$genes)
    reuse[sid] <- can_reuse
    if (can_reuse) { G4 <- SETS0[[sid]]$N4[seq_len(NSET), , drop = FALSE]; G5 <- SETS0[[sid]]$N5[seq_len(NSET), , drop = FALSE]; O4 <- SETS0[[sid]]$ord_N4[seq_len(NSET)]; O5 <- SETS0[[sid]]$ord_N5[seq_len(NSET)] }
    else { G4 <- tryCatch(rf_draw_sets(st, pool, "N4", NSET), error = function(err) { rf_lg("  N4 不可抽（", sid, "）：", conditionMessage(err)); NULL }); G5 <- rf_draw_sets(st, pool, "N5", NSET); O4 <- rf_draw_mask_orders(st, NSET); O5 <- rf_draw_mask_orders(st, NSET) }
    SETS[[sid]] <- list(signature_id = sid, cs = CS[[sid]], epv_req = EPV[[sid]], st = st, N4 = G4, N5 = G5, ord_N4 = O4, ord_N5 = O5, m = rf_missing_counts(st, Zrows, cfg$holdout))
  }
  SUMM[, reused_sets := reuse[signature_id]]
  rf_lg(sprintf("[%s] 隨機組：重用 05 %d、重抽 %d", vid, sum(reuse), sum(!reuse)))
  CH <- 250L; chunks <- split(seq_len(NSET), ceiling(seq_len(NSET) / CH))
  tasks <- list(); for (sid in names(SETS)) for (nl in c("N4", "N5")) { if (is.null(SETS[[sid]][[nl]])) next; for (ci in seq_along(chunks)) tasks[[length(tasks) + 1]] <- list(sid = sid, null = nl, idx = chunks[[ci]]) }
  ADJ <- sp$adjust_stage; POST <- post
  run_task <- function(tk) { S <- SETS[[tk$sid]]; st <- S$st; G <- S[[tk$null]]; ORD <- S[[paste0("ord_", tk$null)]]
    rbindlist(lapply(tk$idx, function(i) { df <- rf_null_scores(G[i, ], st, ORD[[i]], S$m, Zp, S$cs)
      cbind(data.table(signature_id = tk$sid, null = tk$null, set = i), rf_null_eval(df, SURV, S$cs, st, S$epv_req, adjust_stage = ADJ, post = POST)) }), fill = TRUE) }
  parallel::clusterExport(CL, c("SETS", "Zp", "SURV", "PC", "ADJ", "POST", "run_task"), envir = environment())
  NS <- rbindlist(parallel::parLapplyLB(CL, tasks, run_task), fill = TRUE)
  NS <- merge(NS, E[, .(signature_id, layer, stratum_A, stratum_B, stratum_V, stratum_S)], by = "signature_id"); NS[, version := vid]; setorder(NS, null, signature_id, set)
  fwrite(NS, file.path(RF, "results", sprintf("step9_null_sets_%s_%s_%s.csv", cancer, vid, odate)))
  rf_lg(sprintf("[%s] 隨機組評估完成：%d 組 | 不可估計 %d | 耗時 %.1f 分", vid, nrow(NS), sum(!NS$estimable), as.numeric(difftime(Sys.time(), t0, units = "mins"))))
  list(SUMM = SUMM, E = E, NS = NS)
}

## ---- 執行 ----
SUMM_ALL <- list(); JUD_ALL <- list(); PAN_ALL <- list(); VROWS <- list(); HARRELL <- NULL
for (vid in run_ids) {
  sp <- SPECS[[vid]]
  if (sp$reuse_main_null) { E <- copy(E_MAIN); NS <- copy(NS_MAIN); SUMM <- copy(E_MAIN)[, version := vid]; setcolorder(SUMM, "version") }
  else { res <- run_version(sp); SUMM <- res$SUMM; E <- res$E; NS <- res$NS }
  SUMM_ALL[[vid]] <- SUMM
  if (sp$subset == "samesign") { E <- E[stratum_S == TRUE]; NS <- NS[stratum_S == TRUE] }
  if (!is.null(NS) && nrow(E)) { JP <- judge_version(NS, E, vid); JUD_ALL[[vid]] <- JP$JUD; PAN_ALL[[vid]] <- JP$PAN }
  ## 版本列：用該版本的統計量與百分位，N5（F-H1a）與 N4（F-H1b）
  J <- JUD_ALL[[vid]]
  Es <- if (sp$stratum == "all") E else E[get(STRATA[[sp$stratum]]) == TRUE]
  vrow <- data.table(version = vid, label = sp$label, hypotheses = sp$hyp, in_robust_denominator = sp$in_denom, statistic = sp$judge, percentile = sp$pct, stratum = sp$stratum, subset = sp$subset,
                     n_applicable = if (sp$reuse_main_null) NA_integer_ else sum(SUMM$layer != "none"), n_denominator = nrow(Es), n_layer_A = sum(Es$stratum_A), n_layer_B = sum(Es$stratum_B),
                     observed = if (nrow(Es)) sum(Es[[sp$judge]], na.rm = TRUE) else NA_integer_)
  for (nl in c("N5", "N4")) { j <- if (is.null(J)) NULL else J[null == nl & stratum == sp$stratum & statistic == sp$judge]
    if (is.null(j) || !nrow(j)) { vrow[, paste0(nl, c("_p50", "_p95", "_p975", "_max", "_mean", "_P_ge_obs", "_supported")) := list(NA_real_, NA_real_, NA_real_, NA_integer_, NA_real_, NA_real_, NA)]; next }
    vrow[, paste0(nl, c("_p50", "_p95", "_p975", "_max", "_mean", "_P_ge_obs")) := list(j$p50, j$p95, j$p975, j$max, j$mean, j$P_ge_obs)]
    vrow[, paste0(nl, "_supported") := if (sp$pct == 0.975) j$supported_p975 else j$supported_p95] }
  if (!is.null(NS)) vrow[, `:=`(null_sets = nrow(NS), null_inestimable = sum(!NS$estimable), n_reused_sets = if ("reused_sets" %in% names(SUMM)) sum(SUMM$reused_sets, na.rm = TRUE) else NA_integer_)]
  VROWS[[vid]] <- vrow
  ## 6.15：Harrell C 合併取代 Uno C（只影響整體訊號分層）
  if (vid == "6.15") {
    SC <- readRDS(file.path(RF, "data/processed", sprintf("step2_component_scores_%s_20261103.rds", cancer)))
    hb <- function(t, e, s, B = 1000, seed = 2026) { C <- rf_harrell(t, e, s); set.seed(seed); v <- replicate(B, { i <- sample(length(t), replace = TRUE); tryCatch(rf_harrell(t[i], e[i], s[i]), error = function(err) NA_real_) }); q <- quantile(v, c(.025, .975), na.rm = TRUE); c(C, q) }
    HARRELL <- rbindlist(lapply(E_MAIN$signature_id, function(sid) { cs <- strsplit(E_MAIN[signature_id == sid, cohorts], ";")[[1]]; comps <- strsplit(E_MAIN[signature_id == sid, comps], ";")[[1]]
      P <- rf_pool_data(SC[[sid]]$df, SURV, cs, comps); dd <- P$d
      hc <- rbindlist(lapply(cs, function(cn) { x <- dd[cohort == cn]; h <- hb(x$t, x$e, x$S); data.table(cohort = cn, harrell_c = h[1], lo = h[2], hi = h[3]) }))
      pc <- rf_pool_c(hc$harrell_c, hc$lo, hc$hi); r <- E_MAIN[signature_id == sid]
      ov <- isTRUE(r$m0_hr_lo > 1) && isTRUE(pc$pooled_c >= 0.60)
      data.table(signature_id = sid, layer = r$layer, k = length(cs), pooled_uno_c = r$pooled_c, pooled_harrell_c = pc$pooled_c, harrell_lo = pc$pooled_c_lo, harrell_hi = pc$pooled_c_hi, m0_hr_lo = r$m0_hr_lo,
                 overall_signal_uno = r$overall_signal, overall_signal_harrell = ov, signal_cell_uno = r$signal_cell, signal_cell_harrell = if (r$opposing & !ov) "opposing_no_signal" else if (r$opposing & ov) "opposing_with_signal" else if (ov) "no_opposing_with_signal" else "no_opposing_no_signal") }))
    fwrite(HARRELL, out("step9_harrell"))
    rf_lg(sprintf("[6.15] 整體訊號：Uno %d → Harrell %d；分層格改變 %d", sum(HARRELL$overall_signal_uno), sum(HARRELL$overall_signal_harrell), sum(HARRELL$signal_cell_uno != HARRELL$signal_cell_harrell)))
  }
  ## 流程自檢：與 04、05 比對
  if (vid == "main_check") {
    cmp <- merge(E[, .(signature_id, K, k, cohorts, n, events, m0_hr_sd, lrt_p, opposing, partial_opposing, opposing_nocollin, max_abs_r_within)], E4[, .(signature_id, K4 = K, k4 = k, cohorts4 = cohorts, n4 = n, events4 = events, m0_4 = m0_hr_sd, lrt4 = lrt_p, opp4 = opposing, part4 = partial_opposing, nocol4 = opposing_nocollin, r4 = max_abs_r_within)], by = "signature_id", all = TRUE)
    cat("\n=== 自檢：真實 signature vs 04（分母、K、k、世代、n、事件、M0 HR、LRT p、對立、部分對立、不排共線、最大 |r|）===\n")
    cat("分母相同：", nrow(E) == nrow(E4) && all(E$signature_id %in% E4$signature_id), "| K、k、世代相同：", all(cmp$K == cmp$K4 & cmp$k == cmp$k4 & cmp$cohorts == cmp$cohorts4), "| n、事件相同：", all(cmp$n == cmp$n4 & cmp$events == cmp$events4),
        "| M0 HR 最大差：", signif(max(abs(cmp$m0_hr_sd - cmp$m0_4)), 3), "| LRT p 最大差：", signif(max(abs(cmp$lrt_p - cmp$lrt4), na.rm = TRUE), 3), "| 對立／部分／不排共線相同：", all(cmp$opposing == cmp$opp4 & cmp$partial_opposing == cmp$part4 & cmp$opposing_nocollin == cmp$nocol4), "| |r| 最大差：", signif(max(abs(cmp$max_abs_r_within - cmp$r4)), 3), "\n")
    n5 <- merge(NS[, .(signature_id, null, set, estimable, opposing, subtype, partial_opposing, opposing_nocollin, lrt_p, m0_hr_sd, max_abs_r_within, m2_hr)], NS0[set <= NSET, .(signature_id, null, set, e0 = estimable, o0 = opposing, s0 = subtype, p0 = partial_opposing, c0 = opposing_nocollin, l0 = lrt_p, h0 = m0_hr_sd, r0 = max_abs_r_within, m0 = m2_hr)], by = c("signature_id", "null", "set"))
    cat("=== 自檢：隨機組 vs 05（前", NSET, "組）===\n")
    cat("列數：", nrow(n5), "/", nrow(NS), "| 可估計、對立、次型、部分、不排共線全同：", all(n5$estimable == n5$e0 & n5$opposing == n5$o0 & (is.na(n5$subtype) == is.na(n5$s0)) & (is.na(n5$subtype) | n5$subtype == n5$s0) & n5$partial_opposing == n5$p0 & n5$opposing_nocollin == n5$c0),
        "| LRT p 最大差：", signif(max(abs(n5$lrt_p - n5$l0), na.rm = TRUE), 3), "| M0 HR 最大差：", signif(max(abs(n5$m0_hr_sd - n5$h0), na.rm = TRUE), 3), "| M2 HR 字串全同：", all(n5$m2_hr == n5$m0), "| |r| 最大差：", signif(max(abs(n5$max_abs_r_within - n5$r0), na.rm = TRUE), 3), "\n")
  }
}
if (need_cluster) parallel::stopCluster(CL)

## ---- 彙整與穩健判準 ----
SUMMA <- rbindlist(SUMM_ALL, fill = TRUE); JUDA <- rbindlist(JUD_ALL, fill = TRUE); PANA <- rbindlist(PAN_ALL, fill = TRUE); VT <- rbindlist(VROWS, fill = TRUE)
VT[, cancer := cancer]; setcolorder(VT, "cancer")
ms <- function(col) { v <- VT[version == "main"][[col]]; if (length(v)) v else NA }
main_sup <- list(`F-H1a` = ms("N5_supported"), `F-H1b` = ms("N4_supported"))
VT[, same_as_main_F_H1a := N5_supported == main_sup[["F-H1a"]]]; VT[, same_as_main_F_H1b := N4_supported == main_sup[["F-H1b"]]]
VT[version == "6.17", same_as_main_F_H1a := NA]
ROB <- rbindlist(lapply(c("F-H1a", "F-H1b"), function(h) { ids <- DENOM[[h]]; col <- if (h == "F-H1a") "same_as_main_F_H1a" else "same_as_main_F_H1b"
  x <- VT[version %in% ids]; n_ran <- nrow(x); n_same <- sum(x[[col]], na.rm = TRUE); n_den <- length(ids)
  data.table(cancer = cancer, hypothesis = h, main_supported = main_sup[[h]], n_versions_denominator = n_den, n_versions_run = n_ran, n_same_as_main = n_same, threshold = ceiling(0.8 * n_den),
             robust = if (n_ran == n_den) n_same >= ceiling(0.8 * n_den) else NA, versions_run = paste(x$version, collapse = ";"), versions_differing = paste(x[get(col) == FALSE, version], collapse = ";")) }))
fwrite(SUMMA, out("step9_summary")); fwrite(JUDA, out("step9_judgement")); fwrite(PANA, out("step9_panels")); fwrite(VT, out("step9_versions")); fwrite(ROB, out("step9_robust"))

cat("\n=== 各版本：分母、觀察數、N5（F-H1a）與 N4（F-H1b）面板第 95／97.5 百分位、判定 ===\n")
print(VT[, .(version, statistic, pct = percentile, subset, stratum, n_appl = n_applicable, n_denom = n_denominator, A = n_layer_A, B = n_layer_B, observed, N5_p50, N5_p95, N5_p975, N5_max, N5_sup = N5_supported, N4_p50, N4_p95, N4_p975, N4_max, N4_sup = N4_supported, null_inest = null_inestimable, reused = n_reused_sets)])
cat("\n=== 穩健判準（第六節：與主判定相同的版本數 ≥ ceiling(0.8 × 適用數)）===\n"); print(ROB)
cat("\n=== 各版本真實 signature：對立、部分對立、不排共線、不可估計原因 ===\n")
print(SUMMA[, .(n_rows = .N, applicable = sum(layer != "none", na.rm = TRUE), estimable = sum(estimable, na.rm = TRUE), opposing = sum(opposing, na.rm = TRUE), partial = sum(partial_opposing, na.rm = TRUE), nocollin = sum(opposing_nocollin, na.rm = TRUE),
                 not_estimable = paste(names(table(status[estimable == FALSE & layer != "none"])), as.integer(table(status[estimable == FALSE & layer != "none"])), sep = ":", collapse = " ")), by = version])
if (nrow(SUMMA[estimable == TRUE & opposing == TRUE])) { cat("\n=== 被判對立者（任何版本）===\n"); print(SUMMA[estimable == TRUE & opposing == TRUE, .(version, signature_id, layer, K, k, tracked_pair, subtype, m0_hr_sd = round(m0_hr_sd, 3), lrt_p = signif(lrt_p, 3))]) }
rf_lg("done:", cancer, "| 耗時", round(as.numeric(difftime(Sys.time(), t_start, units = "mins")), 1), "分")
