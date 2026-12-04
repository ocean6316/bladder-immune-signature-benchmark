# 路線 F Step F3：隨機空分布（N4 細胞來源配對、N5 不配對）、虛擬面板、F-H1a／F-H1b 判定、N4 成分效度描述（凍結計畫 v4 1.3、1.4、3.2、4.4、6.13、6.14、6.16；附錄 B 05）
# 用法：Rscript --encoding=UTF-8 scripts/05_random_null.R <cancer: bladder|kidney> <out_date> [nset=1000] [ncore=14] [step4_date=20261104] [score_date=20261103]
# 讀：凍結世代物件（保留世代的終點、時間、分期；全部使用世代的表現量只供 N4 效度描述）、歸屬表、隨機池（HGNC 版）、合格世代表、層表、04 的 summary（分母、實際世代集合、觀察對立）、03 的計分紀錄。
# 隨機組：每個分母內 signature 各自獨立抽 N4、N5 各 nset 組（seed 2026，主程序依 signature id 排序依序抽：N4 基因、N5 基因、N4 遮蔽順序、N5 遮蔽順序）；
#         保留成分數、各位置係數的符號與絕對值；排除自身基因、組內不放回；世代集合固定為該 signature 實際使用的集合；每世代每成分遮蔽與真實 signature 相同數目的基因（遮蔽順序預先抽好、跨世代共用）。
# 面板：第 i 個虛擬面板 = 各 signature 的第 i 組；統計量 = 內含對立個數（並分次型 a／b、部分對立 6.13、不排共線 6.14）；分層面板：全部、層 A、層 B、層 A 有效子集。
# 判定：觀察數 > 面板第 95 百分位（6.16：第 97.5 百分位）；報完整分布與經驗 P（面板計數 ≥ 觀察數的比例）。
# 輸出：data/processed/step3_random_sets_<cancer>_<date>.rds   隨機組表（基因、遮蔽順序、遮蔽數、世代集合；md5 記入 inputs）
#       results/step3_null_sets_<cancer>_<date>.csv              每 signature × 空分布 × 組：可估計、對立、次型、部分對立、LRT p、M0 HR、M2 各成分 HR 與顯著
#       results/step3_panels_<cancer>_<date>.csv                 每空分布 × 面板：各分層的對立計數、次型、部分對立、不排共線
#       results/step3_judgement_<cancer>_<date>.csv              每空分布 × 分層 × 統計量：觀察數、面板分布、經驗 P、判定
#       results/step3_per_signature_<cancer>_<date>.csv          每 signature：N4／N5 的對立比例、部分對立比例、可估計比例
#       results/step3_n4_validity_sets_<cancer>_<date>.csv       N4 每組每具名成分：跨世代中位數 r、有效
#       results/step3_n4_validity_<cancer>_<date>.csv            各類別：真實 vs N4 有效比例與 |r| 中位數、差、「真實成分追蹤較緊」判定
#       results/step3_inputs_<cancer>_<date>.csv                 輸入檔 md5
set.seed(2026)
t_start <- Sys.time()
args <- commandArgs(trailingOnly = TRUE)
cancer <- args[1]; odate <- args[2]
NSET <- if (length(args) >= 3) as.integer(args[3]) else 1000L
NCORE <- if (length(args) >= 4) as.integer(args[4]) else 14L
s4date <- if (length(args) >= 5) args[5] else "20261104"
sdate <- if (length(args) >= 6) args[6] else "20261103"
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R")
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_models.R")
source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_null.R")
cfg <- rf_cfg(cancer)
att_file <- file.path(RF, "data/processed", sprintf("gene_attribution_%s_20261103m.csv", cancer))
pool_file <- file.path(RF, "data/processed", sprintf("pool_attribution_%s_hgnc_%s.csv", cancer, RF_FREEZE_DATE))
lay_file <- file.path(RF, "results", sprintf("step1_layers_%s_%s.csv", cancer, RF_FREEZE_DATE))
elig_file <- file.path(RF, "results", sprintf("step1_eligible_cohorts_%s.csv", RF_FREEZE_DATE))
val_file <- file.path(RF, "results", sprintf("step1_component_validity_summary_%s_%s.csv", cancer, RF_FREEZE_DATE))
s4_file <- file.path(RF, "results", sprintf("step4_summary_%s_%s.csv", cancer, s4date))
log_file <- file.path(RF, "results", sprintf("step2_scoring_log_%s_%s.csv", cancer, sdate))
rf_md5_check(c(cfg$cohorts, att_file, pool_file, lay_file, elig_file, val_file))
out <- function(stem, ext = "csv") file.path(RF, if (ext == "rds") "data/processed" else "results", sprintf("%s_%s_%s.%s", stem, cancer, odate, ext))
sets_file <- out("step3_random_sets", "rds")
PLAN_DENOM <- c(bladder = 27, kidney = 35)[[cancer]]
VALID_A <- RF_VALID_A[[cancer]]
options(width = 220)

## 分母與觀察值（04 summary：estimable == TRUE）
S4 <- fread(s4_file); E <- S4[estimable == TRUE]
E[, stratum_A := layer == "A"]; E[, stratum_B := layer == "B"]; E[, stratum_V := signature_id %in% VALID_A]
rf_lg(cancer, "| 分母（04 可估計）:", nrow(E), "| 計畫 4.9:", PLAN_DENOM, if (nrow(E) == PLAN_DENOM) "一致" else "不一致（需登記）", "| 層 A:", sum(E$stratum_A), "| 層 B:", sum(E$stratum_B), "| 有效子集:", sum(E$stratum_V))
if (nrow(E) != PLAN_DENOM) stop("分母與凍結計畫不一致，先查 04")

## 歸屬表 → 位置結構
att <- fread(att_file, colClasses = list(character = "pmid")); att <- att[signature_id %in% E$signature_id & !is.na(coefficient)]
ST <- lapply(setNames(E$signature_id, E$signature_id), function(sid) rf_sig_struct(rf_comp_v2(att[signature_id == sid])))
pool <- rf_load_pool(cancer)
rf_lg("pool:", nrow(pool), "genes |", paste(sprintf("%s=%d", names(table(pool$attribution)), as.integer(table(pool$attribution))), collapse = " "))

## 世代：表現量（全部使用世代，供遮蔽數與 N4 效度）、保留世代存活
co <- readRDS(cfg$cohorts)
EX <- lapply(co[cfg$use], function(x) { M <- as.matrix(x$expr); rownames(M) <- toupper(rownames(M)); M })
SURV <- setNames(lapply(cfg$holdout, function(cn) rf_surv_cohort(cancer, cn, co)), cfg$holdout)
rm(co); invisible(gc())
Zrows <- lapply(EX, function(M) rownames(rf_zrow(M)))
univ <- unique(pool$gene)
for (cn in cfg$holdout) if (!all(univ %in% Zrows[[cn]])) stop("池基因在世代 ", cn, " 不全可測：", sum(!univ %in% Zrows[[cn]]))
Zp <- lapply(setNames(cfg$holdout, cfg$holdout), function(cn) rf_zrow(EX[[cn]])[univ, , drop = FALSE])
rf_lg("保留世代池基因 Z：", paste(sprintf("%s %dx%d", names(Zp), sapply(Zp, nrow), sapply(Zp, ncol)), collapse = "; "))

## 抽樣（主程序，seed 2026 已設；依 signature id 排序）
SETS <- list()
for (sid in sort(E$signature_id)) {
  st <- ST[[sid]]; r <- E[signature_id == sid]
  cs <- strsplit(r$cohorts, ";")[[1]]
  G4 <- rf_draw_sets(st, pool, "N4", NSET); G5 <- rf_draw_sets(st, pool, "N5", NSET)
  O4 <- rf_draw_mask_orders(st, NSET); O5 <- rf_draw_mask_orders(st, NSET)
  SETS[[sid]] <- list(signature_id = sid, layer = r$layer, cs = cs, epv_req = r$epv_required, K = length(st$comps), comps = st$comps, n = st$n,
                      N4 = G4, N5 = G5, ord_N4 = O4, ord_N5 = O5, m = rf_missing_counts(st, Zrows, cfg$use), st = st)
}
saveRDS(SETS, sets_file)
rf_lg("隨機組表已存：", basename(sets_file), "| signatures:", length(SETS), "| nset:", NSET)
fwrite(data.table(file = c(cfg$cohorts, att_file, pool_file, lay_file, elig_file, val_file, s4_file, log_file, sets_file),
                  md5 = unname(tools::md5sum(c(cfg$cohorts, att_file, pool_file, lay_file, elig_file, val_file, s4_file, log_file, sets_file)))), out("step3_inputs"))
## 自我檢查：N4 各位置池類別 = 原歸屬；無自身基因；組內不重複
chk <- rbindlist(lapply(SETS, function(S) { st <- S$st; cls <- pool$attribution[match(S$N4[1, ], pool$gene)]
  data.table(signature_id = S$signature_id, n = st$n, K = S$K, class_match = all(cls == st$pos_class), no_self = !any(S$N4 %in% st$self | S$N5 %in% st$self),
             no_dup = all(apply(S$N4, 1, anyDuplicated) == 0) && all(apply(S$N5, 1, anyDuplicated) == 0), n_missing_total = paste(sapply(S$cs, function(cn) sum(S$m[[cn]])), collapse = ";")) }))
cat("\n=== 隨機組自我檢查（N4 類別配對、無自身基因、組內不重複、各世代遮蔽數）===\n"); print(chk[class_match == FALSE | no_self == FALSE | no_dup == FALSE]); cat("全部通過：", all(chk$class_match & chk$no_self & chk$no_dup), "\n")

## 平行評估：任務 = signature × 空分布 × 組塊
CH <- 250L; chunks <- split(seq_len(NSET), ceiling(seq_len(NSET) / CH))
tasks <- list(); for (sid in names(SETS)) for (nl in c("N4", "N5")) for (ci in seq_along(chunks)) tasks[[length(tasks) + 1]] <- list(sid = sid, null = nl, idx = chunks[[ci]])
run_task <- function(tk) {
  S <- SETS[[tk$sid]]; st <- S$st; G <- S[[tk$null]]; ORD <- S[[paste0("ord_", tk$null)]]
  rbindlist(lapply(tk$idx, function(i) {
    df <- rf_null_scores(G[i, ], st, ORD[[i]], S$m, Zp, S$cs)
    cbind(data.table(signature_id = tk$sid, null = tk$null, set = i), rf_null_eval(df, SURV, S$cs, st, S$epv_req))
  }), fill = TRUE)
}
rf_lg("平行評估：", length(tasks), "個任務，", NCORE, "核")
cl <- parallel::makeCluster(NCORE)
parallel::clusterEvalQ(cl, { source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF.R"); source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_models.R"); source("C:/專案/PDL1_manuscript/路線F_成分抵銷_20261103/scripts/lib_routeF_null.R"); NULL })
parallel::clusterExport(cl, c("SETS", "Zp", "SURV", "run_task"))
res <- parallel::parLapplyLB(cl, tasks, run_task)
parallel::stopCluster(cl)
NS <- rbindlist(res, fill = TRUE); NS <- merge(NS, E[, .(signature_id, layer, stratum_A, stratum_B, stratum_V, real_opposing = opposing, real_partial = partial_opposing)], by = "signature_id")
setorder(NS, null, signature_id, set)
fwrite(NS, out("step3_null_sets"))
rf_lg("評估完成：", nrow(NS), "組 | 不可估計：", sum(!NS$estimable), "（epv", sum(NS$status == "epv"), "、不收斂", sum(NS$status == "nonconvergence"), "、成分零變異", sum(NS$status == "component_constant"), "）")

## 面板
STRATA <- c(all = "all", A = "stratum_A", B = "stratum_B", validA = "stratum_V")
NS[, all := TRUE]
count_stat <- function(x, s) x[get(s) == TRUE, .(opposing = sum(opposing), a_summation = sum(opposing & subtype == "a_summation", na.rm = TRUE), b_masking = sum(opposing & subtype == "b_masking", na.rm = TRUE),
                                               partial_opposing = sum(partial_opposing), opposing_nocollin = sum(opposing_nocollin), inestimable = sum(!estimable), n_signatures = .N), by = .(null, set)]
PAN <- rbindlist(lapply(names(STRATA), function(s) { x <- count_stat(NS, STRATA[[s]]); x[, stratum := s]; x }))
setcolorder(PAN, c("null", "stratum", "set")); fwrite(PAN, out("step3_panels"))
obs_stat <- function(s) { x <- E[get(if (s == "all") "estimable" else STRATA[[s]]) == TRUE]
  data.table(stratum = s, statistic = c("opposing", "a_summation", "b_masking", "partial_opposing", "opposing_nocollin"), n_signatures = nrow(x),
             observed = c(sum(x$opposing), sum(x$opposing & x$subtype == "a_summation", na.rm = TRUE), sum(x$opposing & x$subtype == "b_masking", na.rm = TRUE), sum(x$partial_opposing), sum(x$opposing_nocollin))) }
OBS <- rbindlist(lapply(names(STRATA), obs_stat))
PANL <- melt(PAN, id.vars = c("null", "stratum", "set", "n_signatures"), measure.vars = c("opposing", "a_summation", "b_masking", "partial_opposing", "opposing_nocollin"), variable.name = "statistic", value.name = "count")
JUD <- merge(PANL[, .(n_panels = .N, mean = mean(count), sd = sd(count), p5 = quantile(count, .05), p50 = quantile(count, .5), p95 = quantile(count, .95), p95_type1 = quantile(count, .95, type = 1),
                      p975 = quantile(count, .975), max = max(count), P_ge1 = mean(count >= 1), P_ge2 = mean(count >= 2), P_ge3 = mean(count >= 3)), by = .(null, stratum, statistic)],
             OBS, by = c("stratum", "statistic"))
PO <- merge(PANL, OBS[, .(stratum, statistic, observed)], by = c("stratum", "statistic"))
JUD <- merge(JUD, PO[, .(P_ge_obs = mean(count >= observed)), by = .(null, stratum, statistic)], by = c("null", "stratum", "statistic"))
JUD[, supported_p95 := observed > p95]; JUD[, supported_p975 := observed > p975]
JUD[, hypothesis := fifelse(stratum == "all" & null == "N5", "F-H1a", fifelse(stratum == "all" & null == "N4", "F-H1b", fifelse(stratum == "A" & null == "N5", "layer A on N5 (1.4 third dimension row 2)", fifelse(stratum == "validA" & null == "N4", "layer A valid subset on N4 (1.4 third dimension row 1; descriptive)", "stratified panel (descriptive)"))))]
JUD[, cancer := cancer]; setcolorder(JUD, c("cancer", "hypothesis", "null", "stratum", "statistic", "n_signatures", "observed", "n_panels", "mean", "sd", "p5", "p50", "p95", "p95_type1", "p975", "max", "P_ge_obs", "P_ge1", "P_ge2", "P_ge3", "supported_p95", "supported_p975"))
fwrite(JUD, out("step3_judgement"))
## 每 signature
PS <- NS[, .(layer = layer[1], valid_subset = stratum_V[1], real_opposing = real_opposing[1], real_partial = real_partial[1], n_sets = .N, prop_estimable = mean(estimable), prop_opposing = mean(opposing),
             prop_a_summation = mean(opposing & subtype == "a_summation", na.rm = TRUE), prop_partial = mean(partial_opposing), prop_nocollin = mean(opposing_nocollin), prop_lrt_lt05 = mean(lrt_p < 0.05, na.rm = TRUE),
             prop_m0_lo_gt1 = mean(m0_hr_lo > 1, na.rm = TRUE), median_max_abs_r = median(max_abs_r_within, na.rm = TRUE)), by = .(signature_id, null)]
PS <- dcast(PS, signature_id + layer + valid_subset + real_opposing + real_partial ~ null, value.var = setdiff(names(PS), c("signature_id", "null", "layer", "valid_subset", "real_opposing", "real_partial")))
fwrite(PS, out("step3_per_signature"))

cat("\n=== 判定（觀察數 > 面板第 95 百分位；6.16 用第 97.5）===\n")
print(JUD[statistic == "opposing", .(hypothesis, null, stratum, n_signatures, observed, p50, p95, p975, max, mean = round(mean, 3), P_ge_obs, supported_p95, supported_p975)][order(null, stratum)])
cat("\n=== 面板分布：次型、部分對立（6.13）、不排共線（6.14）===\n")
print(JUD[statistic != "opposing", .(null, stratum, statistic, observed, mean = round(mean, 3), p50, p95, p975, max, P_ge_obs)][order(null, stratum, statistic)])
cat("\n=== 隨機組：可估計與各比例（全部分母）===\n")
print(NS[, .(n = .N, prop_estimable = round(mean(estimable), 4), prop_opposing = round(mean(opposing), 4), prop_partial = round(mean(partial_opposing), 4), prop_lrt_lt05 = round(mean(lrt_p < 0.05, na.rm = TRUE), 3), prop_m0_lo_gt1 = round(mean(m0_hr_lo > 1, na.rm = TRUE), 3), prop_collinear = round(mean(max_abs_r_within > 0.7 | max_vif > 5, na.rm = TRUE), 3)), by = .(null, layer)][order(null, layer)])
cat("\n=== 逐 signature 對立比例最高者（不作個別推論）===\n"); print(head(PS[order(-prop_opposing_N4)], 8)[, .(signature_id, layer, real_opposing, prop_opposing_N4, prop_opposing_N5, prop_partial_N4, prop_estimable_N4)])

## ---- N4 成分效度描述（3.2 規則；在全部使用世代的表現量上，與 02e 相同；只用 N4）----
REF <- rf_load_refs(); ref_cls <- names(REF)
VROWS <- list()
for (cn in cfg$use) {
  Ecn <- EX[[cn]]; Zfull <- rf_zrow(Ecn); if (!all(univ %in% rownames(Zfull))) stop("池基因在世代 ", cn, " 不全可測：", sum(!univ %in% rownames(Zfull)))
  Zc <- Zfull[univ, , drop = FALSE]; R0 <- rf_ref_score(Ecn, REF)
  for (sid in names(SETS)) {
    S <- SETS[[sid]]; st <- S$st
    for (k in intersect(st$comps, ref_cls)) {
      m_k <- S$m[[cn]][[k]]; n_avail <- sum(st$comp == k) - m_k
      if (n_avail < 2 || all(is.na(R0[, k]))) next
      M <- rf_null_comp_matrix(S$N4, st, k, S$ord_N4, m_k, Zc)
      r <- rf_row_spearman(M, R0[, k])
      ## 隨機組基因與該類參考標記重疊者：剔除後重算參考（與 02e 剔除成員基因一致）
      mk <- toupper(unlist(REF[[k]])); ov <- which(apply(S$N4, 1, function(g) any(g %in% mk)))
      for (i in ov) { Ri <- rf_ref_score(Ecn, REF, exclude = S$N4[i, ])[, k]; if (!all(is.na(Ri))) r[i] <- suppressWarnings(cor(M[i, ], Ri, method = "spearman")) }
      VROWS[[length(VROWS) + 1]] <- data.table(cohort = cn, signature_id = sid, component = k, set = seq_len(NSET), r_signed = r, n_overlap_refixed = length(ov), sum_coef = sum(st$coef[st$comp == k]))
    }
  }
  rf_lg("N4 效度：", cn, "done")
}
VR <- rbindlist(VROWS)
VS <- VR[!is.na(r_signed), .(n_cohorts_eval = .N, median_r_signed = median(r_signed), median_abs_r_signed = median(abs(r_signed)), sum_coef = sum_coef[1]), by = .(signature_id, component, set)]
VS[, majority_sign := sign(sum_coef)]; VS[, sign_ok := majority_sign != 0 & sign(median_r_signed) == majority_sign]; VS[, valid_v3 := median_abs_r_signed >= 0.3 & sign_ok]
fwrite(VS, out("step3_n4_validity_sets"))
REAL <- fread(val_file); REAL <- REAL[signature_id %in% E$signature_id & component %in% ref_cls]
CMP <- merge(REAL[, .(n_real = .N, prop_valid_real = mean(valid_v3), median_abs_r_real = median(median_abs_r_signed)), by = component],
             VS[, .(n_N4 = .N, prop_valid_N4 = mean(valid_v3), median_abs_r_N4 = median(median_abs_r_signed)), by = component], by = "component", all = TRUE)
CMP[, diff_pp := 100 * (prop_valid_real - prop_valid_N4)]; CMP[, diff_abs_r := median_abs_r_real - median_abs_r_N4]
CMP[, flag_pp := diff_pp >= 15]; CMP[, flag_r := diff_abs_r >= 0.10]; CMP[, tracks_tighter := (flag_pp | flag_r) & n_real >= 2]
ALL <- data.table(component = "all_ref_classes", n_real = nrow(REAL), prop_valid_real = mean(REAL$valid_v3), median_abs_r_real = median(REAL$median_abs_r_signed), n_N4 = nrow(VS), prop_valid_N4 = mean(VS$valid_v3), median_abs_r_N4 = median(VS$median_abs_r_signed))
ALL[, diff_pp := 100 * (prop_valid_real - prop_valid_N4)]; ALL[, diff_abs_r := median_abs_r_real - median_abs_r_N4]; ALL[, flag_pp := diff_pp >= 15]; ALL[, flag_r := diff_abs_r >= 0.10]; ALL[, tracks_tighter := flag_pp | flag_r]
CMP <- rbind(CMP, ALL, fill = TRUE); CMP[, cancer := cancer]; CMP[, overall_tracks_tighter := any(CMP[component != "all_ref_classes", tracks_tighter], na.rm = TRUE)]
fwrite(CMP, out("step3_n4_validity"))
cat("\n=== N4 成分效度描述（3.2 規則；真實具名成分 vs N4 隨機成分；門檻 15 個百分點或 |r| 中位數差 0.10）===\n")
print(CMP[, .(component, n_real, prop_valid_real = round(prop_valid_real, 3), prop_valid_N4 = round(prop_valid_N4, 3), diff_pp = round(diff_pp, 1), median_abs_r_real = round(median_abs_r_real, 3), median_abs_r_N4 = round(median_abs_r_N4, 3), diff_abs_r = round(diff_abs_r, 3), tracks_tighter)])
cat("「真實成分追蹤較緊」（任一類別、n_real ≥ 2）：", CMP$overall_tracks_tighter[1], "\n")
rf_lg("done:", cancer, "| 耗時", round(as.numeric(difftime(Sys.time(), t_start, units = "mins")), 1), "分")
