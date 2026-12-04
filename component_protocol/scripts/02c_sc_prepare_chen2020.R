# 路線 F Step F1：Chen 2020 Nat Commun（膀胱）CellView RData → 每基因每大類表現表（不碰存活）
# 用法：Rscript --encoding=UTF-8 scripts/02c_sc_prepare_chen2020.R <out_date>
# 輸入：data/raw/bladder_Chen2020/unzipped/all_cell_filtered_CellView.Rds（實為 RData：featuredata、log2cpm、tsne.data）
# 類別對照（README）：1 Myeloids、2 Epithelial、3 mCAF、4 iCAF、5 Endothelial、6 T cell、7 B cell、8 Mast cell
# 輸出格式與 02_sc_prepare.py 相同：mean_<class>（log2cpm 平均）、detect_<class>
set.seed(2026)
args <- commandArgs(trailingOnly = TRUE); out_date <- args[1]
root <- normalizePath(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), ".."))
f <- file.path(root, "data/raw/bladder_Chen2020/unzipped/all_cell_filtered_CellView.Rds")
e <- new.env(); load(f, envir = e)
cat("log2cpm dim:", dim(e$log2cpm), "\n")
cl <- e$tsne.data$dbCluster; stopifnot(identical(rownames(e$tsne.data), colnames(e$log2cpm)))
map <- c("1" = "myeloid", "2" = "tumor_epithelial", "3" = "stromal", "4" = "stromal", "5" = "endothelial",
         "6" = "lymphoid", "7" = "lymphoid", "8" = "myeloid")
fine_map <- c("1" = "Myeloids", "2" = "Epithelial", "3" = "mCAF", "4" = "iCAF", "5" = "Endothelial", "6" = "T cell", "7" = "B cell", "8" = "Mast cell")
cls <- unname(map[as.character(cl)]); fine <- unname(fine_map[as.character(cl)])
print(table(cl, useNA = "ifany")); print(table(cls, useNA = "ifany"))
genes <- e$featuredata$Associated.Gene.Name[match(rownames(e$log2cpm), rownames(e$featuredata))]
# 逐類別計算，避免整個 data.frame 轉矩陣
classes <- sort(unique(na.omit(cls)))
out <- data.frame(gene = toupper(genes), dataset = "bladder_Chen2020", stringsAsFactors = FALSE)
ncell <- integer(0)
for (k in classes) {
  idx <- which(cls == k); ncell[k] <- length(idx)
  s <- numeric(nrow(e$log2cpm)); d <- numeric(nrow(e$log2cpm))
  for (st in seq(1, length(idx), by = 2000)) {
    sub <- idx[st:min(st + 1999, length(idx))]
    m <- as.matrix(e$log2cpm[, sub, drop = FALSE])
    s <- s + rowSums(m); d <- d + rowSums(m > 0)
  }
  out[[paste0("mean_", k)]] <- s / length(idx); out[[paste0("detect_", k)]] <- d / length(idx)
  cat(k, length(idx), "done\n")
}
fines <- sort(unique(na.omit(fine)))
outf <- data.frame(gene = toupper(genes), dataset = "bladder_Chen2020", stringsAsFactors = FALSE); nfine <- integer(0)
for (k in fines) {
  idx <- which(fine == k); nfine[k] <- length(idx)
  s <- numeric(nrow(e$log2cpm)); d <- numeric(nrow(e$log2cpm))
  for (st in seq(1, length(idx), by = 2000)) {
    sub <- idx[st:min(st + 1999, length(idx))]; m <- as.matrix(e$log2cpm[, sub, drop = FALSE])
    s <- s + rowSums(m); d <- d + rowSums(m > 0)
  }
  outf[[paste0("mean_", k)]] <- s / length(idx); outf[[paste0("detect_", k)]] <- d / length(idx)
}
dir.create(file.path(root, "data/processed"), showWarnings = FALSE)
f1 <- file.path(root, "data/processed", paste0("sc_gene_by_class_bladder_Chen2020_", out_date, ".csv"))
f2 <- file.path(root, "data/processed", paste0("sc_gene_by_finetype_bladder_Chen2020_", out_date, ".csv"))
write.csv(out, f1, row.names = FALSE, fileEncoding = "UTF-8"); write.csv(outf, f2, row.names = FALSE, fileEncoding = "UTF-8")
cnt <- rbind(data.frame(dataset = "bladder_Chen2020", level = "class", label = names(ncell), n_cells = as.integer(ncell)),
             data.frame(dataset = "bladder_Chen2020", level = "fine", label = names(nfine), n_cells = as.integer(nfine)))
write.csv(cnt, file.path(root, "results", paste0("step1_sc_cell_counts_bladder_Chen2020_", out_date, ".csv")), row.names = FALSE, fileEncoding = "UTF-8")
print(cnt[cnt$level == "class", ])
cat("來源檔 md5：", tools::md5sum(f), "\n寫出：", f1, "\n")
