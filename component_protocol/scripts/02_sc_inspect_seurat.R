# 路線 F：Seurat Rds 讀入測試（不碰存活）
# 用法：Rscript --encoding=UTF-8 scripts/02_sc_inspect_seurat.R <rds 路徑> [輸出 txt]
# 報告物件類別、Seurat 版本、assay、細胞數、metadata 欄位與各候選註解欄的類別計數、counts 是否整數。
suppressPackageStartupMessages({library(Seurat); library(SeuratObject)})
args <- commandArgs(trailingOnly = TRUE)
path <- args[1]; out <- if (length(args) >= 2) args[2] else NULL
if (!is.null(out)) sink(out, split = TRUE)
cat("檔案：", path, "\n")
obj <- readRDS(path)
cat("類別：", class(obj), "\n")
if (inherits(obj, "Seurat")) {
  cat("Seurat 物件版本：", as.character(obj@version), "\n")
  obj <- tryCatch(UpdateSeuratObject(obj), error = function(e) { cat("UpdateSeuratObject 失敗：", conditionMessage(e), "\n"); obj })
  cat("assay：", paste(Assays(obj), collapse = ", "), "；預設：", DefaultAssay(obj), "\n")
  cat("細胞數 × 基因數：", ncol(obj), "×", nrow(obj), "\n")
  md <- obj@meta.data
  cat("metadata 欄位：", paste(names(md), collapse = ", "), "\n")
  cat("Idents 類別數：", length(levels(Idents(obj))), "\n"); print(table(Idents(obj)))
  for (cn in names(md)) {
    v <- md[[cn]]
    if (is.character(v) || is.factor(v)) { n <- length(unique(v)); if (n >= 2 && n <= 80) { cat("\n[", cn, "]", n, "類\n"); print(sort(table(v), decreasing = TRUE)) } }
  }
  cnt <- tryCatch(GetAssayData(obj, layer = "counts"), error = function(e) tryCatch(GetAssayData(obj, slot = "counts"), error = function(e2) NULL))
  if (!is.null(cnt)) { v <- cnt@x[seq_len(min(5000, length(cnt@x)))]; cat("\ncounts 非零值樣本：", head(v, 10), " 皆整數：", all(v %% 1 == 0), "\n") } else cat("\n無 counts 層\n")
  for (g in c("PTPRC","CD3E","NKG7","KLRF1","CD68","COL1A1","PECAM1","MKI67","EPCAM","KRT5")) cat(" ", g, ":", if (g %in% rownames(obj)) "有" else "無", "\n")
} else if (is.list(obj)) {
  cat("list 元素：", paste(names(obj), collapse = ", "), "\n")
}
cat("md5：", tools::md5sum(path), "\n")
if (!is.null(out)) sink()
