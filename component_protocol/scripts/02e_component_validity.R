# 路線 F Step F1（凍結前，只用表現量）：成分效度、層 A／層 B 分布、與 E1 軸分數的重疊、全池歸屬、歸屬門檻敏感度
# 用法：Rscript --encoding=UTF-8 scripts/02e_component_validity.R <cancer: bladder|kidney> <attribution tag, 如 20261103m> <out_date> [sens tags, 逗號分隔, 如 20261103m40,20261103m60] [pool attribution csv（02g 輸出；給則算全池第二參考）]
# v3 增補（計畫 v3 3.2）：有效成分另要求 r 符號與成分係數多數符號一致（valid_v3）；第二參考 = 同類別全池基因（排除成員基因）的平均 z（r_pool）
# 規則（計畫 v2 3.2–3.4、4.1、4.4）：
#   成分分數 C_k = Σ(coef × 世代內 z) / Σ|coef|（成分內基因 ≥ 2 且該世代可測者）
#   具名成分（3.3）：同一歸屬類別 ≥ 2 基因，含腫瘤上皮；殘餘 = 非特異、未偵測、不足 2 基因的類別
#   層 A：具名成分 ≥ 2；層 B：具名成分 = 1 且殘餘 ≥ 2；其餘不可套用
#   效度（3.2）：具名成分分數與同類 MCP-counter 參考分數（lymphoid→T/CD8/NK、myeloid→Monocytic/mDC/Neutrophils、stromal→Fibroblasts、
#     endothelial→Endothelial、proliferation→meta-PCNA；參考分數計法同companion project 2 E1：子族群標記樣本內平均→世代內 z→多子族群平均再 z；
#     算某 signature 的參考時先剔除其成員基因）的 Spearman r；跨可評世代中位數 |r| ≥ 0.3 → 代表該細胞類別，否則「名義成分」
#   腫瘤上皮成分無參考分數，只報與五個參考的相關（描述）
#   另報：不計係數符號的成分分數（Σ|coef| z / Σ|coef|）與參考的 r（診斷用）；與已存 E1 軸分數（companion projects）的最大 |r|（量化與 E1 重疊）
#   全池歸屬：路線 C／D 隨機池（gene_universe 全世代可測）逐基因套 3.1 規則（與 02b 同一規則），供 N4 用
# 本腳本不讀任何臨床／存活欄位：讀入世代物件後立即只保留 expr。
set.seed(2026)
suppressPackageStartupMessages({ library(data.table) })
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; tag <- args[2]; odate <- args[3]
sens_tags <- if (length(args) >= 4 && nzchar(args[4]) && args[4] != "-") strsplit(args[4], ",")[[1]] else character(0)
pool_file <- if (length(args) >= 5) args[5] else ""
base <- "C:/專案/PDL1_manuscript"; rf <- file.path(base, "路線F_成分抵銷_20261103")
cfg <- switch(cancer,
  bladder = list(root = file.path(base, "路線C_benchmark_20260919"), cohorts = "data/processed/cohorts_norm_v3.rds",
                 universe = "data/processed/gene_universe.csv", n_all = 9,
                 use = c("TCGA", "GSE13507", "GSE31684", "GSE32894", "GSE48075", "IMvigor210", "GSE176307"),
                 e1 = file.path(base, "companion_project_2/results/E1_axis_scores_C_20261005.rds"),
                 sc = file.path(rf, "data/processed/sc_gene_by_class_bladder_Chen2020_20261103.csv")),
  kidney  = list(root = file.path(base, "companion_project"), cohorts = "data/processed/cohorts_norm_v2.rds",
                 universe = "data/processed/gene_universe_20261004.csv", n_all = 7,
                 use = c("TCGA", "CPTAC", "RECA", "EMTAB1980", "GSE29609", "Braun", "JAVELIN"),
                 e1 = file.path(base, "companion_project/results/E1_axis_scores_20261006.rds"),
                 sc = file.path(rf, "data/processed/sc_gene_by_class_kidney_Li2022_20261103.csv")))
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
out <- function(stem, ext = "csv") file.path(rf, "results", sprintf("%s_%s_%s.%s", stem, cancer, odate, ext))

## 世代：只留表現量
co <- readRDS(file.path(cfg$root, cfg$cohorts))
EX <- lapply(co[cfg$use], function(x) as.matrix(x$expr)); rm(co); invisible(gc())
log(cancer, "| cohorts:", paste(names(EX), collapse = ","), "| 只保留 expr，未讀臨床欄位")
zrow <- function(m) { m <- as.matrix(m); s <- apply(m, 1, sd); m <- m[is.finite(s) & s > 0, , drop = FALSE]; (m - rowMeans(m)) / apply(m, 1, sd) }
zv <- function(v) (v - mean(v)) / sd(v)

## 參考分數定義（同companion project 2 E1）
mcp <- fread(file.path(base, "companion_project_2/data/reference/MCPcounter_genes_20261005.txt")); setnames(mcp, 1:2, c("gene", "pop"))
pcna <- fread(file.path(base, "companion_project/data/reference/metaPCNA_Venet2011_TableS1.csv"))[[1]]
REF <- list(lymphoid = list(Tcells = mcp[pop == "T cells", gene], CD8 = mcp[pop == "CD8 T cells", gene], NK = mcp[pop == "NK cells", gene]),
            myeloid = list(Monocytic = mcp[pop == "Monocytic lineage", gene], mDC = mcp[pop == "Myeloid dendritic cells", gene], Neutrophils = mcp[pop == "Neutrophils", gene]),
            stromal = list(Fibroblasts = mcp[pop == "Fibroblasts", gene]),
            endothelial = list(Endothelial = mcp[pop == "Endothelial cells", gene]),
            proliferation = list(metaPCNA = unique(toupper(pcna))))
ref_score <- function(E, exclude = character(0)) {
  # 回傳 樣本 × 5 參考分數矩陣（缺者 NA）
  sapply(names(REF), function(k) {
    subs <- lapply(REF[[k]], function(g) setdiff(intersect(toupper(g), rownames(E)), exclude))
    subs <- subs[sapply(subs, length) >= 3]
    if (!length(subs)) return(rep(NA_real_, ncol(E)))
    if (k == "proliferation") { z <- zrow(E[subs[[1]], , drop = FALSE]); return(zv(colMeans(z))) }
    zs <- sapply(subs, function(g) zv(colMeans(E[g, , drop = FALSE])))
    zv(rowMeans(as.matrix(zs)))
  })
}
E1 <- tryCatch(readRDS(cfg$e1), error = function(e) NULL)
e1map <- c(lymphoid = "A4_lymphoid", myeloid = "A5_myeloid", stromal = "A2_fibroblast", endothelial = "A3_endothelial", proliferation = "A6_proliferation")

## 全池第二參考（02g 輸出）
POOL <- NULL
if (nzchar(pool_file) && file.exists(pool_file)) { pp <- fread(pool_file); POOL <- split(toupper(pp$gene_used), pp$attribution); log("pool second reference loaded:", paste(names(POOL), sapply(POOL, length), collapse = "; ")) }

## 歸屬表
att <- fread(file.path(rf, "data/processed", sprintf("gene_attribution_%s_%s.csv", cancer, tag)), colClasses = list(character = "pmid"))
att[, gene_used := toupper(gene_used)]
named_classes <- c("lymphoid", "myeloid", "stromal", "endothelial", "proliferation", "tumor_epithelial")
comp_v2 <- function(d) {
  # 計畫 v2 3.3 的成分定義：具名類別 ≥ 2 基因；其餘併殘餘
  d <- copy(d); d[, comp := ifelse(attribution %in% named_classes, attribution, "residual")]
  cnt <- d[, .N, by = comp]; small <- cnt[comp != "residual" & N < 2, comp]
  d[comp %in% small, comp := "residual"]; d
}
layer_tab <- function(att) {
  rbindlist(lapply(split(att, att$signature_id), function(d) {
    d <- comp_v2(d); cnt <- d[, .N, by = comp]
    named <- cnt[comp != "residual", comp]; n_res <- cnt[comp == "residual", sum(N)]
    mix <- d[comp != "residual", .(mix = sum(coefficient > 0, na.rm = TRUE) > 0 & sum(coefficient < 0, na.rm = TRUE) > 0), by = comp]
    data.table(signature_id = d$signature_id[1], n_genes = nrow(d), n_named = length(named), named = paste(sort(named), collapse = ";"),
               n_residual = n_res, n_tumor_epi_named = as.integer("tumor_epithelial" %in% named),
               layer = if (length(named) >= 2) "A" else if (length(named) == 1 && n_res >= 2) "B" else "none",
               mixed_sign_components = paste(mix[mix == TRUE, comp], collapse = ";"))
  }))
}
LAY <- layer_tab(att); LAY[, tag := tag]
sens_list <- list(LAY)
for (st in sens_tags) {
  f <- file.path(rf, "data/processed", sprintf("gene_attribution_%s_%s.csv", cancer, st))
  if (file.exists(f)) { a2 <- fread(f, colClasses = list(character = "pmid")); l2 <- layer_tab(a2); l2[, tag := st]; sens_list[[length(sens_list) + 1]] <- l2 }
}
LAYall <- rbindlist(sens_list); fwrite(LAYall, out("step1_layers"))
cat("\n=== 層分布（各歸屬門檻版本）===\n"); print(dcast(LAYall[, .N, by = .(tag, layer)], tag ~ layer, value.var = "N", fill = 0))

## 成分分數與效度
rows <- list(); e1rows <- list()
for (cn in names(EX)) {
  E <- EX[[cn]]; rownames(E) <- toupper(rownames(E))
  Z <- zrow(E)
  for (sid in unique(att$signature_id)) {
    d <- comp_v2(att[signature_id == sid & !is.na(coefficient)])
    members <- unique(d$gene_used)
    R <- ref_score(E, exclude = members)
    for (k in setdiff(unique(d$comp), "residual")) {
      g <- d[comp == k & gene_used %in% rownames(Z)]
      if (nrow(g) < 2) { rows[[length(rows) + 1]] <- data.table(cohort = cn, signature_id = sid, component = k, n_genes = nrow(d[comp == k]), n_avail = nrow(g)); next }
      zc <- Z[g$gene_used, , drop = FALSE]; w <- g$coefficient
      Cs <- colSums(zc * w) / sum(abs(w)); Cu <- colSums(zc * abs(w)) / sum(abs(w))
      refk <- if (k %in% names(e1map)) R[, k] else NA_real_
      r_s <- if (all(is.na(refk))) NA_real_ else suppressWarnings(cor(Cs, refk, method = "spearman", use = "complete.obs"))
      r_u <- if (all(is.na(refk))) NA_real_ else suppressWarnings(cor(Cu, refk, method = "spearman", use = "complete.obs"))
      r_pool <- NA_real_
      if (!is.null(POOL) && k %in% names(POOL)) { pg <- setdiff(intersect(POOL[[k]], rownames(Z)), members); if (length(pg) >= 10) r_pool <- suppressWarnings(cor(Cs, colMeans(Z[pg, , drop = FALSE]), method = "spearman")) }
      # 與全部五個參考的相關（腫瘤上皮用；也供交叉檢查）
      rall <- suppressWarnings(apply(R, 2, function(v) if (all(is.na(v))) NA_real_ else cor(Cs, v, method = "spearman", use = "complete.obs")))
      rows[[length(rows) + 1]] <- data.table(cohort = cn, signature_id = sid, component = k, n_genes = nrow(d[comp == k]), n_avail = nrow(g),
        n_pos = sum(w > 0), n_neg = sum(w < 0), sum_coef = sum(w), r_signed = r_s, r_unsigned = r_u, r_pool = r_pool,
        r_ref_lymphoid = rall[["lymphoid"]], r_ref_myeloid = rall[["myeloid"]], r_ref_stromal = rall[["stromal"]],
        r_ref_endothelial = rall[["endothelial"]], r_ref_proliferation = rall[["proliferation"]])
      if (!is.null(E1) && cn %in% names(E1)) {
        A <- E1[[cn]]; common <- intersect(names(Cs), rownames(A))
        if (length(common) >= 20) {
          ra <- apply(A[common, , drop = FALSE], 2, function(v) suppressWarnings(cor(Cs[common], v, method = "spearman", use = "complete.obs")))
          e1rows[[length(e1rows) + 1]] <- data.table(cohort = cn, signature_id = sid, component = k, n = length(common),
            as.list(setNames(round(ra, 3), paste0("r_", colnames(A)))), best_axis = colnames(A)[which.max(abs(ra))], best_abs_r = max(abs(ra), na.rm = TRUE),
            r_matched_axis = if (k %in% names(e1map)) ra[[e1map[[k]]]] else NA_real_)
        }
      }
    }
  }
  log(cn, "done")
}
VAL <- rbindlist(rows, fill = TRUE); fwrite(VAL, out("step1_component_validity"))
SUM <- VAL[!is.na(r_signed), .(n_cohorts_eval = .N, n_genes = n_genes[1], n_pos = n_pos[1], n_neg = n_neg[1], sum_coef = sum_coef[1],
  median_r_signed = median(r_signed), median_abs_r_signed = median(abs(r_signed)), prop_cohorts_abs_r_ge_0.3 = mean(abs(r_signed) >= 0.3),
  sign_consistent = (all(r_signed > 0) | all(r_signed < 0)), median_r_unsigned = median(r_unsigned), median_r_pool = median(r_pool, na.rm = TRUE)), by = .(signature_id, component)]
SUM[, valid := median_abs_r_signed >= 0.3]
# v4：r 的符號須與成分係數和 Σcoef 的符號一致（Σcoef < 0 → r 應為負）；Σcoef = 0 者記名義成分（EG3-05 平手規則）
SUM[, majority_sign := sign(sum_coef)]
SUM[, sign_ok := majority_sign != 0 & sign(median_r_signed) == majority_sign]
SUM[, valid_v3 := valid & sign_ok]
SUM[, pool_ref_ok := !is.na(median_r_pool) & abs(median_r_pool) >= 0.3 & sign(median_r_pool) == majority_sign]
SUM <- merge(SUM, LAY[, .(signature_id, layer)], by = "signature_id", all.x = TRUE)
# 腫瘤上皮成分：無參考，描述其與五參考的最大 |r|
TE <- VAL[component == "tumor_epithelial" & !is.na(r_ref_lymphoid), {
  m <- as.matrix(.SD[, .(r_ref_lymphoid, r_ref_myeloid, r_ref_stromal, r_ref_endothelial, r_ref_proliferation)])
  .(n_cohorts_eval = .N, n_genes = n_genes[1], median_abs_r_best_ref = median(apply(abs(m), 1, max, na.rm = TRUE)),
    most_frequent_best_ref = names(which.max(table(colnames(m)[apply(abs(m), 1, which.max)]))))}, by = signature_id]
fwrite(SUM, out("step1_component_validity_summary")); fwrite(TE, out("step1_tumor_epithelial_component_desc"))
if (length(e1rows)) { E1T <- rbindlist(e1rows, fill = TRUE); fwrite(E1T, out("step1_component_vs_E1axes"))
  cat("\n=== 成分分數與已存 E1 軸分數：同類軸 |r| 中位數、最大 |r| 中位數（跨世代、成分）===\n")
  print(E1T[, .(n = .N, median_abs_r_matched = round(median(abs(r_matched_axis), na.rm = TRUE), 3), median_best_abs_r = round(median(best_abs_r), 3)), by = component]) }
cat("\n=== 效度摘要（具名成分，跨世代中位數 |r|）===\n")
print(SUM[, .(n_components = .N, n_valid = sum(valid), median_of_median_abs_r = round(median(median_abs_r_signed), 3),
              n_sign_consistent = sum(sign_consistent), median_r_unsigned = round(median(median_r_unsigned), 3)), by = component][order(component)])
cat("\n=== 效度摘要依層 ===\n"); print(SUM[, .(n_components = .N, n_valid = sum(valid)), by = layer])
cat("\n=== v3 效度（加符號一致）與全池第二參考 ===\n")
print(SUM[, .(n = .N, n_valid_v2 = sum(valid), n_valid_v3 = sum(valid_v3), n_sign_ok = sum(sign_ok), n_tie_sign = sum(majority_sign == 0), n_pool_ref_ok = sum(pool_ref_ok), median_abs_r_pool = round(median(abs(median_r_pool), na.rm = TRUE), 3)), by = component][order(component)])
print(SUM[, .(n = .N, n_valid_v3 = sum(valid_v3)), by = layer])
A3 <- merge(SUM[, .(n_ref = .N, n_v3 = sum(valid_v3)), by = signature_id], LAY[, .(signature_id, layer)], by = "signature_id")
cat("層 A 有效子集（v3，有參考的具名成分全部有效）：", A3[layer == "A" & n_v3 == n_ref, .N], "／", A3[layer == "A", .N], "；至少兩個有效：", A3[layer == "A" & n_v3 >= 2, .N], "\n")
cat("層 B 具名成分有效（v3）：", A3[layer == "B" & n_v3 >= 1, .N], "／", A3[layer == "B", .N], "\n")
cat("\n=== 腫瘤上皮成分（無參考，描述）===\n"); print(TE)
cat("\n=== 各世代可評成分數（n_avail < 2 者退出）===\n"); print(VAL[, .(n_comp = .N, n_evaluable = sum(n_avail >= 2)), by = cohort])

## 全池歸屬（N4 用）
U <- fread(file.path(cfg$root, cfg$universe)); pool <- toupper(U[n_cohorts == cfg$n_all, gene_symbol])
sc <- fread(cfg$sc); sc[, gene := toupper(gene)]; sc <- sc[!duplicated(gene)]
classes <- c("lymphoid", "myeloid", "stromal", "endothelial", "tumor_epithelial"); mc <- paste0("mean_", classes)
M <- as.matrix(sc[, ..mc]); rownames(M) <- sc$gene
pcna_set <- unique(toupper(pcna))
attr_pool <- function(g, share_thr = 0.5, lfc_thr = 1) {
  if (g %in% pcna_set) return("proliferation")
  if (!g %in% rownames(M)) return("not_detected")
  m <- M[g, ]; tot <- sum(m); if (tot <= 0) return("not_detected")
  k <- which.max(m); share <- m[k] / tot; rest <- mean(m[-k]); lfc <- log2((m[k] + 1e-3) / (rest + 1e-3))
  if (share >= share_thr && lfc >= lfc_thr) classes[k] else "nonspecific"
}
POOL <- data.table(cancer = cancer, gene = pool,
  attribution = sapply(pool, attr_pool), attribution_40_0.5 = sapply(pool, attr_pool, 0.4, 0.5), attribution_60_1.5 = sapply(pool, attr_pool, 0.6, 1.5))
fwrite(POOL, file.path(rf, "data/processed", sprintf("pool_attribution_%s_%s.csv", cancer, odate)))
PC <- rbindlist(lapply(c("attribution", "attribution_40_0.5", "attribution_60_1.5"), function(v) { x <- POOL[, .N, by = c(v)]; setnames(x, v, "class"); x[, version := v]; x[, .(version, class, N)] }))
fwrite(PC, out("step1_pool_attribution_counts"))
cat("\n=== 全池歸屬（池 =", length(pool), "基因，", cfg$n_all, "世代皆可測）===\n"); print(dcast(PC, class ~ version, value.var = "N", fill = 0))
log("done")
