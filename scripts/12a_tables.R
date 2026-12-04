# 12a_tables.R — 論文主表 Table 1 到 4（設計 v2.1 第六節）
# 只讀前面各步驟的結果檔，不重算任何統計量；主版一律 z-score、完整係數、去重複（保留 Tang_2020_32763782）。
#   Table 1：signature 特性總表（64 篇），含計分層、宣稱範圍、各世代獨立性旗標、TCGA 忠實度。
#   Table 2：主分析 51 個 signature × 範圍一致獨立世代的 Uno C、校正 HR、N2 第 95 百分位與百分位排名、組合與 signature 判定、primary 層 pooled HR。
#   Table 3：ICI 族群內 response AUC、ΔAUC vs T-effector、OS HR（主集合：完整係數、原文未用過該 ICI 世代）。
#   Table 4：報告品質七項的陽性數、評分者一致性（kappa）、與重現世代數的 Spearman。
# 用法：Rscript 12a_tables.R <date>
# 輸出：results/tables/Table1-4_<date>.csv、results/tables/Tables_main_<date>.docx
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(flextable); library(officer) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"
D <- "20260929"; DUP <- "Jiang_2020_32884943"; VR <- "zscore"
dir.create("results/tables", showWarnings = FALSE)

lab <- function(sid) sub("^(.+)_([0-9]{4})_([0-9]+)$", "\\1 \\2 (\\3)", sid)
f2 <- function(x) ifelse(is.na(x), "", sprintf("%.2f", x))
f3 <- function(x) ifelse(is.na(x), "", sprintf("%.3f", x))
ci <- function(e, lo, hi, d = 2) ifelse(is.na(e), "", ifelse(!is.na(lo) & lo < 0, sprintf(paste0("%.", d, "f (%.", d, "f to %.", d, "f)"), e, lo, hi),
                                                          sprintf(paste0("%.", d, "f (%.", d, "f–%.", d, "f)"), e, lo, hi)))
coh_lab <- c(GSE31684 = "GSE31684", GSE48075 = "GSE48075", GSE32894 = "GSE32894", GSE13507_all = "GSE13507", UROMOL = "UROMOL")

idx <- fread("signatures/signature_index.csv", colClasses = list(character = "pmid"))
scope <- fread(sprintf("results/signature_scope_%s.csv", D), colClasses = list(character = "pmid"))
flags <- fread("signatures/cohort_overlap_flags_20260929.csv", colClasses = list(character = "pmid"))
fid <- fread(sprintf("results/fidelity_check_%s.csv", D))[variant == VR]

## Table 1 ------------------------------------------------------------------
tier_lab <- c(complete = "Complete coefficients", approx = "Approximate (equal weight)", not_reproducible = "Not reproducible", not_evaluable = "Not evaluable")
scope_lab <- c(all_BLCA = "All BLCA", MIBC = "MIBC")
fl <- dcast(flags[cohort %in% c("GSE31684", "GSE48075", "GSE32894", "GSE13507", "UROMOL", "IMvigor210", "GSE176307")],
            signature_id ~ cohort, value.var = "independence")
code <- function(x) fcase(x == "independent", "I", x == "validated", "V", x == "train", "T", default = "")
for (cc in setdiff(names(fl), "signature_id")) fl[, (cc) := code(get(cc))]
t1 <- merge(idx[, .(signature_id, pmid, first_author, year, journal, category, score_type, n_genes, extraction_status)],
            scope[, .(signature_id, scope_claim, tier)], by = "signature_id", all.x = TRUE)
t1 <- merge(t1, fl, by = "signature_id", all.x = TRUE)
t1 <- merge(t1, fid[, .(signature_id, tcga_uno_c = uno_c, fidelity_flag)], by = "signature_id", all.x = TRUE)
t1[, main_analysis := tier == "complete" & signature_id != DUP]
t1 <- t1[order(factor(tier, names(tier_lab)), as.integer(year), first_author)]
cat_lab <- c(immune_gene_signature = "Immune genes", immune_cell_related = "Immune-cell related", immune_gene_pair = "Immune gene pairs", TME_derived = "Tumour microenvironment",
             immune_hybrid = "Immune hybrid", immune_checkpoint_gene_signature = "Immune checkpoint genes", immune_gene_set_score = "Immune gene-set score",
             inflammatory_response = "Inflammatory response", immune_cell_related_ML = "Immune-cell related (ML)", immune_gene_signature_ML = "Immune genes (ML)")
st_lab1 <- c(weighted_linear = "Weighted linear", gene_pair = "Gene pairs", other = "Other (non-linear)", gene_set = "Gene-set scores", NR = "Not reported", equal_weight = "Equal weight")
t1[, genes_n := sub("^([0-9]+).*", "\\1", n_genes)][, genes_n := fcase(grepl("pairs", n_genes), paste(genes_n, "pairs"), grepl("gene sets", n_genes), paste(genes_n, "gene sets"),
                                                                         grepl("lncRNA", n_genes), paste0(genes_n, " (1 lncRNA)"), default = genes_n)]
T1 <- t1[, .(Signature = lab(signature_id), PMID = pmid, Journal = journal, Category = cat_lab[category], `Score type` = st_lab1[score_type], Genes = genes_n,
             Tier = tier_lab[tier], `Claimed scope` = scope_lab[scope_claim],
             GSE31684, GSE48075, GSE32894, GSE13507, UROMOL, IMvigor210, GSE176307,
             `TCGA Uno C` = f3(tcga_uno_c), `Fidelity flag` = fifelse(fidelity_flag %in% TRUE, "Yes", ""),
             `In H1/H2 denominator` = "")]
# H1/H2 分母 = Step 4 可判定的 51 個
sc <- fread(sprintf("results/step4_signature_calls_%s.csv", D))[variant == VR & signature_id != DUP]
T1[, `In H1/H2 denominator` := fifelse(t1$signature_id %in% sc$signature_id, "Yes", "")]
fwrite(T1, sprintf("results/tables/Table1_signatures_%s.csv", date))
t1_note <- sprintf(paste("Cohort columns: I, independent (not used in the original paper); V, used for validation in the original paper; T, used for training.",
  "Scope-consistent primary cohorts: GSE31684 and GSE48075 for MIBC-claimed signatures; additionally GSE32894 and GSE13507 for all-BLCA signatures; UROMOL is a transportability (NMIBC) cohort for all signatures.",
  "Tier counts: complete %d, approximate %d, not reproducible %d, not evaluable %d.",
  "Jiang 2020 (32884943) reports the same signature as Tang 2020 (32763782) and was counted once in the main analysis.",
  "TCGA Uno C is the re-computed value in the training cohort (fidelity check only)."),
  sum(t1$tier == "complete"), sum(t1$tier == "approx"), sum(t1$tier == "not_reproducible"), sum(t1$tier == "not_evaluable"))

## Table 2 ------------------------------------------------------------------
cc <- fread(sprintf("results/step4_combo_calls_%s.csv", D))[variant == VR & signature_id != DUP]
s3 <- fread(sprintf("results/step3_null_summary_%s.csv", D))[variant == VR & primary_null == TRUE, .(signature_id, cohort, pct_rank)]
pc <- fread(sprintf("results/step4b_pooled_cox_bh_%s.csv", D))[variant == VR & layer == "primary"]
cc <- merge(cc, s3, by = c("signature_id", "cohort"), all.x = TRUE)
cc <- merge(cc, sc[, .(signature_id, sig_status = status, n_cohorts, n_reproduced)], by = "signature_id")
cc <- merge(cc, pc[, .(signature_id, p_hr = hr, p_lo = hr_lo, p_hi = hr_hi, p_k = k, beats_null95, bh_emp)], by = "signature_id", all.x = TRUE)
st_lab <- c(reproduced = "Reproduced", partial = "Partial", not_reproduced = "Not reproduced")
ord <- cc[, .(best = max(uno_c)), by = signature_id][order(-best)]$signature_id
cc[, so := match(signature_id, ord)][, co := match(cohort, names(coh_lab))]
cc <- cc[order(factor(sig_status, names(st_lab)), so, co)]
T2 <- cc[, .(Signature = lab(signature_id), `Signature call` = st_lab[sig_status], Cohort = coh_lab[cohort], Endpoint = endpoint,
             `n/events` = paste0(n, "/", events), `Uno C (95% CI)` = ci(uno_c, uno_lo, uno_hi, 3),
             `Adjusted HR per SD (95% CI)` = ci(hr_sd, hr_lo, hr_hi), `N2 95th pct` = f3(p95), `N2 percentile rank` = sprintf("%.0f", 100 * pct_rank),
             `Combination call` = fcase(status == "reproduced", "Reproduced", status == "partial", "Partial", default = "Not reproduced"),
             Reverse = fifelse(reverse, "Yes", ""),
             `Pooled cohorts (k)` = as.character(p_k), `Pooled HR, primary layer (95% CI)` = ci(p_hr, p_lo, p_hi), `Pooled > null 95th` = fifelse(beats_null95 %in% TRUE, "Yes", ""),
             `Pooled > null, BH` = fifelse(beats_null95 %in% TRUE & bh_emp < 0.05, "Yes", ""))]
# signature 層級欄只在每個 signature 第一列顯示
dupr <- duplicated(cc$signature_id)
T2[dupr, c("Signature", "Signature call", "Pooled cohorts (k)", "Pooled HR, primary layer (95% CI)", "Pooled > null 95th", "Pooled > null, BH") := ""]
fwrite(T2, sprintf("results/tables/Table2_reproducibility_%s.csv", date))
gr <- fread(sprintf("results/step4_summary_grid_%s.csv", D))[main == TRUE]
t2_note <- sprintf(paste("Main analysis: z-score scoring, complete-coefficient tier, %d signatures and %d signature–cohort combinations in scope-consistent independent cohorts.",
  "A combination was reproduced when Uno C ≥ 0.60, the adjusted HR per SD was > 1 with a 95%% CI excluding 1, and Uno C exceeded the 95th percentile of the N2 null (1,000 random gene sets with the signature's own coefficients permuted);",
  "partial when criterion 1 or 2 held but not all three. Reverse: Uno C below the N2 5th percentile.",
  "Signature call: reproduced when all of its eligible combinations were reproduced; partial when at least one but not all were reproduced; otherwise not reproduced.",
  "Uno C is shown to three decimals because the 0.60 threshold was applied to unrounded values.",
  "Observed reproduced signatures %d (%.1f%%); expected by chance %.2f; P(≥ %d by chance) = %.3f.",
  "Pooled HR: one-stage Cox stratified by cohort across the signature's primary-layer cohorts; when k = 1 it equals the single-cohort HR.",
  "'Pooled > null 95th' compares it with the same model fitted to the random gene sets (uncorrected); 'BH' after Benjamini-Hochberg correction of the empirical p across signatures.",
  "Uno C 95%% CI by 1,000 bootstrap resamples. Covariates per cohort as in Methods; a single covariate was used when events per variable < 10."),
  gr$n_sig_judged, gr$n_combo, gr$n_reproduced, 100 * gr$prop_reproduced, gr$chance_expected, gr$n_reproduced, gr$p_chance_ge_obs)

## Table 3 ------------------------------------------------------------------
ici <- fread(sprintf("results/step5_ici_%s.csv", D))[variant == VR & main == TRUE & signature_id != DUP]
tb <- fread(sprintf("results/step5_teff_benchmark_%s.csv", D))
w <- function(cn) ici[cohort == cn, .(signature_id, auc = ci(auc, auc_lo, auc_hi, 3), bh = f3(auc_p_bh), dauc = ci(dauc_vs_teff, dauc_lo, dauc_hi, 3), os = ci(os_hr, os_hr_lo, os_hr_hi),
                                    assoc = resp_assoc, sortv = auc)]
a <- w("IMvigor210"); b <- w("GSE176307")
setnames(a, c("signature_id", paste0("IMv_", c("auc", "bh", "dauc", "os", "assoc", "sortv"))))
setnames(b, c("signature_id", paste0("BACI_", c("auc", "bh", "dauc", "os", "assoc", "sortv"))))
t3 <- merge(a, b, by = "signature_id", all = TRUE)
t3[, both := !is.na(IMv_auc) & !is.na(BACI_auc)]
t3 <- t3[order(-both, -pmax(IMv_sortv, BACI_sortv, na.rm = TRUE))]
teff <- data.table(signature_id = "T-effector (reference)",
  IMv_auc = ci(tb[cohort == "IMvigor210", teff_auc], tb[cohort == "IMvigor210", teff_lo], tb[cohort == "IMvigor210", teff_hi], 3),
  IMv_os = ci(tb[cohort == "IMvigor210", teff_hr], tb[cohort == "IMvigor210", teff_hr_lo], tb[cohort == "IMvigor210", teff_hr_hi]),
  BACI_auc = ci(tb[cohort == "GSE176307", teff_auc], tb[cohort == "GSE176307", teff_lo], tb[cohort == "GSE176307", teff_hi], 3),
  BACI_os = ci(tb[cohort == "GSE176307", teff_hr], tb[cohort == "GSE176307", teff_hr_lo], tb[cohort == "GSE176307", teff_hr_hi]))
t3 <- rbind(teff, t3, fill = TRUE)
na2 <- function(x) fifelse(is.na(x), "", x)
border <- ici[resp_assoc == TRUE & auc_lo < 0.501, unique(signature_id)]
rev_ici <- ici[reverse == TRUE, paste0(lab(signature_id), " in ", cohort)]
T3 <- t3[, .(Signature = paste0(fifelse(grepl("_[0-9]{4}_", signature_id), lab(signature_id), signature_id), fifelse(signature_id %in% border, " †", "")),
             `Both cohorts independent` = fifelse(both %in% TRUE, "Yes", ""),
             `IMvigor210 AUC (95% CI)` = na2(IMv_auc), `IMvigor210 BH p` = na2(IMv_bh), `IMvigor210 ΔAUC vs T-eff (95% CI)` = na2(IMv_dauc), `IMvigor210 OS HR (95% CI)` = na2(IMv_os),
             `GSE176307 AUC (95% CI)` = na2(BACI_auc), `GSE176307 BH p` = na2(BACI_bh), `GSE176307 ΔAUC vs T-eff (95% CI)` = na2(BACI_dauc), `GSE176307 OS HR (95% CI)` = na2(BACI_os))]
fwrite(T3, sprintf("results/tables/Table3_ici_%s.csv", date))
s5 <- fread(sprintf("results/step5_summary_%s.csv", D))[variant == VR & tiers == "complete"]
t3_note <- sprintf(paste("Response: CR/PR versus SD/PD (IMvigor210 n = %d, %d responders; GSE176307 n = %d, %d responders).",
  "AUC is for higher risk score predicting non-response (score direction fixed a priori); ΔAUC is paired DeLong versus the 8-gene T-effector signature.",
  "OS HR per SD adjusted for immune-cell PD-L1 and TMB (IMvigor210) or TMB (GSE176307).",
  "Main set: complete-coefficient signatures not used in the original paper for that cohort (IMvigor210 %d, GSE176307 %d; %d independent in both).",
  "No signature had a ΔAUC lower bound > 0. Signatures associated with response in both cohorts (AUC lower bound > 0.5): %d (†, %s; its lower bound in one cohort is %.4f, a boundary case).",
  "Reverse association (AUC upper bound < 0.5): %s."),
  tb[cohort == "IMvigor210", n_resp], tb[cohort == "IMvigor210", n_responders], tb[cohort == "GSE176307", n_resp], tb[cohort == "GSE176307", n_responders],
  sum(!is.na(t3$IMv_sortv)), sum(!is.na(t3$BACI_sortv)), s5$n_both_independent, s5$n_resp_assoc_both,
  paste(lab(border), collapse = ", "), min(ici[signature_id %in% border & resp_assoc == TRUE, auc_lo]), paste(rev_ici, collapse = "; "))

## Table 4 ------------------------------------------------------------------
ag <- fread(sprintf("results/step8_agreement_%s.csv", D))
qd <- fread("results/step8_quality_descriptive_20261008.csv")   # 2026-10-08 起品質分數改用兩位作者人工裁定（08h）
qi <- fread("results/step8_quality_items_20261008.csv")[scores == "final" & variant == VR]
qm <- fread("results/step8_quality_vs_reproduction_20261008.csv")[scores == "final" & variant == VR & outcome == "n_reproduced" & subset == "all"]
pw8 <- fread("results/step8_power_sim_20261008.csv")
item_lab <- c(q1 = "Coefficients reported", q2 = "Expression unit stated", q3 = "Cut-off prespecified", q4 = "External validation",
              q5 = "Multivariable analysis", q6 = "Code public", q7 = "Tested in ICI cohort")
t4 <- merge(qd[item %in% names(item_lab)], ag[item %in% names(item_lab)], by = "item", all.x = TRUE)
t4 <- merge(t4, qi[, .(item, rho, p, p_bh)], by = "item", all.x = TRUE)
T4 <- t4[, .(Item = paste0(item, ". ", item_lab[item]), `Yes, n/N (%)` = sprintf("%d/%d (%.0f%%)", n_yes, n, 100 * prop_yes),
             `Fleiss κ (3 raters, 12 papers)` = f2(fleiss12_kappa), `κ rater 1 vs 3 (55 papers)` = f2(rater1_sonnet_vs_rater3_codex_kappa),
             `κ rater 1 vs 2 (12)` = f2(rater1_sonnet_vs_rater2_user_kappa), `κ rater 2 vs 3 (12)` = f2(rater2_user_vs_rater3_codex_kappa),
             `Spearman ρ with reproduced cohorts` = f2(rho), `BH p` = f3(p_bh))]
tot <- qd[item %in% c("total", "total_q2_q7")][1]
T4 <- rbind(T4, data.table(Item = "Total score (q2–q7)", `Yes, n/N (%)` = sprintf("median %s (IQR %s–%s)", tot$median, tot$q1, tot$q3),
  `Spearman ρ with reproduced cohorts` = f2(qm$rho)), fill = TRUE)
for (j in names(T4)) T4[is.na(get(j)), (j) := ""]
fwrite(T4, sprintf("results/tables/Table4_quality_%s.csv", date))
t4_note <- sprintf(paste("Rater 1, model rater at extraction (before any results); rater 2, author (12 stratified-sampled papers, rated item by item in a structured interview);",
  "rater 3, independent model rater blinded to other raters. A rating sheet first submitted for rater 2 was found to be AI-completed and was discarded; rater 2 had access to it before rating.",
  "Final scores: the 35 rating disagreements were adjudicated independently by two authors (primary adjudicator C.-K.C., who did not know the reproducibility results and had not seen the LLM adjudication; secondary adjudicator H.-H.C., who was rater 2, knew the reproducibility results and had seen the LLM adjudication); remaining differences were resolved by discussion, with the primary adjudicator prevailing where no consensus was reached. An earlier adjudication by an LLM-based assistant is retained for comparison only.",
  "Spearman ρ between rater 1 and rater 3 total scores: %.2f. Total-score association p (unadjusted) = %.2f.",
  "Correlation population: %d complete-coefficient signatures with ≥ 1 scope-consistent independent cohort (%d with any reproduced cohort).",
  "q1 is tied to the scoring tier and was described only. H4 (ρ ≥ 0.35) was not supported; probability of observing ρ ≥ 0.35 with p < 0.05 was %.0f%% under a 2.7-fold increase in odds of reproduction per SD of quality score.", "BH correction across the six items q2–q7."),
  ag[item == "total_q2_q7", rater1_sonnet_vs_rater3_codex_spearman], qm$p, qm$n, qm$n_any_rep, 100 * pw8[beta_per_SD == 1, power_rho_ge_035_and_p05])

## Word 檔 ------------------------------------------------------------------
ft <- function(d, title, note, fs = 7) {
  x <- flextable(d) |> fontsize(size = fs, part = "all") |> font(fontname = "Arial", part = "all") |> bold(part = "header") |>
    padding(padding = 1, part = "all") |> theme_booktabs() |> autofit() |>
    fontsize(size = fs, part = "all") |> add_header_lines(title) |> add_footer_lines(note) |> fontsize(size = fs - 0.5, part = "footer")
  x
}
land <- prop_section(page_size = page_size(orient = "landscape"), type = "nextPage")
doc <- body_set_default_section(read_docx(), prop_section(page_size = page_size(orient = "landscape")))
doc <- body_add_flextable(doc, ft(T1, "Table 1. Characteristics of the 64 included immune-related prognostic signatures", t1_note, 6))
doc <- body_add_break(doc)
doc <- body_add_flextable(doc, ft(T2, "Table 2. Reproducibility of complete-coefficient signatures in scope-consistent independent cohorts", t2_note, 6))
doc <- body_add_break(doc)
doc <- body_add_flextable(doc, ft(T3, "Table 3. Association with response and overall survival in ICI-treated cohorts", t3_note, 6))
doc <- body_add_break(doc)
doc <- body_add_flextable(doc, ft(T4, "Table 4. Reporting-quality items, inter-rater agreement and association with reproducibility", t4_note, 7))

# officer 直接寫入中文路徑會產生截斷的 zip，先寫到暫存資料夾再複製
tmpd <- tempfile(fileext = ".docx"); print(doc, target = tmpd)
stopifnot(file.copy(tmpd, sprintf("results/tables/Tables_main_%s.docx", date), overwrite = TRUE))
cat("Table rows: T1", nrow(T1), "| T2", nrow(T2), "(signatures", uniqueN(cc$signature_id), ") | T3", nrow(T3), "| T4", nrow(T4), "\n")
cat(t2_note, "\n\n", t3_note, "\n\n", t4_note, "\n")
