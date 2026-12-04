# 26_source_data.R — Nature Communications Source Data：重現 12b_figures.R 與 12c_supplement.R 每個面板實際畫出的資料框，
#   每個面板輸出一個長表 CSV 到 results/tables/source_data/，再由 scripts/26b_source_data_xlsx.py 合成 Excel。
#   資料整理段逐字抽自 12b / 12c（同樣的讀檔、過濾、排序），不重算任何統計量；不改 12b / 12c。
#   NC 編號：主圖 Fig. 1–8 = 原 Figure1–8；補充圖依 NatCommun投稿/supplementary/supp_numbering_NC_20261004.json 的 SF 鍵：
#     SuppFig1 = pctrank（原 FigureS4）、SuppFig2 = incnull（原 FigureS5）、SuppFig3 = coregenes（原 Figure9）、
#     SuppFig4 = gse87304（原 FigureS3）、SuppFig5 = robust（原 FigureS2）、SuppFig6 = std（原 FigureS1）。
# 用法：Rscript --encoding=UTF-8 26_source_data.R <date>
set.seed(2026)
suppressPackageStartupMessages({ library(data.table) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261013"
D <- "20260929"; D2 <- "20261003"; DUP <- "Jiang_2020_32884943"; VR <- "zscore"
OUT <- "results/tables/source_data"; dir.create(OUT, FALSE, TRUE)
lab <- function(sid) sub("^(.+)_([0-9]{4})_([0-9]+)$", "\\1 \\2 (\\3)", sid)
coh_lab <- c(GSE31684 = "GSE31684\nMIBC, OS", GSE48075 = "GSE48075\nMIBC, OS", GSE32894 = "GSE32894\nmixed, DSS", GSE13507_all = "GSE13507\nmixed, CSS", UROMOL = "UROMOL\nNMIBC, PFS")
coh <- c(GSE31684 = "GSE31684", GSE48075 = "GSE48075", GSE32894 = "GSE32894", GSE13507_all = "GSE13507", UROMOL = "UROMOL")
MAN <- list(); COLS <- list()
put <- function(sheet, d, figure, panel, description, sources, notes = "") {
  d <- as.data.table(d)
  for (j in names(d)) if (is.factor(d[[j]])) d[[j]] <- as.character(d[[j]])
  fwrite(d, sprintf("%s/%s.csv", OUT, sheet), bom = FALSE)
  MAN[[sheet]] <<- data.table(sheet = sheet, figure = figure, panel = panel, description = description, n_rows = nrow(d), n_cols = ncol(d), source_files = sources, notes = notes)
  cat(sprintf("%-16s %5d rows  %s / %s\n", sheet, nrow(d), figure, panel))
}
cols <- function(sheet, ...) { x <- c(...); COLS[[sheet]] <<- data.table(sheet = sheet, column = names(x), description = unname(x)) }

perf <- fread(sprintf("results/step2_performance_%s.csv", D))[variant == VR]
scope <- fread(sprintf("results/signature_scope_%s.csv", D))
idx <- fread("signatures/signature_index.csv", colClasses = list(character = "pmid"))
pr <- fread("literature/prisma_counts_20260920.csv"); P <- setNames(pr$n, pr$item)
sc <- fread(sprintf("results/step4_signature_calls_%s.csv", D))[variant == VR & signature_id != DUP]

## Fig 1 研究設計示意圖 -----------------------------------------------------------
put("Fig1", data.table(note = "Schematic; no underlying data"), "Fig. 1", "", "Study design schematic", "scripts/12b_figures.R (box text only)")
cols("Fig1", note = "No numerical data are plotted in this schematic")

## Fig 2 PRISMA -----------------------------------------------------------------
n_tier <- scope[, .N, by = tier]; nt <- setNames(n_tier$N, n_tier$tier)
n_main_any <- uniqueN(perf[tier == "complete" & signature_id != DUP, signature_id])
n_judged <- nrow(sc)
stopifnot(P[["final_include_total"]] == nrow(idx))
pz <- function(box, box_text, item, value, source) data.table(box = box, box_text = box_text, item = item, value = as.integer(value), source = source)
PF <- "literature/prisma_counts_20260920.csv"; SF <- sprintf("results/signature_scope_%s.csv", D)
F2 <- rbindlist(list(
  pz("main_1", "Records identified in PubMed (from 1 Jan 2018; searched 19 Sep 2026)", "records_identified_pubmed", P[["records_identified_pubmed"]], PF),
  pz("side_1", "Excluded by rule-based filter", "round1_excluded_total", P[["round1_excluded_total"]], PF),
  pz("side_1", "Excluded by rule-based filter: not bladder", "round1_excluded_title_not_bladder", P[["round1_excluded_title_not_bladder"]], PF),
  pz("side_1", "Excluded by rule-based filter: pan-cancer", "round1_excluded_pan-cancer_title", P[["round1_excluded_pan-cancer_title"]], PF),
  pz("side_1", "Excluded by rule-based filter: publication type", "round1_excluded_pubtype", P[["round1_excluded_pubtype"]], PF),
  pz("side_1", "Excluded by rule-based filter: no signature term", "round1_excluded_no_signature_term", P[["round1_excluded_no_signature_term"]], PF),
  pz("side_1", "Excluded by rule-based filter: single-cell focus", "round1_excluded_scRNA_focus", P[["round1_excluded_scRNA_focus"]], PF),
  pz("side_1", "Excluded by rule-based filter: no immune term", "round1_excluded_no_immune_term", P[["round1_excluded_no_immune_term"]], PF),
  pz("main_2", "Records after rule-based screening", "round1_remaining", P[["round1_remaining"]], PF),
  pz("side_2", "Set aside (non-mRNA): lncRNA", "round1_remaining_lncRNA", P[["round1_remaining_lncRNA"]], PF),
  pz("side_2", "Set aside (non-mRNA): methylation", "round1_remaining_methylation", P[["round1_remaining_methylation"]], PF),
  pz("side_2", "Set aside (non-mRNA): miRNA", "round1_remaining_miRNA", P[["round1_remaining_miRNA"]], PF),
  pz("main_3", "mRNA signature records", "round1_remaining_mRNA", P[["round1_remaining_mRNA"]], PF),
  pz("side_3", "Excluded: title without immune and model terms", "round1_remaining_mRNA - strictA_mRNA_immune_title_model_title", P[["round1_remaining_mRNA"]] - P[["strictA_mRNA_immune_title_model_title"]], PF),
  pz("main_4", "Immune and model terms in title (strict set)", "strictA_mRNA_immune_title_model_title", P[["strictA_mRNA_immune_title_model_title"]], PF),
  pz("main_5a", "Core set", "coreB_explicit_immune_signature_title", P[["coreB_explicit_immune_signature_title"]], PF),
  pz("main_5b", "Recovery set", "round2_pool_screened", P[["round2_pool_screened"]], PF),
  pz("side_4", "Excluded on title/abstract: core", "round2_coreB_exclude", P[["round2_coreB_exclude"]], PF),
  pz("side_4", "Excluded on title/abstract: recovery", "round2_pool_exclude", P[["round2_pool_exclude"]], PF),
  pz("side_4", "Conditional records adjudicated (all retained)", "round3_user_decisions_applied", P[["round3_user_decisions_applied"]], PF),
  pz("main_6", "Signatures included for extraction", "final_include_total", P[["final_include_total"]], PF),
  pz("main_6", "Signatures included for extraction: core", "final_include_from_coreB", P[["final_include_from_coreB"]], PF),
  pz("main_6", "Signatures included for extraction: recovery", "final_include_from_pool", P[["final_include_from_pool"]], PF),
  pz("side_5", "Full text unavailable", "tier == not_evaluable", nt[["not_evaluable"]], SF),
  pz("main_7", "Gene list available (scorable)", "final_include_total - not_evaluable", nrow(idx) - nt[["not_evaluable"]], paste(PF, SF, sep = "; ")),
  pz("side_6", "Not reproducible", "tier == not_reproducible", nt[["not_reproducible"]], SF),
  pz("main_8", "Evaluable signatures", "complete + approx", nt[["complete"]] + nt[["approx"]], SF),
  pz("side_7", "Approximate tier (no coefficients, equal-weight scoring); sensitivity only", "tier == approx", nt[["approx"]], SF),
  pz("main_9", "Complete-coefficient tier", "tier == complete", nt[["complete"]], SF),
  pz("main_9", "Complete-coefficient tier after removing 1 duplicate", "complete - 1", nt[["complete"]] - 1, SF),
  pz("side_8", "No scope-consistent independent cohort", "complete - 1 - n_judged", nt[["complete"]] - 1 - n_judged, paste(SF, sprintf("results/step4_signature_calls_%s.csv", D), sep = "; ")),
  pz("main_10", "Main analysis (H1, H2 denominator): >= 1 scope-consistent independent cohort", "n_judged (rows of step4_signature_calls, zscore, duplicate removed)", n_judged, sprintf("results/step4_signature_calls_%s.csv", D))))
put("Fig2", F2, "Fig. 2", "", "PRISMA-style study flow: every number printed in a box", "literature/prisma_counts_20260920.csv; results/signature_scope_20260929.csv; results/step4_signature_calls_20260929.csv; signatures/signature_index.csv")
cols("Fig2", box = "Box identifier (main_k = central flow box k from top; side_k = side box k from top)", box_text = "Text printed in the box", item = "Item name in the source file or the arithmetic used", value = "Number printed", source = "Source file")

## Fig 3 Uno C 熱圖 --------------------------------------------------------------
fid <- fread(sprintf("results/fidelity_check_%s.csv", D))[variant == VR]
s3 <- fread(sprintf("results/step3_null_summary_%s.csv", D))[variant == VR & primary_null == TRUE]
cc <- fread(sprintf("results/step4_combo_calls_%s.csv", D))[variant == VR]
bm <- fread(sprintf("results/step2_cohort_benchmarks_%s.csv", D))
sig_ev <- scope[tier %in% c("complete", "approx") & signature_id != DUP, signature_id]
cohs <- names(coh_lab)
M <- matrix(NA_real_, length(sig_ev), length(cohs), dimnames = list(sig_ev, cohs)); IND <- matrix(FALSE, length(sig_ev), length(cohs), dimnames = dimnames(M)); MK <- matrix("", length(sig_ev), length(cohs), dimnames = dimnames(M))
INL <- matrix(FALSE, length(sig_ev), length(cohs), dimnames = dimnames(M))
for (i in seq_len(nrow(perf))) { r <- perf[i]; if (!r$signature_id %in% sig_ev) next
  M[r$signature_id, r$cohort] <- r$uno_c; IND[r$signature_id, r$cohort] <- r$independence == "independent"; INL[r$signature_id, r$cohort] <- isTRUE(r$in_primary_layer) }
for (i in seq_len(nrow(s3))) { r <- s3[i]; if (r$signature_id %in% sig_ev && r$cohort %in% cohs && isTRUE(r$obs_gt_p95)) MK[r$signature_id, r$cohort] <- "•" }
for (i in seq_len(nrow(cc))) { r <- cc[i]; if (r$signature_id %in% sig_ev && r$status == "reproduced") MK[r$signature_id, r$cohort] <- "★" }
tcga <- matrix(fid$uno_c[match(sig_ev, fid$signature_id)], ncol = 1, dimnames = list(sig_ev, "TCGA"))
tier <- scope$tier[match(sig_ev, scope$signature_id)]
Mmask <- M; Mmask[!IND] <- NA
ordv <- apply(Mmask, 1, median, na.rm = TRUE); ordv[is.na(ordv)] <- -1
ro <- order(factor(tier, c("complete", "approx")), -ordv)
M <- M[ro, ]; IND <- IND[ro, ]; MK <- MK[ro, ]; INL <- INL[ro, ]; tcga <- tcga[ro, , drop = FALSE]; tier <- tier[ro]; sig_o <- sig_ev[ro]; Mmask <- Mmask[ro, ]
rep_sig <- sc[status == "reproduced", signature_id]
F3 <- rbindlist(lapply(seq_along(sig_o), function(i) {
  s <- sig_o[i]; ti <- tier[i]
  ind_med <- median(Mmask[i, ], na.rm = TRUE); nsc <- ti == "complete" & !s %in% sc$signature_id   # 在 data.table 外算，避免 tier 被當成欄位
  rbind(data.table(row_order = i, signature_id = s, row_label = lab(s), tier = tier[i], cohort = "TCGA", cohort_label = "TCGA training, OS", heatmap_block = "training",
                   uno_c = tcga[i, 1], independent = NA, primary_layer_cell = NA, cell_display = if (is.na(tcga[i, 1])) "NE" else "value", cell_mark = ""),
        data.table(row_order = i, signature_id = s, row_label = lab(s), tier = tier[i], cohort = cohs, cohort_label = gsub("\n", " ", coh_lab[cohs]), heatmap_block = "evaluation",
                   uno_c = M[i, ], independent = IND[i, ], primary_layer_cell = INL[i, ],
                   cell_display = ifelse(is.na(M[i, ]), "NE (> 20% genes missing)", ifelse(!IND[i, ], "not independent (hatched)", "value")),
                   cell_mark = ifelse(MK[i, ] == "★", "star: combination reproduced", ifelse(MK[i, ] == "•", "dot: above null 95th percentile", ""))))[,
    `:=`(row_median_independent_C = ind_med, signature_reproduced_all_eligible = s %in% rep_sig, no_scope_consistent_cohort = nsc)]
}))
F3[cell_display != "value", uno_c := NA]
put("Fig3", F3, "Fig. 3", "heatmap cells", "Uno C of each signature (rows) in TCGA (training) and five evaluation cohorts, with cell marks and row annotations exactly as drawn",
    "results/step2_performance_20260929.csv; results/fidelity_check_20260929.csv; results/step3_null_summary_20260929.csv; results/step4_combo_calls_20260929.csv; results/step4_signature_calls_20260929.csv; results/signature_scope_20260929.csv",
    "Rows ordered as in the figure (complete tier first, then approximate; within tier by median Uno C over independent cells). uno_c is blank where the cell is drawn as NE or hatched (value not shown).")
cols("Fig3", row_order = "Row position from top of the heatmap", signature_id = "Signature identifier (FirstAuthor_Year_PMID)", row_label = "Row label as printed", tier = "complete or approx",
     cohort = "Cohort identifier", cohort_label = "Column label as printed", heatmap_block = "training (purple scale) or evaluation (red-blue scale)", uno_c = "Uno C plotted (colour of the cell)",
     independent = "TRUE if the cohort was not used in the original paper (evaluation cells only)", primary_layer_cell = "TRUE if scope-consistent primary-layer cell (dark outline)",
     cell_display = "How the cell is drawn: value, NE, or hatched", cell_mark = "Symbol printed in the cell", row_median_independent_C = "Median Uno C over independent evaluation cells (row ordering key)",
     signature_reproduced_all_eligible = "TRUE = dagger in row label (reproduced in all eligible cohorts)", no_scope_consistent_cohort = "TRUE = degree sign in row label (not in H1/H2 denominator)")
base_c <- bm$clinical_baseline_uno_c[match(cohs, bm$cohort)]; teff_c <- bm$teff_uno_c[match(cohs, bm$cohort)]
med_c <- apply(Mmask[tier == "complete", , drop = FALSE], 2, median, na.rm = TRUE)
# 2026-10-13：12b_figures.R 底列原有 Mmask 未隨列序重排的錯誤（Source Data 製作時發現），已修正並重跑圖；此處直接給正確值。
F3b <- data.table(cohort = cohs, cohort_label = gsub("\n", " ", coh_lab[cohs]), clinical_baseline_uno_c = base_c, t_effector_uno_c = teff_c, median_signature_uno_c_complete_tier = med_c,
                  n_cells_in_median = colSums(!is.na(Mmask[tier == "complete", , drop = FALSE])), printed_clinical = sprintf("%.2f", base_c), printed_teff = sprintf("%.2f", teff_c), printed_median = sprintf("%.2f", med_c))
put("Fig3_bottom", F3b, "Fig. 3", "bottom annotation rows", "Three numeric rows printed under the evaluation heatmap: clinical baseline C, T-effector C, median signature C (complete tier, independent cells)",
    "results/step2_cohort_benchmarks_20260929.csv; results/step2_performance_20260929.csv",
    "The median row is taken over all independent cells of complete-tier signatures in each column, including cells outside a signature's claimed scope; the medians quoted in Results for the main-analysis combinations use the scope-consistent subset and agree after rounding.")
cols("Fig3_bottom", cohort = "Cohort identifier", cohort_label = "Column label", clinical_baseline_uno_c = "Uno C of the prespecified clinical baseline model", t_effector_uno_c = "Uno C of the 8-gene T-effector score",
     median_signature_uno_c_complete_tier = "Median Uno C over independent complete-tier cells in that column", n_cells_in_median = "Number of cells in that median", printed_clinical = "Value as printed (2 decimals)", printed_teff = "Value as printed",
     printed_median = "Median as printed (2 decimals)")

## Fig 4 觀察 vs 偶然 --------------------------------------------------------------
gr <- fread(sprintf("results/step4_summary_grid_%s.csv", D)); gr[, row := .I]
ch <- fread(sprintf("results/step4_chance_count_%s.csv", D))
mrow <- gr[main == TRUE]
chm <- ch[grid_row == mrow$row]
d4 <- chm[, .N, by = chance_count][, prop := N / sum(N)][order(chance_count)]
xl <- 0:max(3, mrow$n_reproduced)
F4a <- merge(data.table(chance_count = xl), d4, by = "chance_count", all.x = TRUE)[is.na(N), `:=`(N = 0L, prop = 0)]
F4a[, `:=`(observed_n_reproduced = mrow$n_reproduced, p_chance_ge_observed = mrow$p_chance_ge_obs, chance_expected = mrow$chance_expected, n_null_sets = nrow(chm), n_signatures_judged = mrow$n_sig_judged)]
put("Fig4A", F4a, "Fig. 4", "A", "Distribution of the number of signatures reproduced when the identical rule is applied to 1,000 N2 random gene-set draws (bars), with the observed count (arrow) and P(>= observed)",
    "results/step4_chance_count_20260929.csv; results/step4_summary_grid_20260929.csv")
cols("Fig4A", chance_count = "Number reproduced in a null draw (x axis)", N = "Number of null draws with that count", prop = "Proportion of draws (bar height)", observed_n_reproduced = "Observed number reproduced (arrow position)",
     p_chance_ge_observed = "P(chance count >= observed), printed", chance_expected = "Mean of the null distribution", n_null_sets = "Number of null draws", n_signatures_judged = "Signatures judged in the main analysis")
gr[, setting := sprintf("%s, C>=%.2f, p%.1f, %s, %s", variant, threshold, 100 * percentile, dup, tiers)]
F4b <- gr[, .(grid_row = row, setting, scoring_variant = variant, uno_c_threshold = threshold, null_percentile = percentile, duplicate_handling = dup, tiers, main_analysis = main,
              prespecified = dup == "merge", n_signatures_judged = n_sig_judged, chance_expected, n_reproduced, n_partial, p_chance_ge_obs, n_combo, n_combo_reproduced, combo_chance_expected)]
put("Fig4B", F4b, "Fig. 4", "B", "Observed number reproduced (y) against the N2 chance expectation (x) for the 48 built-in settings; the circled point is the main analysis",
    "results/step4_summary_grid_20260929.csv", "Points were drawn with horizontal jitter (width 0.004, seed 2026) for visibility; x values here are unjittered.")
cols("Fig4B", grid_row = "Row in step4_summary_grid", setting = "Setting label", scoring_variant = "zscore or center (point shape)", uno_c_threshold = "Uno C threshold (point colour)", null_percentile = "Null percentile used",
     duplicate_handling = "merge = duplicate counted once (prespecified); keep = counted twice", tiers = "Tiers included", main_analysis = "TRUE for the circled main-analysis point", prespecified = "TRUE if the setting was prespecified",
     n_signatures_judged = "Signatures judged", chance_expected = "x: expected number reproduced by chance", n_reproduced = "y: observed number reproduced", n_partial = "Partially reproduced", p_chance_ge_obs = "P(chance >= observed)",
     n_combo = "Signature-cohort combinations judged", n_combo_reproduced = "Combinations reproduced", combo_chance_expected = "Combinations expected by chance")

## Fig 5 pooled HR forest --------------------------------------------------------------
pc <- fread(sprintf("results/step4b_pooled_cox_bh_%s.csv", D))[variant == VR & signature_id != DUP]
lv3 <- c(primary = "Primary layer (scope-consistent, main)", MIBC = "MIBC layer (GSE31684, GSE48075)", NMIBC_UROMOL = "NMIBC (UROMOL, single cohort, transportability)")
o3 <- pc[layer == "primary"][order(hr)]$signature_id; o3 <- c(setdiff(unique(pc$signature_id), o3), o3)
pc[, cat := fcase(sig_pos & beats_null95, "HR significant and > null 95th (uncorrected)", sig_pos, "HR significant only", default = "Other")]
pc[, y_order := match(signature_id, o3)]
F5 <- pc[order(factor(layer, names(lv3)), -y_order), .(layer, panel_label = lv3[layer], y_position_from_bottom = y_order, signature_id, signature_label = lab(signature_id), cohorts, k, n, events,
          hr, hr_lo, hr_hi, p, null_hr_p95, null_hr_p50, null_emp_p, sig_pos, beats_null95, colour_category = cat, bh_emp, bh_wald, scope_claim)]
put("Fig5", F5, "Fig. 5", "three facets", "Adjusted pooled HR per SD with 95% CI (points and bars), the 95th percentile of the same model in random gene sets (black tick), and the colour category, per signature and layer",
    "results/step4b_pooled_cox_bh_20260929.csv")
cols("Fig5", layer = "primary, MIBC or NMIBC_UROMOL (facet)", panel_label = "Facet title", y_position_from_bottom = "Row position shared across facets (1 = bottom)", signature_id = "Signature identifier", signature_label = "Y-axis label",
     cohorts = "Cohorts pooled", k = "Number of cohorts", n = "Patients", events = "Events", hr = "Pooled adjusted HR per SD (point; log x axis)", hr_lo = "Lower 95% CI", hr_hi = "Upper 95% CI", p = "Wald p",
     null_hr_p95 = "95th percentile of HR in random gene sets (black tick)", null_hr_p50 = "Median of the null HR", null_emp_p = "Empirical p against the null", sig_pos = "TRUE if HR lower bound > 1",
     beats_null95 = "TRUE if HR > null 95th percentile", colour_category = "Colour legend category", bh_emp = "BH-adjusted empirical p (Table 2)", bh_wald = "BH-adjusted Wald p (Table 2)", scope_claim = "Claimed scope")

## Fig 6 ICI -------------------------------------------------------------------------
ici <- fread(sprintf("results/step5_ici_%s.csv", D))[variant == VR & main == TRUE & signature_id != DUP]
tb <- fread(sprintf("results/step5_teff_benchmark_%s.csv", D))
o5 <- ici[, .(m = max(auc)), by = signature_id][order(m)]$signature_id
border5 <- ici[resp_assoc == TRUE & auc_lo < 0.501, unique(signature_id)]
ici[, cat := fcase(resp_assoc, "AUC lower bound > 0.5", reverse, "AUC upper bound < 0.5 (reverse)", default = "Not associated")]
ici[, y_order := match(signature_id, o5)]
ici <- merge(ici, tb[, .(cohort, teff_auc, teff_lo, teff_hi, teff_n_resp = n_resp, teff_n_responders = n_responders)], by = "cohort", all.x = TRUE)
ici[, cohort := factor(cohort, c("IMvigor210", "GSE176307"))]
F6a <- ici[order(cohort, -y_order), .(cohort = as.character(cohort), y_position_from_bottom = y_order, signature_id, signature_label = paste0(lab(signature_id), ifelse(signature_id %in% border5, " (dagger)", "")),
          boundary_case = signature_id %in% border5, n_resp, n_responders, auc, auc_lo, auc_hi, auc_p, auc_p_bh, resp_assoc, reverse, colour_category = cat, better_teff,
          teff_auc, teff_lo, teff_hi, teff_n_resp, teff_n_responders)]
put("Fig6A", F6a, "Fig. 6", "A", "Response AUC with DeLong 95% CI per signature and ICI cohort (points and bars), colour category, and the T-effector AUC with its 95% CI (red line and band)",
    "results/step5_ici_20260929.csv; results/step5_teff_benchmark_20260929.csv")
cols("Fig6A", cohort = "IMvigor210 or GSE176307 (facet)", y_position_from_bottom = "Row position shared across facets and panels (1 = bottom; ordered by the signature's maximum AUC)", signature_id = "Signature identifier",
     signature_label = "Y-axis label; (dagger) marks the boundary case", boundary_case = "TRUE for the dagger signature", n_resp = "Patients with response data", n_responders = "CR/PR", auc = "Response AUC (point)",
     auc_lo = "Lower DeLong 95% CI", auc_hi = "Upper DeLong 95% CI", auc_p = "AUC p value", auc_p_bh = "BH-adjusted p", resp_assoc = "TRUE if lower bound > 0.5", reverse = "TRUE if upper bound < 0.5",
     colour_category = "Colour legend category", better_teff = "TRUE if better than T-effector", teff_auc = "T-effector AUC in that cohort (red line)", teff_lo = "T-effector lower 95% CI (band)", teff_hi = "T-effector upper 95% CI (band)",
     teff_n_resp = "T-effector: patients with response data", teff_n_responders = "T-effector: responders")
F6b <- ici[order(cohort, -y_order), .(cohort = as.character(cohort), y_position_from_bottom = y_order, signature_id, signature_label = paste0(lab(signature_id), ifelse(signature_id %in% border5, " (dagger)", "")),
          dauc_vs_teff, dauc_lo, dauc_hi, dauc_p, cor_teff, n_teff_genes, teff_genes_in_sig)]
put("Fig6B", F6b, "Fig. 6", "B", "Paired DeLong difference in AUC versus T-effector with 95% CI per signature and ICI cohort", "results/step5_ici_20260929.csv")
cols("Fig6B", cohort = "Facet", y_position_from_bottom = "Row position (same as Fig6A)", signature_id = "Signature identifier", signature_label = "Row label (axis text hidden in panel B)", dauc_vs_teff = "AUC difference, signature minus T-effector (point)",
     dauc_lo = "Lower 95% CI", dauc_hi = "Upper 95% CI", dauc_p = "Paired DeLong p", cor_teff = "Spearman correlation of the score with T-effector", n_teff_genes = "Number of T-effector genes contained in the signature", teff_genes_in_sig = "Those genes")

## Fig 7 原文報告值 vs 重評 ---------------------------------------------------------
s7 <- fread(sprintf("results/step7_pairs_%s.csv", D))[variant == VR & main == TRUE & signature_id != DUP]
fl <- c(A_same_cohort.train = "A. Same cohort: TCGA training", A_same_cohort.validation = "A. Same cohort: original validation cohort",
        B_new_cohort.train = "B. New cohort vs reported training value", B_new_cohort.external_median = "B. New cohort vs reported external median")
s7[, facet := fl[paste(group, source, sep = ".")]]
s7[, metric_l := fcase(metric == "c_index", "C-index", metric == "auc_1y", "1-year AUC", metric == "auc_2y", "2-year AUC", metric == "auc_3y", "3-year AUC", metric == "auc_5y", "5-year AUC")]
F7 <- s7[order(factor(facet, fl), signature_id, cohort, metric), .(facet_label = facet, group, source, signature_id, signature_label = lab(signature_id), cohort, endpoint, metric, metric_label = metric_l,
          reported, reeval, diff, nomogram, fidelity_flagged)]
put("Fig7", F7, "Fig. 7", "A (two facets) and B (two facets)", "Each point: value reported in the original paper (x) versus value re-evaluated here (y), per signature x cohort x metric",
    "results/step7_pairs_20260929.csv", "diff = reported - reeval. Facet annotations are in Fig7_annot.")
cols("Fig7", facet_label = "Facet title (A: same cohort; B: new cohort)", group = "A_same_cohort or B_new_cohort", source = "Which reported value is compared", signature_id = "Signature identifier", signature_label = "Signature label",
     cohort = "Cohort in which the value was re-evaluated", endpoint = "Survival endpoint", metric = "Metric code", metric_label = "Metric (point colour)", reported = "x: value reported in the original paper", reeval = "y: value re-evaluated in this study",
     diff = "reported minus re-evaluated", nomogram = "TRUE if the reported value was for a nomogram", fidelity_flagged = "TRUE if the signature carries a fidelity flag")
ann <- s7[, .(n_pairs = .N, n_signatures = uniqueN(signature_id), median_diff = median(diff), prop_reeval_lower = mean(diff > 0)), by = .(facet_label = facet)][order(factor(facet_label, fl))]
ann[, printed := sprintf("pairs %d, signatures %d; median (reported - re-evaluated) %.3f; re-evaluated lower %.0f%%", n_pairs, n_signatures, median_diff, 100 * prop_reeval_lower)]
put("Fig7_annot", ann, "Fig. 7", "facet annotations", "Text printed in each facet: number of pairs, number of signatures, median difference, proportion with re-evaluated value lower", "results/step7_pairs_20260929.csv")
cols("Fig7_annot", facet_label = "Facet title", n_pairs = "Points in the facet", n_signatures = "Distinct signatures", median_diff = "Median of (reported - re-evaluated)", prop_reeval_lower = "Proportion of points with reported > re-evaluated", printed = "Annotation as printed")

## Fig 8 品質 vs 重現 ---------------------------------------------------------------
fin <- fread("signatures/quality_scores_final_20261008.csv")
d7 <- merge(sc[, .(signature_id, n_cohorts, n_reproduced)], fin[, .(signature_id, q2, q3, q4, q5, q6, q7)], by = "signature_id")
d7[, total := q2 + q3 + q4 + q5 + q6 + q7]
qm <- fread("results/step8_quality_vs_reproduction_20261008.csv")[scores == "final" & variant == VR & outcome == "n_reproduced" & subset == "all"]
stopifnot(nrow(d7) == qm$n)
d7[, n_at_same_xy := .N, by = .(total, n_reproduced)]
F8a <- d7[order(signature_id), .(signature_id, signature_label = lab(signature_id), n_cohorts, n_reproduced, q2, q3, q4, q5, q6, q7, total, n_at_same_xy, spearman_rho = qm$rho, spearman_p = qm$p, n = qm$n)]
put("Fig8A", F8a, "Fig. 8", "A", "Reporting-quality total score (x) against number of reproduced cohorts (y) per signature; point size = number of signatures at the same position; annotation Spearman rho, p, n",
    "signatures/quality_scores_final_20261008.csv; results/step4_signature_calls_20260929.csv; results/step8_quality_vs_reproduction_20261008.csv")
cols("Fig8A", signature_id = "Signature identifier", signature_label = "Signature label", n_cohorts = "Eligible cohorts", n_reproduced = "y: reproduced cohorts", q2 = "Expression unit reported (1 = yes)", q3 = "Cut-off prespecified", q4 = "External validation",
     q5 = "Multivariable analysis", q6 = "Code public", q7 = "ICI cohort tested", total = "x: q2 + ... + q7", n_at_same_xy = "Point size: signatures sharing the same (x, y)", spearman_rho = "Printed Spearman rho (all rows identical)", spearman_p = "Printed p", n = "Printed n")
qi <- fread("results/step8_quality_items_20261008.csv")[scores == "final" & variant == VR]
il <- c(q2 = "q2 Expression unit", q3 = "q3 Cut-off prespecified", q4 = "q4 External validation", q5 = "q5 Multivariable", q6 = "q6 Code public", q7 = "q7 ICI cohort tested")
F8b <- qi[order(item), .(item, item_label = il[item], n_yes, rho, p, p_bh, mean_rep_yes, mean_rep_no, printed = sprintf("%d yes; BH p %.2f", n_yes, p_bh))]
put("Fig8B", F8b, "Fig. 8", "B", "Spearman correlation of each reporting-quality item with the number of reproduced cohorts (bar), with n meeting the item and BH-adjusted p (text)",
    "results/step8_quality_items_20261008.csv")
cols("Fig8B", item = "Item code", item_label = "Y-axis label", n_yes = "Signatures meeting the item", rho = "Bar length: Spearman rho", p = "Unadjusted p", p_bh = "BH-adjusted p", mean_rep_yes = "Mean reproduced cohorts among yes", mean_rep_no = "Mean among no", printed = "Text printed")

## SuppFig 1 百分位排名（原 Figure S4）--------------------------------------------------
s3all <- fread(sprintf("results/step3_null_summary_%s.csv", D))
pk <- s3all[variant == VR & primary_null == TRUE & independence == "independent" & tier == "complete" & signature_id != DUP & cohort %in% names(coh)]
pk[, cell := fifelse(eligible_main, "Scope-consistent (main analysis)", "Other independent (incl. UROMOL)")]
pk[, n_cells_in_cohort := .N, by = cohort][, expected_per_bin_if_no_signal := n_cells_in_cohort / 10]
pk[, bin := cut(pct_rank, breaks = seq(0, 1, 0.1), include.lowest = TRUE, right = TRUE)]
S1 <- pk[order(factor(cohort, names(coh)), signature_id), .(cohort = coh[cohort], signature_id, signature_label = lab(signature_id), null, pct_rank, histogram_bin = as.character(bin), fill_category = cell, eligible_main, layer,
            obs_uno_c, null_p05 = p05, null_p50 = p50, null_p95 = p95, obs_gt_p95, emp_p, n_cells_in_cohort, expected_per_bin_if_no_signal)]
put("SuppFig1", S1, "Supplementary Fig. 1", "five facets", "Percentile rank of each observed Uno C within its primary random-gene-set null (histogram, 10 bins), fill category, and the dashed expected count per bin",
    "results/step3_null_summary_20260929.csv", "Original file name FigureS4_null_percentile_20261003 (CSBJ numbering S4; NC numbering 1).")
cols("SuppFig1", cohort = "Facet", signature_id = "Signature identifier", signature_label = "Label", null = "Primary null used (N2, or N1 for the gene-set signature)", pct_rank = "Percentile rank of observed Uno C within the null (x; binned)",
     histogram_bin = "Bin of width 0.1 the cell falls in", fill_category = "Bar fill category", eligible_main = "TRUE if scope-consistent main-analysis cell", layer = "Cohort layer", obs_uno_c = "Observed Uno C", null_p05 = "Null 5th percentile",
     null_p50 = "Null median", null_p95 = "Null 95th percentile", obs_gt_p95 = "TRUE if observed > null 95th", emp_p = "Empirical p", n_cells_in_cohort = "Cells in the facet", expected_per_bin_if_no_signal = "Dashed line: cells / 10")

## SuppFig 2 增量 vs 隨機組（原 Figure S5）----------------------------------------------
n6 <- fread(sprintf("results/step6b_increment_null_combo_%s.csv", D))[signature_id != DUP]
S2 <- n6[order(factor(cohort, names(coh)), signature_id), .(cohort = coh[cohort], signature_id, signature_label = lab(signature_id), layer_role, obs_dC, obs_p, increment, null_n, null_dC_p50, null_dC_p95, pct_rank, emp_p_dC, null_rate_dC002_raw05)]
put("SuppFig2", S2, "Supplementary Fig. 2", "five facets", "Observed delta Uno C over the clinical baseline (y) against the 95th percentile of delta C for random gene sets added to the same baseline (x); colour = prespecified increment rule met",
    "results/step6b_increment_null_combo_20260929.csv", "Original file name FigureS5_increment_null_20261003.")
cols("SuppFig2", cohort = "Facet", signature_id = "Signature identifier", signature_label = "Label", layer_role = "primary or NMIBC_transportability", obs_dC = "y: observed delta Uno C over the clinical baseline", obs_p = "Likelihood-ratio p",
     increment = "TRUE if delta C >= 0.02 and BH p < 0.05 (red)", null_n = "Random gene sets", null_dC_p50 = "Null median delta C", null_dC_p95 = "x: null 95th percentile of delta C", pct_rank = "Percentile of observed delta C within the null",
     emp_p_dC = "Empirical p", null_rate_dC002_raw05 = "Proportion of random sets meeting delta C >= 0.02 and raw p < 0.05")

## SuppFig 3 核心基因、一致性、consensus（原 Figure 9）---------------------------------------
cg <- fread(sprintf("results/step9_core_genes_%s.csv", D2))[n_sig >= 3][order(-n_sig, gene)]
cg[, direction_plot := fifelse(direction %in% c("risk", "protective"), direction, "mixed")]
S3a <- cg[, .(y_position_from_top = .I, gene, n_sig, n_risk, n_prot, direction_original = direction, fill_direction = direction_plot, expected, ratio_obs_exp, p_chance, p_bh, in_universe, signatures)]
put("SuppFig3A", S3a, "Supplementary Fig. 3", "A", "Genes contained in at least three signatures: count (bar), direction (fill) and expected count from starting pools (tick)", "results/step9_core_genes_20261003.csv",
    "Original Figure 9 of the CSBJ version.")
cols("SuppFig3A", y_position_from_top = "Row from top", gene = "Gene symbol", n_sig = "Bar length: signatures containing the gene", n_risk = "Signatures assigning a risk direction", n_prot = "Protective direction", direction_original = "Direction in step9 file",
     fill_direction = "Bar fill: risk, protective or mixed", expected = "Tick: expected count from the starting gene pools", ratio_obs_exp = "Observed / expected", p_chance = "Chance p", p_bh = "BH-adjusted p", in_universe = "Gene in the common gene universe", signatures = "Signatures containing the gene")
pcn <- fread(sprintf("results/step9_pair_concordance_%s.csv", D2))[cohort == "GSE31684"]
pcn <- pcn[!sig_a %in% DUP & !sig_b %in% DUP]
ss <- sort(unique(c(pcn$sig_a, pcn$sig_b)))
R <- matrix(1, length(ss), length(ss), dimnames = list(ss, ss))
R[cbind(pcn$sig_a, pcn$sig_b)] <- pcn$rho; R[cbind(pcn$sig_b, pcn$sig_a)] <- pcn$rho
hc <- hclust(as.dist(1 - R), "average"); oo <- ss[hc$order]
dR <- data.table(a = rep(oo, each = length(oo)), b = rep(oo, times = length(oo)))
dR[, rho := R[cbind(a, b)]]
dR[, `:=`(x_position = match(a, oo), y_position = match(b, oo))]
S3b <- dR[, .(x_position, y_position, signature_a = a, signature_b = b, rho)]
put("SuppFig3B", S3b, "Supplementary Fig. 3", "B", "Pairwise Spearman correlation of signature scores in GSE31684 (full symmetric matrix as rasterised, ordered by average-linkage hierarchical clustering on 1 - rho)",
    "results/step9_pair_concordance_20261003.csv", sprintf("%d signatures; diagonal = 1. Pairs with the duplicate Jiang 2020 removed.", length(ss)))
cols("SuppFig3B", x_position = "Column position (clustering order)", y_position = "Row position", signature_a = "Signature on x", signature_b = "Signature on y", rho = "Spearman rho of patient-level scores in GSE31684 (fill)")
cons <- fread(sprintf("results/step9_consensus_%s.csv", D2))[cohort != "TCGA"]
ind <- perf[tier == "complete" & independence == "independent" & signature_id != DUP & cohort %in% cons$cohort]
cons[, st := c(reproduced = "Reproduced", partial = "Partial", not_reproduced = "Not reproduced")[status]][cohort == "UROMOL", st := "Not judged (transportability)"]
S3c <- rbind(ind[order(factor(cohort, names(coh)), signature_id), .(series = "individual signature (box plot and jittered points)", cohort = coh[cohort], signature_id, uno_c, uno_lo, uno_hi, hr_sd, hr_lo, hr_hi, k_genes = NA_integer_, consensus_status = NA_character_)],
             cons[order(factor(cohort, names(coh))), .(series = "consensus score (diamond)", cohort = coh[cohort], signature_id = "consensus_36_core_genes", uno_c, uno_lo, uno_hi, hr_sd, hr_lo, hr_hi, k_genes = k_used, consensus_status = st)])
put("SuppFig3C", S3c, "Supplementary Fig. 3", "C", "Uno C of individual complete-tier signatures in cohorts independent of each signature (box plots and points) and of the equal-weight consensus score (diamonds, coloured by status)",
    "results/step2_performance_20260929.csv; results/step9_consensus_20261003.csv", "Box-plot statistics are computed from the individual-signature rows (ggplot2 default quantiles, outliers hidden).")
cols("SuppFig3C", series = "individual signature or consensus score", cohort = "x axis", signature_id = "Signature identifier or consensus_36_core_genes", uno_c = "y: Uno C", uno_lo = "Lower bootstrap 95% CI", uno_hi = "Upper 95% CI",
     hr_sd = "Adjusted HR per SD", hr_lo = "HR lower 95%", hr_hi = "HR upper 95%", k_genes = "Consensus only: genes used", consensus_status = "Consensus only: diamond colour")

## SuppFig 4 GSE87304（原 Figure S3）-------------------------------------------------------
g10 <- fread(sprintf("results/step10_gse87304_%s.csv", D2)); gref <- fread(sprintf("results/step10_gse87304_reference_%s.csv", D2))
g10 <- g10[signature_id != DUP]
gm <- g10[variant == VR & main == TRUE][order(epsilon2)]
S4 <- rbind(gm[, .(series = "signature", y_position_from_bottom = .I, signature_id, signature_label = lab(signature_id), n, kw_H, kw_p, kw_p_bh, epsilon2, subtype_bh_significant = kw_p_bh < 0.05, highest_subtype, lowest_subtype,
                   n_cT, jt_stat, jt_p, jt_p_bh, cT_trend_bh_significant = jt_p_bh < 0.05, rho_cT, rho_cT_p, rho_teff)],
            gref[reference == "T_effector", .(series = "T-effector reference (dashed line in A)", y_position_from_bottom = NA_integer_, signature_id = "T_effector", signature_label = "T-effector", n, kw_H, kw_p, kw_p_bh = NA_real_, epsilon2,
                   subtype_bh_significant = NA, highest_subtype, lowest_subtype, n_cT, jt_stat, jt_p, jt_p_bh = NA_real_, cT_trend_bh_significant = NA, rho_cT, rho_cT_p, rho_teff)])
put("SuppFig4", S4, "Supplementary Fig. 4", "A and B", "A: epsilon-squared of molecular subtype per score (bar; fill = highest subtype; faded if BH p >= 0.05) with the T-effector reference (dashed). B: rho with clinical T stage (x) versus rho with T-effector (y)",
    "results/step10_gse87304_20261003.csv; results/step10_gse87304_reference_20261003.csv", "Original file name FigureS3_GSE87304_20261003.")
cols("SuppFig4", series = "signature or T-effector reference", y_position_from_bottom = "Panel A row (1 = bottom, ascending epsilon-squared)", signature_id = "Signature identifier", signature_label = "Label", n = "Tumours", kw_H = "Kruskal-Wallis H",
     kw_p = "Kruskal-Wallis p", kw_p_bh = "BH-adjusted (main set)", epsilon2 = "Panel A bar length", subtype_bh_significant = "Panel A: full colour if TRUE", highest_subtype = "Panel A fill", lowest_subtype = "Subtype with lowest median",
     n_cT = "Tumours with clinical T stage", jt_stat = "Jonckheere statistic", jt_p = "Jonckheere p", jt_p_bh = "BH-adjusted", cT_trend_bh_significant = "Panel B colour", rho_cT = "Panel B x", rho_cT_p = "Spearman p", rho_teff = "Panel B y")

## SuppFig 5 穩健性（原 Figure S2）------------------------------------------------------
v11 <- fread(sprintf("results/step11_versions_%s.csv", D2))
v_en <- c(main = "Main analysis", thr_0.55 = "Uno C threshold 0.55", thr_0.65 = "Uno C threshold 0.65", p97.5 = "Null 97.5th percentile", null_N1 = "Null N1 (equal weights)",
          null_N3 = "Null N3 (immune pool, univariable Cox; N2 where not applicable)", metapcna = "meta-PCNA residualisation", all_cohorts = "All cohorts incl. those used in the original paper",
          missing_10 = "Missing-gene threshold 10%", missing_30 = "Missing-gene threshold 30%", incl_approx = "Including approximate tier", center = "Centring-only scoring",
          gse13507_os = "GSE13507 with OS", excl_flagged = "Excluding fidelity-flagged signatures", harrell = "Harrell C instead of Uno C",
          dup_keep = "Duplicate signature counted twice (not prespecified)", excl_figread = "Excluding figure-read coefficients (not prespecified)")
S5a <- v11[, .(y_position_from_top = .I, version, version_label = v_en[version], n_sig, n_combo, n_reproduced, prop_reproduced_H1 = prop_reproduced, n_beat_null_all, prop_beat_null_all_H2 = prop_beat_null_all,
               H1_holds, H2_holds, reproduced_signatures = reproduced)]
put("SuppFig5A", S5a, "Supplementary Fig. 5", "A", "Proportion of judged signatures reproduced (H1) and above the null in all eligible cohorts (H2) per sensitivity version", "results/step11_versions_20261003.csv",
    "Original file name FigureS2_robustness_20261003.")
cols("SuppFig5A", y_position_from_top = "Row from top", version = "Version code", version_label = "Y-axis label", n_sig = "Signatures judged", n_combo = "Combinations", n_reproduced = "Reproduced", prop_reproduced_H1 = "x: proportion reproduced (dark)",
     n_beat_null_all = "Above null in all cohorts", prop_beat_null_all_H2 = "x: proportion above null (light)", H1_holds = "H1 direction unchanged", H2_holds = "H2 direction unchanged", reproduced_signatures = "Reproduced signatures")
sv <- fread(sprintf("results/step11_signature_by_version_%s.csv", D2))
keep <- sv[all_rep == TRUE | all_beat == TRUE, unique(signature_id)]
sv <- sv[signature_id %in% keep][, st := fcase(all_rep, "Reproduced", all_beat, "Above null only", default = "Neither")]
col_order <- names(sort(tapply(sv$all_rep * 2 + sv$all_beat, sv$signature_id, sum), decreasing = TRUE))
S5b <- sv[order(match(version, names(v_en)), match(signature_id, col_order)), .(version, version_label = v_en[version], y_position_from_top = match(version, names(v_en)), signature_id, signature_label = lab(signature_id),
           x_position = match(signature_id, col_order), n_coh, n_rep, all_rep, all_beat, tile_status = st)]
put("SuppFig5B", S5b, "Supplementary Fig. 5", "B", "Status tile of every signature reproduced or above the null in at least one version, by version", "results/step11_signature_by_version_20261003.csv",
    "Missing (version, signature) pairs are blank tiles: the signature was not judged in that version.")
cols("SuppFig5B", version = "Version code", version_label = "Row label (shared with panel A)", y_position_from_top = "Row from top", signature_id = "Signature identifier", signature_label = "X-axis label", x_position = "Column from left",
     n_coh = "Eligible cohorts in that version", n_rep = "Reproduced cohorts", all_rep = "Reproduced in all eligible cohorts", all_beat = "Above null in all eligible cohorts", tile_status = "Tile fill")

## SuppFig 6 標準化（原 Figure S1）-----------------------------------------------------
perf_all <- fread(sprintf("results/step2_performance_%s.csv", D))
pw <- dcast(perf_all[independence == "independent" & cohort %in% names(coh)], signature_id + cohort + tier ~ variant, value.var = "uno_c")
pw[, diff := center - zscore]
S6 <- pw[order(factor(cohort, names(coh)), signature_id), .(cohort = coh[cohort], signature_id, signature_label = lab(signature_id), tier, uno_c_zscore = zscore, uno_c_center = center, diff_center_minus_zscore = diff, abs_diff_gt_0.03 = abs(diff) > 0.03)]
put("SuppFig6", S6, "Supplementary Fig. 6", "five facets", "Uno C under z-score scoring (x) against centring-only scoring (y) for every independent signature-cohort cell; red if |difference| > 0.03",
    "results/step2_performance_20260929.csv", "Original file name FigureS1_standardisation_20261003. Cells with either value missing are not drawn by ggplot.")
cols("SuppFig6", cohort = "Facet", signature_id = "Signature identifier", signature_label = "Label", tier = "complete or approx", uno_c_zscore = "x", uno_c_center = "y", diff_center_minus_zscore = "center minus z-score", abs_diff_gt_0.03 = "Point colour (TRUE = red)")

## manifest ---------------------------------------------------------------------------
man <- rbindlist(MAN); fwrite(man, sprintf("%s/manifest_%s.csv", OUT, date), bom = FALSE)
cl <- rbindlist(COLS); fwrite(cl, sprintf("%s/columns_%s.csv", OUT, date), bom = FALSE)
cat("sheets:", nrow(man), " column definitions:", nrow(cl), "\n")
## 抽查用數字（對稿件 Results v5 與圖說）
cat(sprintf("CHECK Fig3 median signature C (complete tier, independent): %s\n", paste(sprintf("%s=%.3f", cohs, med_c), collapse = ", ")))
cat(sprintf("CHECK Fig3 median signature C (eligible_main cells only): %s\n", paste(sprintf("%s=%.3f", cohs, sapply(cohs, function(k) median(perf[eligible_main == TRUE & tier == "complete" & signature_id != DUP & cohort == k, uno_c], na.rm = TRUE))), collapse = ", ")))
cat(sprintf("CHECK Fig6 T-effector AUC: %s\n", paste(sprintf("%s=%.3f (%.3f-%.3f)", tb$cohort, tb$teff_auc, tb$teff_lo, tb$teff_hi), collapse = "; ")))
cat(sprintf("CHECK Fig5 primary layer: n=%d, sig_pos=%d, beats_null95=%d, both=%d; median HR primary=%.2f MIBC=%.2f UROMOL=%.2f; UROMOL sig_pos=%d/%d\n",
            nrow(F5[layer == "primary"]), sum(F5[layer == "primary"]$sig_pos), sum(F5[layer == "primary"]$beats_null95), sum(F5[layer == "primary"]$sig_pos & F5[layer == "primary"]$beats_null95),
            median(F5[layer == "primary"]$hr), median(F5[layer == "MIBC"]$hr), median(F5[layer == "NMIBC_UROMOL"]$hr), sum(F5[layer == "NMIBC_UROMOL"]$sig_pos), nrow(F5[layer == "NMIBC_UROMOL"])))
cat(sprintf("CHECK Fig4A observed=%d P=%.3f; Fig8A rho=%.2f p=%.2f n=%d; Fig6 n per cohort: %s\n", mrow$n_reproduced, mrow$p_chance_ge_obs, qm$rho, qm$p, qm$n, paste(F6a[, .N, by = cohort][, paste(cohort, N)], collapse = ", ")))
cat(sprintf("CHECK SuppFig1 main cells=%d, >p95=%d, median rank=%.2f, >0.5=%.0f%%; UROMOL >p95=%d/%d\n", nrow(pk[eligible_main == TRUE]), sum(pk[eligible_main == TRUE]$obs_gt_p95), median(pk[eligible_main == TRUE]$pct_rank),
            100 * mean(pk[eligible_main == TRUE]$pct_rank > 0.5), sum(pk[cohort == "UROMOL"]$obs_gt_p95), nrow(pk[cohort == "UROMOL"])))
cat(sprintf("CHECK SuppFig3B signatures=%d, pairs=%d, median rho=%.2f\n", length(ss), nrow(pcn), median(pcn$rho)))
