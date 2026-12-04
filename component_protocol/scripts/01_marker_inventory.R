# 路線 F Step F1 前置：標記集覆蓋率盤點（不碰存活）
# 用法：Rscript --encoding=UTF-8 scripts/01_marker_inventory.R <out_date>
# 輸入：路線 C、D 的 signature 索引與逐篇基因檔、MCP-counter 標記、meta-PCNA
# 輸出：results/step1_marker_inventory_<date>.csv（每 signature × 類別的基因數）
#       results/step1_marker_inventory_summary_<date>.csv
set.seed(2026)
args <- commandArgs(trailingOnly = TRUE)
out_date <- if (length(args) >= 1) args[1] else format(Sys.Date(), "%Y%m%d")

root  <- normalizePath(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), ".."))
projC <- file.path(root, "..", "路線C_benchmark_20260919")
projD <- file.path(root, "..", "companion_project")

read_csv_u8 <- function(f) read.csv(f, stringsAsFactors = FALSE, fileEncoding = "UTF-8", check.names = FALSE)

# ---- 標記集 ----
mcp <- read.delim(file.path(projD, "data/reference/MCPcounter_genes_20261005.txt"),
                  stringsAsFactors = FALSE, check.names = FALSE)
names(mcp)[1:2] <- c("gene", "population")
pcna <- read_csv_u8(file.path(projD, "data/reference/metaPCNA_Venet2011_TableS1.csv"))
pcna_genes <- unique(toupper(trimws(pcna[[1]])))
cat("MCP-counter 基因數：", nrow(mcp), "；類別：", paste(unique(mcp$population), collapse = " | "), "\n")
cat("meta-PCNA 基因數：", length(pcna_genes), "\n")

# 六大類對照
big6 <- c("T cells" = "lymphoid", "CD8 T cells" = "lymphoid", "Cytotoxic lymphocytes" = "lymphoid",
          "NK cells" = "lymphoid", "B lineage" = "lymphoid",
          "Monocytic lineage" = "myeloid", "Myeloid dendritic cells" = "myeloid", "Neutrophils" = "myeloid",
          "Endothelial cells" = "endothelial", "Fibroblasts" = "stromal")
stopifnot(all(unique(mcp$population) %in% names(big6)))

# 歸屬規則 3.2：增殖優先；多類別時取較細者
fine_priority <- c("CD8 T cells", "NK cells", "Cytotoxic lymphocytes", "T cells", "B lineage",
                   "Myeloid dendritic cells", "Neutrophils", "Monocytic lineage",
                   "Endothelial cells", "Fibroblasts")
assign_gene <- function(g) {
  g <- toupper(g)
  if (g %in% pcna_genes) return("Proliferation")
  pops <- mcp$population[toupper(mcp$gene) == g]
  if (length(pops) == 0) return("Unassigned")
  pops[order(match(pops, fine_priority))][1]
}

# ---- 讀 signature ----
load_sigs <- function(proj, label) {
  idx <- read_csv_u8(file.path(proj, "signatures/signature_index.csv"))
  files <- list.files(file.path(proj, "signatures"), pattern = "^[0-9]+_.*\\.csv$", full.names = TRUE)
  out <- list()
  for (f in files) {
    d <- tryCatch(read_csv_u8(f), error = function(e) NULL)
    if (is.null(d) || !"pmid" %in% names(d)) next
    pm <- as.character(d$pmid[1])
    sid <- idx$signature_id[as.character(idx$pmid) == pm]
    if (length(sid) == 0 || is.na(sid[1])) next
    gs <- if ("gene_symbol" %in% names(d)) d$gene_symbol else d$gene_symbol_reported
    gs <- unique(toupper(trimws(gs[!is.na(gs) & gs != ""])))
    coef_ok <- if ("coefficient" %in% names(d)) sum(!is.na(suppressWarnings(as.numeric(d$coefficient)))) else NA
    out[[length(out) + 1]] <- data.frame(cancer = label, signature_id = sid[1], pmid = pm,
                                          n_genes = length(gs), n_coef = coef_ok,
                                          genes = I(list(gs)), stringsAsFactors = FALSE)
  }
  do.call(rbind, out)
}
sC <- load_sigs(projC, "bladder")
sD <- load_sigs(projD, "kidney")
sigs <- rbind(sC, sD)
cat("讀到 signature：膀胱", nrow(sC), "、腎", nrow(sD), "\n")

# ---- 盤點 ----
cats <- c(fine_priority, "Proliferation", "Unassigned")
rows <- lapply(seq_len(nrow(sigs)), function(i) {
  a <- vapply(sigs$genes[[i]], assign_gene, character(1))
  tab <- table(factor(a, levels = cats))
  b6 <- ifelse(a == "Proliferation", "proliferation", ifelse(a == "Unassigned", "unassigned", big6[a]))
  tab6 <- table(factor(b6, levels = c("lymphoid", "myeloid", "stromal", "endothelial", "proliferation", "unassigned")))
  n_assigned_classes <- sum(tab6[c("lymphoid", "myeloid", "stromal", "endothelial", "proliferation")] >= 2)
  data.frame(cancer = sigs$cancer[i], signature_id = sigs$signature_id[i], pmid = sigs$pmid[i],
             n_genes = sigs$n_genes[i], n_coef = sigs$n_coef[i],
             as.list(setNames(as.integer(tab), paste0("n_", gsub(" ", "_", cats)))),
             as.list(setNames(as.integer(tab6), paste0("big6_", names(tab6)))),
             prop_assigned = round(1 - tab6["unassigned"] / sigs$n_genes[i], 3),
             n_classes_ge2 = n_assigned_classes,
             pair_lymph_myeloid = as.integer(tab6["lymphoid"] >= 2 & tab6["myeloid"] >= 2),
             pair_lymph_stromal = as.integer(tab6["lymphoid"] >= 2 & tab6["stromal"] >= 2),
             pair_any_opposing = as.integer(n_assigned_classes >= 2),
             check.names = FALSE, stringsAsFactors = FALSE)
})
inv <- do.call(rbind, rows)
dir.create(file.path(root, "results"), showWarnings = FALSE)
f1 <- file.path(root, "results", paste0("step1_marker_inventory_", out_date, ".csv"))
write.csv(inv, f1, row.names = FALSE, fileEncoding = "UTF-8")

summ <- do.call(rbind, lapply(split(inv, inv$cancer), function(d) {
  data.frame(cancer = d$cancer[1], n_signatures = nrow(d),
             median_genes = median(d$n_genes),
             median_prop_assigned = median(d$prop_assigned),
             n_prop_assigned_ge_0.3 = sum(d$prop_assigned >= 0.3),
             n_two_or_more_classes = sum(d$n_classes_ge2 >= 2),
             n_lymph_myeloid = sum(d$pair_lymph_myeloid),
             n_lymph_stromal = sum(d$pair_lymph_stromal),
             n_with_proliferation_ge2 = sum(d$big6_proliferation >= 2),
             stringsAsFactors = FALSE)
}))
f2 <- file.path(root, "results", paste0("step1_marker_inventory_summary_", out_date, ".csv"))
write.csv(summ, f2, row.names = FALSE, fileEncoding = "UTF-8")
print(summ)
cat("寫出：", f1, "\n     ", f2, "\n")
