# 路線 F 共用函式（凍結後 03 以後的腳本共用；凍結計畫 v4 第二、三節）
# 內容：路徑設定、凍結清單 md5 核對、成分定義（3.3）、成分分數與整體分數（3.4）、逐世代退出規則（3.4）
suppressPackageStartupMessages({ library(data.table) })
RF_BASE <- "C:/專案/PDL1_manuscript"; RF <- file.path(RF_BASE, "路線F_成分抵銷_20261103")
RF_FREEZE_DATE <- "20261103"
RF_MANIFEST <- file.path(RF, "data/reference", sprintf("routeF_freeze_md5_%s.csv", RF_FREEZE_DATE))
rf_lg <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")

rf_cfg <- function(cancer) switch(cancer,
  bladder = list(cancer = "bladder",
                 cohorts = file.path(RF, "data/processed", sprintf("cohorts_norm_bladder_frozen_%s.rds", RF_FREEZE_DATE)),
                 use = c("TCGA", "GSE13507", "GSE31684", "GSE32894", "GSE48075", "IMvigor210", "GSE176307"),
                 train = "TCGA", holdout = c("GSE31684", "GSE48075", "GSE32894", "GSE13507"), supp = character(0), ici = c("IMvigor210", "GSE176307"),
                 events = c(GSE31684 = 65, GSE48075 = 45, GSE32894 = 25, GSE13507 = 32)),
  kidney  = list(cancer = "kidney",
                 cohorts = file.path(RF, "data/processed", sprintf("cohorts_norm_kidney_frozen_%s.rds", RF_FREEZE_DATE)),
                 use = c("TCGA", "CPTAC", "RECA", "EMTAB1980", "GSE29609", "Braun", "JAVELIN"),
                 train = "TCGA", holdout = c("RECA", "EMTAB1980", "CPTAC"), supp = "GSE29609", ici = c("Braun", "JAVELIN"),
                 events = c(RECA = 30, EMTAB1980 = 23, CPTAC = 32)),
  stop("unknown cancer: ", cancer))

## 凍結清單 md5 核對：paths 為絕對路徑或相對 RF 的路徑；任何一檔不在清單或 md5 不符即停止
rf_md5_check <- function(paths) {
  man <- fread(RF_MANIFEST)
  for (p in paths) {
    rel <- gsub("\\\\", "/", p); rel <- sub(paste0("^", RF, "/"), "", rel, fixed = FALSE)
    row <- man[path == rel]
    if (nrow(row) != 1) stop("凍結清單內沒有此檔：", rel)
    h <- unname(tools::md5sum(file.path(RF, rel)))
    if (!identical(h, row$md5)) stop("md5 不符（檔案在凍結後被改動）：", rel)
  }
  rf_lg("md5 核對通過：", length(paths), "個檔")
  invisible(TRUE)
}

## 成分定義（3.3）：具名類別 ≥ 2 基因；其餘併殘餘
RF_NAMED <- c("lymphoid", "myeloid", "stromal", "endothelial", "proliferation", "tumor_epithelial")
rf_comp_v2 <- function(d) {
  d <- copy(d); d[, comp := ifelse(attribution %in% RF_NAMED, attribution, "residual")]
  cnt <- d[, .N, by = comp]; small <- cnt[comp != "residual" & N < 2, comp]
  d[comp %in% small, comp := "residual"]; d
}

## 基因層 z（世代內；零變異基因剔除，視同不可測）
rf_zrow <- function(m) { m <- as.matrix(m); rownames(m) <- toupper(rownames(m)); s <- apply(m, 1, sd); m <- m[is.finite(s) & s > 0, , drop = FALSE]; (m - rowMeans(m)) / apply(m, 1, sd) }

## 成分分數與整體分數（3.4）：C_k = Σ coef z / Σ|coef|（可測基因），w_k = Σ|coef|（可測基因），S = Σ w_k C_k = Σ coef z（缺失基因貢獻 0，與路線 C 計分恆等；與 02e、02h 的做法相同）
## 逐世代規則：缺失 > 20% → not_evaluable_missing（路線 C）；具名成分可測 < 2 或殘餘 < 1 → component_insufficient；成分零變異 → component_constant
## 回傳 list(df = data.table(sample, cohort, S, <comp>...), w = list(cohort -> named numeric), comps, named, log = data.table)
rf_build_scores <- function(d, Zlist, cohorts, sid = d$signature_id[1]) {
  d <- rf_comp_v2(d[!is.na(coefficient)]); d[, gene_used := toupper(gene_used)]
  comps <- unique(d$comp); named <- setdiff(comps, "residual")
  rows <- list(); W <- list(); logs <- list()
  for (cn in cohorts) {
    Zc <- Zlist[[cn]]; present <- d$gene_used %in% rownames(Zc); miss <- mean(!present)
    comp_avail <- d[present, .N, by = comp]; avail_str <- paste(sprintf("%s=%d", comp_avail$comp, comp_avail$N), collapse = ";")
    status <- "ok"
    if (miss > 0.20 || !any(present)) status <- "not_evaluable_missing"
    else {
      for (k in comps) { n_ok <- sum(present & d$comp == k); need <- if (k == "residual") 1 else 2; if (n_ok < need) { status <- paste0("component_insufficient:", k); break } }
    }
    if (status == "ok") {
      C <- list(); w <- c()
      for (k in comps) { g <- d[comp == k & present]; wk <- sum(abs(g$coefficient)); C[[k]] <- colSums(Zc[g$gene_used, , drop = FALSE] * g$coefficient) / wk; w[k] <- wk }
      const <- names(C)[sapply(C, function(v) !is.finite(sd(v)) || sd(v) == 0)]
      if (length(const)) status <- paste0("component_constant:", paste(const, collapse = "|"))
      else {
        df <- as.data.table(C); df[, sample := colnames(Zc)]; df[, cohort := cn]
        df[, S := Reduce(`+`, lapply(comps, function(k) w[k] * C[[k]]))]
        setcolorder(df, c("sample", "cohort", "S", comps)); rows[[cn]] <- df; W[[cn]] <- w
      }
    }
    logs[[cn]] <- data.table(signature_id = sid, cohort = cn, n_genes = nrow(d), n_missing = sum(!present), frac_missing = round(miss, 3),
                             K = length(comps), comps = paste(comps, collapse = ";"), n_named = length(named), comp_avail = avail_str, status = status)
  }
  list(df = if (length(rows)) rbindlist(rows, fill = TRUE) else NULL, w = W, comps = comps, named = named, log = rbindlist(logs))
}
