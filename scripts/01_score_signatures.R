# 01_score_signatures.R
# 統一計分：對每個 signature、每個世代算 risk score。
# 輸入：data/processed/cohorts_norm_v3.rds、signatures/signature_index.csv、signatures/<PMID>_*.csv
# 輸出：results/scores_<date>.rds（list[signature_id][cohort] = data.frame(sample, score)）
#       results/scoring_log_<date>.csv（每個 signature x 世代：基因數、缺失數、缺失比例、狀態）
# 規則（計畫 v3 第八節）：
#   weighted_linear：世代內 gene-wise z-score，sum(coef * z)；缺失 ≤ 20% 補 0，> 20% 標 not_evaluable
#   equal_weight   ：z-score 依 direction 取正負後平均（risk +1、protective -1、NR +1）
#   gene_pair      ：每對 I(expr_a > expr_b)，sum(coef * I)；一對中任一基因缺失即該對缺失
#   gene_set       ：GSVA ssGSEA 分數（單一基因集）或多基因集加權（若索引有係數）
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(GSVA) })
rc <- "C:/專案/PDL1_manuscript/路線C_benchmark_20260919"; setwd(rc)
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20260920"
VARIANT <- if (length(args) > 1) args[2] else "zscore"   # zscore（主）或 center（只中心化，不除以 SD；審查 EX-004 的敏感度）
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")

co  <- readRDS("data/processed/cohorts_norm_v3.rds")
idx <- fread("signatures/signature_index.csv", encoding = "UTF-8")
idx <- idx[extraction_status %in% c("complete", "partial_no_coef", "partial_figure_read")]
log("signatures to score:", nrow(idx), "cohorts:", paste(names(co), collapse = ","))

zs <- function(m) { m <- as.matrix(m); if (VARIANT == "center") m - rowMeans(m, na.rm = TRUE) else (m - rowMeans(m, na.rm = TRUE)) / apply(m, 1, sd, na.rm = TRUE) }
num <- function(x) suppressWarnings(as.numeric(x))

score_one <- function(sig, gene_tab, expr) {
  type <- sig$score_type
  g1 <- gene_tab$gene_symbol; g2 <- gene_tab$gene_symbol_2
  coef <- num(gene_tab$coefficient)
  dir <- ifelse(gene_tab$direction == "protective", -1, 1)
  if (type == "weighted_linear" && all(is.na(coef))) type <- "equal_weight"
  if (type %in% c("weighted_linear", "equal_weight")) {
    present <- g1 %in% rownames(expr)
    miss <- mean(!present)
    if (miss > 0.20 || sum(present) == 0) return(list(score = NULL, n = length(g1), n_missing = sum(!present), status = "not_evaluable_missing"))
    z <- zs(expr[g1[present], , drop = FALSE])
    w <- if (type == "weighted_linear") coef[present] else dir[present]
    w[is.na(w)] <- 0
    s <- colSums(z * w, na.rm = TRUE)
    if (type == "equal_weight") s <- s / sum(present)
    return(list(score = s, n = length(g1), n_missing = sum(!present), status = type))
  }
  if (type == "gene_pair") {
    present <- g1 %in% rownames(expr) & g2 %in% rownames(expr)
    miss <- mean(!present)
    if (miss > 0.20 || sum(present) == 0) return(list(score = NULL, n = length(g1), n_missing = sum(!present), status = "not_evaluable_missing"))
    w <- coef[present]; w[is.na(w)] <- 1
    ind <- sapply(which(present), function(i) as.numeric(expr[g1[i], ] > expr[g2[i], ]))
    s <- as.vector(ind %*% w)
    names(s) <- colnames(expr)
    return(list(score = s, n = length(g1), n_missing = sum(!present), status = "gene_pair"))
  }
  if (type == "gene_set") {
    sets <- if ("gene_set_name" %in% names(gene_tab)) split(g1, gene_tab$gene_set_name) else list(set = g1)
    sets <- lapply(sets, function(v) intersect(v, rownames(expr)))
    keep <- sapply(sets, length) >= 5
    if (!any(keep)) return(list(score = NULL, n = length(g1), n_missing = sum(!(g1 %in% rownames(expr))), status = "not_evaluable_missing"))
    par <- ssgseaParam(as.matrix(expr), sets[keep], normalize = TRUE)
    es <- gsva(par, verbose = FALSE)
    if (nrow(es) == 1) s <- es[1, ] else {
      wts <- num(sig$gene_set_coefficients); if (all(is.na(wts))) wts <- rep(1, nrow(es))
      s <- colSums(es * wts[keep][seq_len(nrow(es))])
    }
    return(list(score = s, n = length(g1), n_missing = sum(!(g1 %in% rownames(expr))), status = "gene_set"))
  }
  list(score = NULL, n = length(g1), n_missing = NA, status = paste0("unsupported_", type))
}

scores <- list(); slog <- list()
for (i in seq_len(nrow(idx))) {
  sig <- idx[i]
  f <- list.files("signatures", pattern = paste0("^", sig$pmid, "_.*\\.csv$"), full.names = TRUE)[1]
  if (is.na(f)) { log("no gene file for", sig$pmid); next }
  gt <- fread(f, encoding = "UTF-8", colClasses = "character")
  gt <- gt[!is.na(gene_symbol) & gene_symbol != ""]
  scores[[sig$signature_id]] <- list()
  for (cn in names(co)) {
    r <- score_one(sig, gt, co[[cn]]$expr)
    slog[[length(slog) + 1]] <- data.table(signature_id = sig$signature_id, pmid = sig$pmid, cohort = cn,
                                           n_genes = r$n, n_missing = r$n_missing, frac_missing = round(r$n_missing / r$n, 3), status = r$status)
    if (!is.null(r$score)) scores[[sig$signature_id]][[cn]] <- data.frame(sample = names(r$score), score = as.numeric(r$score))
  }
  log(sig$signature_id, "done")
}
slog <- rbindlist(slog)
dir.create("results", showWarnings = FALSE)
suffix <- if (VARIANT == "center") paste0(date, "_center") else date
saveRDS(scores, sprintf("results/scores_%s.rds", suffix))
fwrite(slog, sprintf("results/scoring_log_%s.csv", suffix))
print(table(slog$status))
log("saved")
