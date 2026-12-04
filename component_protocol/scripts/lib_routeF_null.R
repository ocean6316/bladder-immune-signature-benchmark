# 路線 F 隨機空分布共用函式（05 以後共用；凍結計畫 v4 3.2、4.4）
# 內容：隨機池讀取、N4（細胞來源配對，保留每個係數位置的符號與絕對值）與 N5（不配對）隨機組抽樣、遮蔽順序、
#       遮蔽後的成分分數（與 rf_build_scores 同一公式）、單組隨機組的 pooled 三模型與對立判定（不算 Schoenfeld、不算 Uno C）、
#       N4 成分效度描述（3.2 規則：帶符號成分分數與同類 MCP-counter／meta-PCNA 參考的 Spearman r，向量化）。
# 本檔不讀任何資料；由 05 以後的腳本 source（先 source lib_routeF.R 與 lib_routeF_models.R）。
suppressPackageStartupMessages({ library(data.table); library(survival) })

## 層 A 有效子集（計畫 3.3，凍結後不變；與 04 的 VALID_A 相同）
RF_VALID_A <- list(bladder = c("Tang_2020_32763782", "Yan_2024_38789872", "Zhang_2022_36421685"),
                   kidney = c("Cao_2022_35739510", "Du_2024_38904744", "Feng_2021_34712244", "He_2022_35122734", "Hua_2022_35936012", "Yao_2023_37484396", "Zhang_2022_36292781"))

## 隨機池（02g 輸出；gene = 世代符號即 Z 列名，gene_used = HGNC 對照後符號，attribution = 主門檻歸屬）
rf_load_pool <- function(cancer, date = RF_FREEZE_DATE) {
  pp <- fread(file.path(RF, "data/processed", sprintf("pool_attribution_%s_hgnc_%s.csv", cancer, date)))
  pp[, gene := toupper(gene)]; pp[, gene_used := toupper(gene_used)]
  pp[, .(gene, gene_used, attribution)]
}

## 一個 signature 的位置結構：d 為 rf_comp_v2 後的歸屬表（去掉 NA 係數）；回傳 list(n, coef, comp, comps, pos_class, self)
## pos_class：N4 抽樣的池類別 = 該位置的原歸屬（具名成分 = 其類別；殘餘成分依子組成：非特異池、未偵測池、不足 2 基因的類別池）
rf_sig_struct <- function(d) {
  d <- copy(d); d[, gene_used := toupper(gene_used)]; d[, gene := toupper(gene)]
  list(n = nrow(d), coef = d$coefficient, comp = d$comp, comps = unique(d$comp), pos_class = d$attribution,
       self = unique(c(d$gene_used, d$gene)), genes = d$gene_used)
}

## 抽 NSET 組隨機基因（N4 或 N5）：排除自身基因；同一組內不放回（跨成分亦不重複）；回傳 NSET × n 字元矩陣（欄 = 位置）
## N4：各類別分別從同類別池抽該類別的位置數；N5：全部位置從全池抽
rf_draw_sets <- function(st, pool, type = c("N4", "N5"), nset = 1000) {
  type <- match.arg(type)
  G <- matrix(NA_character_, nset, st$n)
  ok <- !(pool$gene %in% st$self) & !(pool$gene_used %in% st$self)
  if (type == "N5") {
    cand <- pool$gene[ok]
    if (length(cand) < st$n) stop("pool too small for N5")
    for (i in seq_len(nset)) G[i, ] <- sample(cand, st$n)
  } else {
    for (cls in unique(st$pos_class)) {
      idx <- which(st$pos_class == cls); cand <- pool$gene[ok & pool$attribution == cls]
      if (length(cand) < 5 * length(idx)) stop(sprintf("pool class %s too small: %d candidates for %d positions", cls, length(cand), length(idx)))
      for (i in seq_len(nset)) G[i, idx] <- sample(cand, length(idx))
    }
  }
  G
}

## 遮蔽順序：每組每個成分一個位置的隨機排列（跨世代共用）；回傳 list(set i -> list(comp -> 位置向量))
rf_draw_mask_orders <- function(st, nset = 1000) {
  lapply(seq_len(nset), function(i) lapply(setNames(st$comps, st$comps), function(k) { p <- which(st$comp == k); if (length(p) == 1) p else sample(p) }))
}

## 真實 signature 在各世代各成分的缺失數（遮蔽數 m）；Zrows = list(cohort -> Z 列名)
rf_missing_counts <- function(st, Zrows, cohorts) {
  setNames(lapply(cohorts, function(cn) { pres <- st$genes %in% Zrows[[cn]]; sapply(setNames(st$comps, st$comps), function(k) sum(st$comp == k & !pres)) }), cohorts)
}

## 遮蔽後的成分分數（與 rf_build_scores 同公式：C_k = Σ coef z / Σ|coef|（未遮蔽基因），S = Σ w_k C_k）
## g：該組基因（長度 n）；ord：該組遮蔽順序；m：list(cohort -> 各成分遮蔽數)；Zp：list(cohort -> 池基因 Z 矩陣)
## 回傳 data.table(sample, cohort, S, <comps>) 或 NULL（某成分零變異 → component_constant，記不可估計）
rf_null_scores <- function(g, st, ord, m, Zp, cohorts) {
  rows <- vector("list", length(cohorts)); names(rows) <- cohorts
  for (cn in cohorts) {
    Zc <- Zp[[cn]]; keep <- rep(TRUE, st$n)
    for (k in st$comps) { mk <- m[[cn]][[k]]; if (mk > 0) keep[ord[[k]][seq_len(mk)]] <- FALSE }
    C <- vector("list", length(st$comps)); names(C) <- st$comps; w <- numeric(length(st$comps)); names(w) <- st$comps
    for (k in st$comps) {
      idx <- which(st$comp == k & keep); cf <- st$coef[idx]; wk <- sum(abs(cf))
      v <- colSums(Zc[g[idx], , drop = FALSE] * cf) / wk
      s <- sd(v); if (!is.finite(s) || s == 0) return(NULL)
      C[[k]] <- v; w[k] <- wk
    }
    df <- as.data.table(C); df[, sample := colnames(Zc)]; df[, cohort := cn]
    df[, S := Reduce(`+`, lapply(st$comps, function(k) w[[k]] * C[[k]]))]
    setcolorder(df, c("sample", "cohort", "S", st$comps)); rows[[cn]] <- df
  }
  rbindlist(rows)
}

## 單組隨機組：pooled 三模型與對立判定（4.2、4.3；不算 Schoenfeld、不算 Uno C）；不可估計（EPV、M0、M2 不收斂、成分零變異）記不對立（4.4）
## 09 敏感度用的可選參數（預設值下行為與 05 完全相同）：adjust_stage = FALSE 不校正分期（6.11；樣本仍為主分析的完整個案）；post 為 pooled 資料組裝後套用的函式（6.8 殘差化）
rf_null_eval <- function(df, SURV, cohorts, st, epv_req, adjust_stage = TRUE, post = NULL) {
  comps <- st$comps; K <- length(comps)
  empty <- data.table(estimable = FALSE, opposing = FALSE, n_item1 = NA_integer_, n_qual = NA_integer_, subtype = NA_character_, tracked = NA_character_,
                      partial_opposing = FALSE, opposing_nocollin = FALSE, lrt_p = NA_real_, m0_hr_sd = NA_real_, m0_hr_lo = NA_real_, m0_hr_hi = NA_real_,
                      max_abs_r_within = NA_real_, max_vif = NA_real_, m2_hr = NA_character_, m2_sig = NA_character_, n = NA_integer_, events = NA_integer_, status = "component_constant")
  if (is.null(df)) return(empty)
  P <- rf_pool_data(df, SURV, cohorts, comps); d <- P$d
  if (!is.null(post)) d <- post(d, comps)
  R <- rf_models(d, comps, if (adjust_stage) P$covs else character(0), do_zph = FALSE)
  est <- isTRUE(sum(d$e) >= epv_req) && R$M0$ok && R$M2$ok
  J <- rf_judge(R, comps); t2 <- R$M2$tab
  data.table(estimable = est, opposing = if (est) isTRUE(J$opposing) else FALSE, n_item1 = J$n_item1, n_qual = J$n_qual, subtype = J$subtype, tracked = J$tracked,
             partial_opposing = if (est) isTRUE(J$partial_opposing) else FALSE, opposing_nocollin = if (est) isTRUE(J$opposing_nocollin) else FALSE,
             lrt_p = R$lrt_p, m0_hr_sd = R$M0$tab$hr_sd, m0_hr_lo = R$M0$tab$hr_lo, m0_hr_hi = R$M0$tab$hr_hi,
             max_abs_r_within = if (K > 1) max(abs(R$r_within[upper.tri(R$r_within)])) else NA_real_, max_vif = if (K > 1) max(R$vif) else NA_real_,
             m2_hr = paste(signif(t2$hr_sd, 4), collapse = ";"), m2_sig = paste(as.integer(t2$hr_lo > 1 | t2$hr_hi < 1), collapse = ";"),
             n = R$n, events = R$events, status = if (est) "ok" else if (!isTRUE(sum(d$e) >= epv_req)) "epv" else "nonconvergence")
}

## ---- N4 成分效度描述（3.2；參考分數計法同 02e／E1）----
rf_load_refs <- function() {
  mcp <- fread(file.path(RF_BASE, "companion_project_2/data/reference/MCPcounter_genes_20261005.txt")); setnames(mcp, 1:2, c("gene", "pop"))
  pcna <- fread(file.path(RF_BASE, "companion_project/data/reference/metaPCNA_Venet2011_TableS1.csv"))[[1]]
  list(lymphoid = list(Tcells = mcp[pop == "T cells", gene], CD8 = mcp[pop == "CD8 T cells", gene], NK = mcp[pop == "NK cells", gene]),
       myeloid = list(Monocytic = mcp[pop == "Monocytic lineage", gene], mDC = mcp[pop == "Myeloid dendritic cells", gene], Neutrophils = mcp[pop == "Neutrophils", gene]),
       stromal = list(Fibroblasts = mcp[pop == "Fibroblasts", gene]),
       endothelial = list(Endothelial = mcp[pop == "Endothelial cells", gene]),
       proliferation = list(metaPCNA = unique(toupper(pcna))))
}
rf_zv <- function(v) (v - mean(v)) / sd(v)
## 參考分數（樣本 × 5；缺者 NA）：子族群標記樣本內平均 → 世代內 z → 多子族群平均再 z；exclude 為要剔除的基因
rf_ref_score <- function(E, REF, exclude = character(0)) {
  sapply(names(REF), function(k) {
    subs <- lapply(REF[[k]], function(g) setdiff(intersect(toupper(g), rownames(E)), exclude))
    subs <- subs[sapply(subs, length) >= 3]
    if (!length(subs)) return(rep(NA_real_, ncol(E)))
    if (k == "proliferation") { z <- rf_zrow(E[subs[[1]], , drop = FALSE]); return(rf_zv(colMeans(z))) }
    zs <- sapply(subs, function(g) rf_zv(colMeans(E[g, , drop = FALSE])))
    rf_zv(rowMeans(as.matrix(zs)))
  })
}
## 向量化：NSET 組隨機組的某成分 k（帶符號）分數矩陣（NSET × 樣本）；G 為 NSET × n 基因矩陣；遮蔽依 ords 與 m_k
rf_null_comp_matrix <- function(G, st, k, ords, m_k, Zc) {
  idx_all <- which(st$comp == k); nset <- nrow(G)
  out <- matrix(NA_real_, nset, ncol(Zc))
  for (i in seq_len(nset)) {
    keep <- idx_all; if (m_k > 0) keep <- setdiff(keep, ords[[i]][[k]][seq_len(m_k)])
    cf <- st$coef[keep]; out[i, ] <- colSums(Zc[G[i, keep], , drop = FALSE] * cf) / sum(abs(cf))
  }
  out
}
## Spearman r：矩陣每列對同一參考向量（等價於 cor(method = "spearman")）
rf_row_spearman <- function(M, ref) { Rm <- apply(M, 1, rank); as.vector(cor(Rm, rank(ref))) }   # apply 回傳 樣本 × 組
