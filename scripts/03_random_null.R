# 03_random_null.R — Step 3 隨機空分布（設計 v2.1 Step 3）
# 三種空分布，每種每 (k, 世代) NSET 組；同一組隨機基因的 ID 跨世代重用（先抽好 set 表存檔）。
#   N1：全基因組隨機 k 個，等權重、隨機正負號（基因對：隨機 k 對、隨機方向；基因集：同大小隨機集 ssGSEA）
#   N2（主）：全基因組隨機 k 個，套用該 signature 自己係數向量的隨機排列（基因對：成對係數排列）
#   N3：該 signature 起始基因池（signatures/n3_gene_pool_map_20260929.csv）隨機 k 個，權重為 TCGA OS 單變項 Cox 係數
#   型別規則：加權線性 N1/N2/N3；基因對 N1/N2；基因集 N1；近似計分（等權重）N1/N3。
# 抽樣池：九世代皆可測且非零變異的基因（gene_universe.csv n_cohorts == 9）。
# 遮蔽：每個世代對每組隨機組遮蔽與該 signature 在該世代相同數目的基因（貢獻設 0），遮蔽順序預先抽好、跨世代共用。
# 隨機組不折疊、Uno C；z-score 與 center 兩版各自重算（基因對與基因集兩版分數相同，算一次共用）。
# 判定校準：對主要空分布（N2；無 N2 者 N1）中 Uno C 高於自身第 95 百分位的組，計算與 Step 2 相同的校正 HR，
#   存 hr 與 hr_lo，Step 4 與 Step 11 可依任何門檻（0.55/0.60/0.65、95/97.5）重算偶然重現率。
# 用法：Rscript 03_random_null.R <date> <NSET> <NCORE> [tag] [mode]
# mode = metapcna：敏感度，signature 與隨機組分數同步對 meta-PCNA 指數殘差化（Step 2 分析樣本內 OLS 殘差）後再算 Uno C 與校正 HR；
#   指數 = Venet 2011 Table S1 基因（results/metapcna_genes_mapped_<date>.csv）世代內 z-score 後樣本中位數（03b 試跑）。
# 輸入：cohorts_norm_v3.rds、scores_<date>(.rds|_center.rds)、scoring_log_<date>(|_center).csv、step2_performance_<date>.csv、
#       gene_universe.csv、n3_gene_pool_map_20260929.csv、data/reference/ImmPort_all_gene_lists_20260929.gmt、msigdbr Hallmark
# 輸出：results/random_null_distributions_<date><tag>.rds（完整分布、set 表、單變項權重）
#       results/step3_null_summary_<date><tag>.csv、results/step3_calibration_<date><tag>.csv、results/step3_chance_count_<date><tag>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix); library(parallel) })
rc <- "C:/專案/PDL1_manuscript/路線C_benchmark_20260919"; setwd(rc)
args <- commandArgs(trailingOnly = TRUE)
date  <- if (length(args) >= 1) args[1] else "20260929"
NSET  <- if (length(args) >= 2) as.integer(args[2]) else 1000L
NCORE <- if (length(args) >= 3) as.integer(args[3]) else 8L
tag   <- if (length(args) >= 4) args[4] else ""
MODE  <- if (length(args) >= 5) args[5] else "main"
stopifnot(MODE %in% c("main", "metapcna"))
log <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
source("scripts/lib_step2.R")
log("Step 3 start: date", date, "NSET", NSET, "NCORE", NCORE, "tag", tag, "mode", MODE)

co <- readRDS("data/processed/cohorts_norm_v3.rds")
perf <- fread(sprintf("results/step2_performance_%s.csv", date), colClasses = list(character = "pmid"))
slog <- list(zscore = fread(sprintf("results/scoring_log_%s.csv", date)), center = fread(sprintf("results/scoring_log_%s_center.csv", date)))
SC <- list(zscore = readRDS(sprintf("results/scores_%s.rds", date)), center = readRDS(sprintf("results/scores_%s_center.rds", date)))
U <- fread("data/processed/gene_universe.csv")[n_cohorts == 9, gene_symbol]
# gene_universe.csv 只記可測；設計要求九世代皆非零變異，這裡再排除任一世代 SD = 0 者（GSE31684 141、UROMOL 1）
sd0 <- unique(unlist(lapply(co, function(x) { s <- apply(as.matrix(x$expr[U, ]), 1, sd); U[!(s > 0)] })))
log("universe: measurable in 9 cohorts", length(U), "| zero variance in >= 1 cohort", length(sd0))
U <- setdiff(U, sd0); nU <- length(U)
pool_map <- fread("signatures/n3_gene_pool_map_20260929.csv")

## N3 起始基因池
imm <- unique(unlist(lapply(strsplit(readLines("data/reference/ImmPort_all_gene_lists_20260929.gmt"), "\t"), function(x) x[-(1:2)])))
hall <- msigdbr::msigdbr(species = "Homo sapiens", collection = "H")
hall <- unique(hall$gene_symbol[hall$gs_name == "HALLMARK_INFLAMMATORY_RESPONSE"])
pools <- list(GENOME = seq_len(nU), IMMPORT = which(U %in% imm), HALLMARK_INFLAMMATORY_RESPONSE = which(U %in% hall))
log("universe", nU, "| pool sizes:", paste(names(pools), sapply(pools, length), collapse = "; "),
    "| ImmPort genes", length(imm), "Hallmark genes", length(hall))

## signature 資訊：型別、k、係數向量、空分布種類
num <- function(x) suppressWarnings(as.numeric(x))
sigs <- unique(perf$signature_id)
info <- list()
for (sid in sigs) {
  pm <- sub(".*_", "", sid)
  f <- list.files("signatures", pattern = paste0("^", pm, "_.*\\.csv$"), full.names = TRUE)[1]
  gt <- fread(f, encoding = "UTF-8", colClasses = "character"); gt <- gt[!is.na(gene_symbol) & gene_symbol != ""]
  st <- slog$zscore[signature_id == sid & cohort != "TCGA" & status %in% c("weighted_linear", "equal_weight", "gene_pair", "gene_set"), unique(status)]
  stopifnot(length(st) == 1)
  k <- nrow(gt); stopifnot(all(slog$zscore[signature_id == sid, n_genes] == k))
  coef <- num(gt$coefficient)
  w <- switch(st, weighted_linear = { coef[is.na(coef)] <- 0; coef }, gene_pair = { coef[is.na(coef)] <- 1; coef }, NULL)
  nulls <- switch(st, weighted_linear = c("N1", "N2", "N3"), gene_pair = c("N1", "N2"), gene_set = "N1", equal_weight = c("N1", "N3"))
  pool <- pool_map[signature_id == sid, n3_pool]
  if ("N3" %in% nulls) stopifnot(pool %in% names(pools))
  info[[sid]] <- list(sid = sid, type = st, k = k, coef = w, nulls = nulls, primary = if ("N2" %in% nulls) "N2" else "N1", pool = pool)
}
log("signatures:", length(info), "| types:", paste(names(table(sapply(info, `[[`, "type"))), table(sapply(info, `[[`, "type")), collapse = " "))

## 隨機 set 表（seed 2026 之後依固定順序抽；跨世代與跨 signature 共用同 k 的表）
draw_mat <- function(n, k, pool) t(vapply(seq_len(n), function(i) pool[sample.int(length(pool), k)], integer(k)))
draw_perm <- function(n, k) t(vapply(seq_len(n), function(i) sample.int(k), integer(k)))
draw_sign <- function(n, k) matrix(sample(c(-1, 1), n * k, replace = TRUE), n, k)
ks_lin  <- sort(unique(unlist(lapply(info, function(x) if (x$type != "gene_pair") x$k))))
ks_pair <- sort(unique(unlist(lapply(info, function(x) if (x$type == "gene_pair") x$k))))
n3_keys <- unique(unlist(lapply(info, function(x) if ("N3" %in% x$nulls) paste(x$pool, x$k, sep = "|"))))
n3_keys <- n3_keys[order(sub("\\|.*", "", n3_keys), as.integer(sub(".*\\|", "", n3_keys)))]
SETS <- list(lin = list(), pair = list(), n3 = list())
for (k in ks_lin) SETS$lin[[as.character(k)]] <- list(genes = draw_mat(NSET, k, seq_len(nU)), sign = draw_sign(NSET, k), perm = draw_perm(NSET, k), mo = draw_perm(NSET, k))
for (k in ks_pair) {
  ab <- draw_mat(NSET, 2 * k, seq_len(nU))
  SETS$pair[[as.character(k)]] <- list(A = ab[, 1:k, drop = FALSE], B = ab[, k + 1:k, drop = FALSE], sign = draw_sign(NSET, k), perm = draw_perm(NSET, k), mo = draw_perm(NSET, k))
}
for (key in n3_keys) { pl <- sub("\\|.*", "", key); k <- as.integer(sub(".*\\|", "", key))
  SETS$n3[[key]] <- list(genes = draw_mat(NSET, k, pools[[pl]]), mo = draw_perm(NSET, k)) }
log("set tables: lin k =", paste(ks_lin, collapse = ","), "| pair k =", paste(ks_pair, collapse = ","), "| N3 keys", length(n3_keys))

## N3 權重：TCGA OS 單變項 Cox（z-score 版係數 per SD；center 版 = beta_z / sd_TCGA，即 per log 單位）
tc <- co$TCGA; okt <- !is.na(tc$clin$OS.time) & tc$clin$OS.time > 0 & !is.na(tc$clin$OS)
mt <- as.matrix(tc$expr[U, tc$clin$sample[okt]]); sd_t <- apply(mt, 1, sd)
zt <- (mt - rowMeans(mt)) / sd_t; tt <- tc$clin$OS.time[okt]; et <- tc$clin$OS[okt]
beta_z <- vapply(seq_len(nU), function(j) tryCatch(coxph(Surv(tt, et) ~ zt[j, ])$coefficients[1], error = function(err) 0), numeric(1))
beta_z[!is.finite(beta_z)] <- 0
UNI <- list(zscore = beta_z, center = beta_z / sd_t)
log("TCGA univariate Cox done: n", sum(okt), "events", sum(et), "| median |beta_z|", round(median(abs(beta_z)), 3))
rm(mt, zt)

## 世代資料（z 與中心化在全世代樣本上算，與 Step 1 相同；再取 Step 2 的存活可用樣本）
cohorts <- unique(perf$cohort)
if (MODE == "metapcna") mpg <- fread(sprintf("results/metapcna_genes_mapped_%s.csv", date))$symbol
CD <- list()
for (cn in cohorts) {
  g <- get_cohort(cn, co); src <- g$def$src; exf <- co[[src]]$expr
  stopifnot(all(U %in% rownames(exf)))
  m <- as.matrix(exf[U, ]); mu <- rowMeans(m); sdv <- apply(m, 1, sd); stopifnot(all(sdv > 0))
  cols <- match(g$cl$sample, colnames(m))
  pc <- NULL
  if (MODE == "metapcna") { mg <- intersect(mpg, rownames(exf)); mm <- as.matrix(exf[mg, ]); msd <- apply(mm, 1, sd); mm <- mm[msd > 0, , drop = FALSE]
    pc <- apply((mm - rowMeans(mm)) / apply(mm, 1, sd), 2, median)[g$cl$sample] }
  need_full <- any(sapply(info, function(x) x$type == "gene_set"))
  CD[[cn]] <- list(cn = cn, src = src, t = g$t, e = g$e, X = g$def$covs(g$cl), single = g$def$single, samples = g$cl$sample,
                   tZ = list(zscore = t(((m - mu) / sdv)[, cols]), center = t((m - mu)[, cols])), R = m[, cols],
                   full = if (need_full) as.matrix(exf) else NULL, pc = pc)
  log("cohort", cn, "n", length(g$t), "events", sum(g$e))
}
rm(co); invisible(gc())

## 隨機組分數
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

## 單一 task：signature × 計分版本
run_task <- function(task) {
  sid <- task$sid; variant <- task$variant; inf <- info[[sid]]; out <- list(); t0 <- Sys.time()
  sc <- SC[[variant]][[sid]]
  for (cn in perf[signature_id == sid & variant == task$variant, cohort]) {
    c0 <- CD[[cn]]; s <- sc[[c0$src]]
    sco <- s$score[match(c0$samples, s$sample)]; ok <- !is.na(sco)
    t <- c0$t[ok]; e <- c0$e[ok]; X <- c0$X[ok, , drop = FALSE]
    if (MODE == "metapcna") { Q <- qr(cbind(1, c0$pc[ok])); sco[ok] <- qr.resid(Q, sco[ok]) }
    obs <- uno_c(t, e, as.numeric(scale(sco[ok])))
    m <- slog[[variant]][signature_id == sid & cohort == c0$src, n_missing]
    for (nl in inf$nulls) {
      S <- null_scores(inf, nl, c0, variant, m)[ok, , drop = FALSE]
      if (MODE == "metapcna") S <- qr.resid(Q, S)
      C <- apply(S, 2, function(v) if (sd(v) > 0) uno_c(t, e, v) else NA_real_)
      hr <- hr_lo <- rep(NA_real_, NSET)
      if (nl == inf$primary) {
        q95 <- quantile(C, 0.95, na.rm = TRUE)
        for (i in which(C > q95)) { h <- adj_hr(t, e, as.numeric(scale(S[, i])), X, c0$single); hr[i] <- h$hr; hr_lo[i] <- h$lo }
      }
      out[[paste(sid, cn, variant, nl, sep = "|")]] <- list(signature_id = sid, cohort = cn, variant = variant, null = nl, k = inf$k, n_masked = m,
                                                           obs = obs, C = C, hr = hr, hr_lo = hr_lo)
    }
  }
  cat(format(Sys.time(), "%H:%M:%S"), "task", sid, variant, "done in", round(as.numeric(difftime(Sys.time(), t0, units = "secs"))), "s\n")
  out
}

## 基因對與基因集兩版分數相同：確認後只跑 zscore 並複製到 center
same_both <- sapply(sigs, function(sid) info[[sid]]$type %in% c("gene_pair", "gene_set"))
for (sid in sigs[same_both]) for (src in names(SC$zscore[[sid]])) stopifnot(isTRUE(all.equal(SC$zscore[[sid]][[src]]$score, SC$center[[sid]][[src]]$score)))
tasks <- c(lapply(sigs, function(s) list(sid = s, variant = "zscore")), lapply(sigs[!same_both], function(s) list(sid = s, variant = "center")))
# 重的 task（基因對 k 大、基因集）先排
cost <- sapply(tasks, function(tk) { x <- info[[tk$sid]]; if (x$type == "gene_set") 1e6 else if (x$type == "gene_pair") 100 * x$k else length(x$nulls) })
tasks <- tasks[order(-cost)]
log("tasks:", length(tasks), "(pair/set signatures run once:", sum(same_both), ")")

tmpf <- file.path(tempdir(), "step3_worker_env.rds")
saveRDS(list(info = info, SETS = SETS, UNI = UNI, CD = CD, SC = SC, slog = slog, perf = perf, U = U, NSET = NSET, MODE = MODE), tmpf)
cl <- makeCluster(NCORE, outfile = "")
clusterExport(cl, c("tmpf", "rc"))
clusterEvalQ(cl, { suppressPackageStartupMessages({ library(data.table); library(survival); library(Matrix) }); setwd(rc)
  source("scripts/lib_step2.R"); env <- readRDS(tmpf); list2env(env, globalenv()); NULL })
clusterExport(cl, c("mask_w", "lin_scores", "null_scores", "run_task"))
res <- parLapplyLB(cl, tasks, run_task)
stopCluster(cl); unlink(tmpf)
res <- unlist(res, recursive = FALSE)
# 複製基因對與基因集到 center
for (key in names(res)) { r <- res[[key]]
  if (same_both[[r$signature_id]] && r$variant == "zscore") { r$variant <- "center"; res[[paste(r$signature_id, r$cohort, "center", r$null, sep = "|")]] <- r } }
log("null distributions computed:", length(res))

## 與 Step 2 的一致性檢查（觀察值 Uno C）
chk <- unique(rbindlist(lapply(res, function(r) data.table(signature_id = r$signature_id, cohort = r$cohort, variant = r$variant, obs = r$obs))))
chk <- merge(chk, perf[, .(signature_id, cohort, variant, uno_c)], by = c("signature_id", "cohort", "variant"))
if (MODE == "main") {
  log("obs vs Step 2 Uno C: rows", nrow(chk), "max |diff|", signif(max(abs(chk$obs - chk$uno_c)), 3))
  stopifnot(nrow(chk) == nrow(perf), max(abs(chk$obs - chk$uno_c)) < 1e-8)
} else {  # 殘差化後的觀察值對照 03b 試跑（zscore 版）
  pil <- fread(sprintf("results/metapcna_pilot_%s.csv", date)); pc_chk <- merge(chk[variant == "zscore"], pil, by = c("signature_id", "cohort"))
  log("metapcna obs vs 03b pilot resid Uno C: rows", nrow(pc_chk), "max |diff|", signif(max(abs(pc_chk$obs - pc_chk$uno_c_resid)), 3))
  stopifnot(nrow(chk) == nrow(perf), max(abs(pc_chk$obs - pc_chk$uno_c_resid)) < 1e-8)
}

## 摘要
sumr <- rbindlist(lapply(res, function(r) { C <- r$C[!is.na(r$C)]; q <- quantile(C, c(.05, .50, .95, .975))
  data.table(signature_id = r$signature_id, cohort = r$cohort, variant = r$variant, null = r$null, primary_null = r$null == info[[r$signature_id]]$primary,
             k = r$k, n_masked = r$n_masked, n_valid = length(C), obs_uno_c = r$obs, p05 = q[1], p50 = q[2], p95 = q[3], p975 = q[4],
             pct_rank = mean(C < r$obs), emp_p = (1 + sum(C >= r$obs)) / (1 + length(C)),
             obs_gt_p95 = r$obs > q[3], obs_gt_p975 = r$obs > q[4], obs_lt_p05 = r$obs < q[1]) }))
sumr <- merge(sumr, perf[, .(signature_id, cohort, variant, layer, independence, scope_claim, tier, eligible_main)], by = c("signature_id", "cohort", "variant"))
sumr[, emp_p_bh := p.adjust(emp_p, "BH"), by = .(cohort, variant, null)]
setorder(sumr, variant, signature_id, cohort, null)
fwrite(sumr, sprintf("results/step3_null_summary_%s%s.csv", date, tag))

## 判定校準：Step 4 完整規則（Uno C ≥ thr、優於主要空分布第 pct 百分位、校正 HR 95% CI 下限 > 1）套到主要空分布每一組
pass_vec <- function(r, thr, pct) { q <- quantile(r$C, pct, na.rm = TRUE); p <- r$C >= thr & r$C > q & r$hr_lo > 1; p[is.na(p)] <- FALSE; p }
calib <- list(); cnt <- list()
for (vr in c("zscore", "center")) for (thr in c(0.55, 0.60, 0.65)) for (pct in c(0.95, 0.975)) {
  allpass <- list()
  for (sid in sigs) {
    inf <- info[[sid]]; el <- perf[signature_id == sid & variant == vr & eligible_main == TRUE, cohort]
    rows <- lapply(perf[signature_id == sid & variant == vr, cohort], function(cn) res[[paste(sid, cn, vr, inf$primary, sep = "|")]])
    names(rows) <- sapply(rows, `[[`, "cohort")
    pv <- lapply(rows, pass_vec, thr = thr, pct = pct)
    ap <- if (length(el)) Reduce(`&`, pv[el]) else rep(NA, NSET)
    if (length(el) && inf$type %in% c("weighted_linear", "gene_pair", "gene_set") && perf[signature_id == sid, tier[1]] == "complete") allpass[[sid]] <- ap
    calib[[length(calib) + 1]] <- data.table(signature_id = sid, variant = vr, threshold = thr, percentile = pct, primary_null = inf$primary, k = inf$k,
      tier = perf[signature_id == sid, tier[1]], n_eligible_cohorts = length(el), eligible_cohorts = paste(el, collapse = ";"),
      chance_all_eligible = if (length(el)) mean(ap) else NA_real_,
      chance_by_cohort = paste(sprintf("%s=%.4f", names(pv), sapply(pv, mean)), collapse = ";"))
  }
  am <- do.call(cbind, allpass)
  cnt[[length(cnt) + 1]] <- data.table(variant = vr, threshold = thr, percentile = pct, set_index = seq_len(NSET), n_signatures = ncol(am), chance_count = rowSums(am))
}
calib <- rbindlist(calib); cnt <- rbindlist(cnt)
fwrite(calib, sprintf("results/step3_calibration_%s%s.csv", date, tag))
fwrite(cnt, sprintf("results/step3_chance_count_%s%s.csv", date, tag))

saveRDS(list(meta = list(date = date, NSET = NSET, seed = 2026, universe = U, pools = lapply(pools, function(i) U[i]), created = Sys.time(),
                         mode = MODE, note = "C = Uno C of each random set; hr/hr_lo computed only for primary-null sets with C > own 95th percentile"),
             info = info, sets = SETS, uni_weights = UNI, null = res),
        sprintf("results/random_null_distributions_%s%s.rds", date, tag))

## 螢幕摘要
cat("\n=== N2/N1 primary null, zscore: signatures above own 95th percentile ===\n")
print(sumr[variant == "zscore" & primary_null == TRUE, .(n = .N, med_p95 = round(median(p95), 3), n_gt_p95 = sum(obs_gt_p95), n_lt_p05 = sum(obs_lt_p05),
                                                        n_elig = sum(eligible_main), n_elig_gt_p95 = sum(obs_gt_p95 & eligible_main)), by = cohort])
cat("\n=== chance of reproducing in all eligible cohorts (thr 0.60, p95), complete tier ===\n")
print(calib[threshold == 0.60 & percentile == 0.95 & tier == "complete" & n_eligible_cohorts > 0,
            .(n_sig = .N, expected_chance_count = round(sum(chance_all_eligible), 3), median_rate = signif(median(chance_all_eligible), 3)), by = variant])
print(cnt[threshold == 0.60 & percentile == 0.95, .(n_sig = n_signatures[1], mean = mean(chance_count), q95 = quantile(chance_count, .95), max = max(chance_count)), by = variant])
log("saved")
