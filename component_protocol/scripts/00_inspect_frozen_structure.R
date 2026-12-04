# 只印世代物件的結構（元素名、expr 維度、clin 欄位名），不印任何臨床值
args <- commandArgs(trailingOnly = TRUE)
for (cancer in c("bladder", "kidney")) {
  co <- readRDS(sprintf("data/processed/cohorts_norm_%s_frozen_20261103.rds", cancer))
  cat("==", cancer, "| cohorts:", paste(names(co), collapse = ","), "\n")
  for (cn in names(co)) {
    x <- co[[cn]]
    cat(cn, "| elements:", paste(names(x), collapse = ","), "| expr:", paste(dim(x$expr), collapse = "x"))
    cl <- x$clin; if (!is.null(cl)) cat(" | clin cols:", paste(colnames(cl), collapse = ","), "| clin rows:", nrow(cl), "| rownames==expr cols:", identical(rownames(cl), colnames(x$expr)))
    cat("\n")
  }
}
