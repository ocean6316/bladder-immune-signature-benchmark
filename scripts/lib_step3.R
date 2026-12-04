# lib_step3.R — Step 3 隨機組計分函式（自 03_random_null.R 逐字抽出，2026-09-29）
# 03_random_null.R 本身未改（已正式跑完）；04b 之後需要重建同一批隨機組分數的腳本 source 本檔，
# 並自 results/random_null_distributions_<date>.rds 讀入 sets（SETS）、uni_weights（UNI）、info、meta$universe（U）。
# 使用本檔的腳本須以 03 的結果做比對（重算的隨機組 Uno C 必須與 rds 內的 C 完全相同）。
# 依賴的全域變數：SETS、NSET、U、UNI（與 03 相同）。
suppressPackageStartupMessages({ library(Matrix) })

## 世代資料：z 與中心化在全世代樣本上算（與 Step 1 相同），再取 Step 2 的存活可用樣本
build_cohort_data <- function(cn, co, U, need_full = FALSE) {
  g <- get_cohort(cn, co); src <- g$def$src; exf <- co[[src]]$expr
  stopifnot(all(U %in% rownames(exf)))
  m <- as.matrix(exf[U, ]); mu <- rowMeans(m); sdv <- apply(m, 1, sd); stopifnot(all(sdv > 0))
  cols <- match(g$cl$sample, colnames(m))
  list(cn = cn, src = src, t = g$t, e = g$e, X = g$def$covs(g$cl), cl = g$cl, single = g$def$single, samples = g$cl$sample,
       tZ = list(zscore = t(((m - mu) / sdv)[, cols]), center = t((m - mu)[, cols])), R = m[, cols],
       full = if (need_full) as.matrix(exf) else NULL)
}

mask_w <- function(W, mo, m) { if (m > 0) W[cbind(rep(seq_len(nrow(W)), m), as.vector(mo[, seq_len(m), drop = FALSE]))] <- 0; W }
lin_scores <- function(tZ, G, W) { M <- sparseMatrix(i = as.vector(G), j = rep(seq_len(nrow(G)), ncol(G)), x = as.vector(W), dims = c(ncol(tZ), nrow(G))); as.matrix(tZ %*% M) }
null_scores <- function(inf, nl, c0, variant, m) {
  k <- inf$k; ks <- as.character(k)
  if (inf$type == "gene_pair") {
    st <- SETS$pair[[ks]]
    W <- if (nl == "N1") st$sign else matrix(inf$coef[st$perm], nrow = NSET)
    W <- mask_w(W, st$mo, m); S <- matrix(0, NSET, ncol(c0$R))
    for (j in seq_len(k)) S <- S + W[, j] * (c0$R[st$A[, j], , drop = FALSE] > c0$R[st$B[, j], , drop = FALSE])
    return(t(S))
  }
  if (inf$type == "gene_set") {
    st <- SETS$lin[[ks]]; keep <- matrix(TRUE, NSET, k); keep <- mask_w(keep * 1, st$mo, m) > 0
    sets <- lapply(seq_len(NSET), function(i) U[st$genes[i, keep[i, ]]]); names(sets) <- paste0("s", seq_len(NSET))
    es <- GSVA::gsva(GSVA::ssgseaParam(c0$full, sets, normalize = TRUE), verbose = FALSE)
    return(t(es[names(sets), c0$samples, drop = FALSE]))
  }
  if (nl == "N3") { st <- SETS$n3[[paste(inf$pool, k, sep = "|")]]; G <- st$genes; W <- matrix(UNI[[variant]][G], nrow = NSET) }
  else { st <- SETS$lin[[ks]]; G <- st$genes; W <- if (nl == "N1") st$sign else matrix(inf$coef[st$perm], nrow = NSET) }
  lin_scores(c0$tZ[[variant]], G, mask_w(W, st$mo, m))
}
