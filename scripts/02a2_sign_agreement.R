# 02a2_sign_agreement.R — Step 2a 補充：每個 signature 基因係數正負 vs TCGA 單變項 Cox 方向的一致率
suppressPackageStartupMessages({ library(data.table); library(survival) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
co <- readRDS("data/processed/cohorts_norm_v3.rds"); cl <- co$TCGA$clin; ex <- co$TCGA$expr
idx <- fread("signatures/signature_index.csv", encoding = "UTF-8", colClasses = list(character = "pmid"))
fid <- fread("results/fidelity_check_20260929.csv")[variant == "zscore"]
out <- list()
for (i in seq_len(nrow(idx))) {
  f <- list.files("signatures", pattern = paste0("^", idx$pmid[i], "_.*[.]csv$"), full.names = TRUE)[1]; if (is.na(f)) next
  g <- fread(f, encoding = "UTF-8", colClasses = "character")
  g <- g[gene_symbol %in% rownames(ex) & !is.na(suppressWarnings(as.numeric(coefficient)))]
  if (nrow(g) == 0) next
  agree <- sapply(seq_len(nrow(g)), function(j) {
    z <- as.numeric(scale(ex[g$gene_symbol[j], cl$sample]))
    fit <- tryCatch(coxph(Surv(cl$OS.time, cl$OS) ~ z), error = function(e) NULL)
    if (is.null(fit)) return(NA)
    sign(coef(fit)) == sign(as.numeric(g$coefficient[j]))
  })
  out[[i]] <- data.table(signature_id = idx$signature_id[i], pmid = idx$pmid[i], n_genes_coef = nrow(g),
                         n_agree = sum(agree, na.rm = TRUE), frac_agree = mean(agree, na.rm = TRUE))
}
out <- rbindlist(out)
out <- merge(out, fid[, .(signature_id, uno_c, fidelity_flag, gap_auc)], by = "signature_id", all.x = TRUE)
fwrite(out, "results/fidelity_sign_agreement_20260929.csv")
cat("median frac_agree all:", round(median(out$frac_agree), 2),
    " flagged:", round(median(out$frac_agree[out$fidelity_flag == TRUE], na.rm = TRUE), 2),
    " unflagged:", round(median(out$frac_agree[out$fidelity_flag == FALSE], na.rm = TRUE), 2), "\n")
cat("signatures with frac_agree < 0.5:\n")
print(out[frac_agree < 0.5][order(frac_agree)][, .(signature_id, n_genes_coef, n_agree, frac_agree = round(frac_agree, 2), uno_c = round(uno_c, 3), fidelity_flag)])
cat("\nflagged, sorted by agreement:\n")
print(out[fidelity_flag == TRUE][order(frac_agree)][, .(signature_id, n_genes_coef, frac_agree = round(frac_agree, 2), uno_c = round(uno_c, 3), gap_auc = round(gap_auc, 3))])
