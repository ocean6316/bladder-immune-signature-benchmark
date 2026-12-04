# 12c_supplement.R — 補充圖表（設計 v2.1 第六節「補充」列：忠實度、方向反轉、對標準化敏感、全部敏感度、GSE87304、原文矛盾；另附資料表）
# 只讀前面各步驟的結果檔，不重算統計量；主版 z-score、完整係數、去重複（保留 Tang_2020_32763782），另述者除外。
#   Table S1 忠實度（TCGA 重算 vs 原文訓練報告值、符號一致率、標記）
#   Table S2 方向反轉（Uno C < 主要空分布第 5 百分位，或校正 HR 上限 < 1；獨立世代，兩種計分版本）
#   Table S3 對標準化敏感（z-score 與 center 的 Uno C 差 > 0.03，或組合／signature 判定不同）
#   Table S4a–g 全部敏感度：Step 11 的 16 個版本、Step 4 的 48 格、Step 4b EPV、Step 6 基線、Step 8 評分者與結局、Step 5 藥物分層、UROMOL EORTC 高風險
#   Table S5 GSE87304（分型、cT、與 T-effector 相關）
#   Table S6 原文內部不一致（描述性）
#   Data S1 Step 2 全部表現值；Data S2 品質分數；Data S3 核心基因
#   Figure S1 z-score vs center；S2 穩健性版本；S3 GSE87304；S4 百分位排名分布（隨機組校準）；S5 增量 ΔC vs 隨機組
# 用法：Rscript 12c_supplement.R <date>
# 輸出：results/tables/supplement/、results/figures/supplement/、results/tables/Supplementary_Tables_<date>.docx
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(ggplot2); library(patchwork); library(flextable); library(officer) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"
D <- "20260929"; D2 <- "20261003"; DUP <- "Jiang_2020_32884943"; VR <- "zscore"
TD <- "results/tables/supplement"; FD <- "results/figures/supplement"; dir.create(TD, FALSE, TRUE); dir.create(FD, FALSE, TRUE)
lab <- function(sid) sub("^(.+)_([0-9]{4})_([0-9]+)$", "\\1 \\2 (\\3)", sid)
f2 <- function(x) ifelse(is.na(x), "", sprintf("%.2f", x)); f3 <- function(x) ifelse(is.na(x), "", sprintf("%.3f", x))
ci <- function(e, lo, hi, d = 2) ifelse(is.na(e), "", ifelse(!is.na(lo) & lo < 0, sprintf(paste0("%.", d, "f (%.", d, "f to %.", d, "f)"), e, lo, hi),
                                                          sprintf(paste0("%.", d, "f (%.", d, "f–%.", d, "f)"), e, lo, hi)))
yn <- function(x) fifelse(x %in% TRUE, "Yes", "")
coh <- c(GSE31684 = "GSE31684", GSE48075 = "GSE48075", GSE32894 = "GSE32894", GSE13507_all = "GSE13507", UROMOL = "UROMOL")
# 2026-10-03 依 CSBJ 圖格式規定：serif 字型、無格線、面板標籤 (a)(b)、不用灰階填色、符號約 6 pt
FF <- "serif"
th <- theme_bw(base_size = 8, base_family = FF) + theme(panel.grid = element_blank(), strip.background = element_rect(fill = "#DEEBF7", colour = NA), plot.tag = element_text(face = "bold", size = 10))
update_geom_defaults("text", list(family = FF))
TAG <- plot_annotation(tag_levels = "A", tag_prefix = "(", tag_suffix = ")")   # 依期刊 Word 範本用大寫 (A)、(B)
PS <- 2.1
save2 <- function(p, name, w, h) { f <- sprintf("%s/%s_%s", FD, name, date)
  ggsave(paste0(f, ".pdf"), p, width = w, height = h, units = "mm", device = cairo_pdf); ggsave(paste0(f, ".png"), p, width = w, height = h, units = "mm", dpi = 300, bg = "white") }
TAB <- list()   # name -> list(data, title, note)
put <- function(key, d, title, note) { for (j in names(d)) if (!is.character(d[[j]])) d[[j]] <- as.character(d[[j]]); for (j in names(d)) d[is.na(get(j)), (j) := ""]
  fwrite(d, sprintf("%s/%s_%s.csv", TD, key, date)); TAB[[key]] <<- list(d = d, title = title, note = note) }

perf <- fread(sprintf("results/step2_performance_%s.csv", D))
s3 <- fread(sprintf("results/step3_null_summary_%s.csv", D))
cc <- fread(sprintf("results/step4_combo_calls_%s.csv", D))
sc <- fread(sprintf("results/step4_signature_calls_%s.csv", D))
idx <- fread("signatures/signature_index.csv", colClasses = list(character = "pmid"))

## S1 忠實度 ------------------------------------------------------------------
fid <- fread(sprintf("results/fidelity_check_%s.csv", D)); sg <- fread(sprintf("results/fidelity_sign_agreement_%s.csv", D))
fz <- fid[variant == VR]; fcn <- fid[variant == "center", .(signature_id, uno_center = uno_c)]
s1 <- merge(merge(fz, fcn, by = "signature_id", all.x = TRUE), sg[, .(signature_id, n_genes_coef, n_agree)], by = "signature_id", all.x = TRUE)
s1 <- s1[order(-fidelity_flag, gap_c, gap_auc)]
S1 <- s1[, .(Signature = lab(signature_id), Tier = tier, `Score type` = score_type, `n/events` = paste0(n, "/", events),
             `Uno C, z-score (95% CI)` = ci(uno_c, uno_lo, uno_hi, 3), `Uno C, center` = f3(uno_center), `Harrell C` = f3(harrell_c),
             `AUC 1/3/5 y` = paste(f2(auc12), f2(auc36), f2(auc60), sep = "/"),
             `Reported C` = f3(rep_c), `Reported AUC 1/3/5 y` = fifelse(is.na(rep_a1) & is.na(rep_a3) & is.na(rep_a5), "", paste(f2(rep_a1), f2(rep_a3), f2(rep_a5), sep = "/")),
             `Gap C (reported − re-computed)` = f3(gap_c), `Gap AUC` = f3(gap_auc),
             `Genes with sign concordant with TCGA univariable Cox` = fifelse(is.na(n_agree), "", paste0(n_agree, "/", n_genes_coef)),
             `Flag: C < 0.55` = yn(flag_lowC), `Flag: gap > 0.10` = yn(flag_gap), `Fidelity flag` = yn(fidelity_flag))]
put("TableS1_fidelity", S1, "Table S1. Implementation fidelity in the TCGA-BLCA training cohort",
    sprintf(paste("Re-computed metrics in TCGA-BLCA (OS) compared with the training-set values reported in each paper (same metric and time point only).",
      "Flag: re-computed Uno C < 0.55, or re-computed value more than 0.10 below the reported value (Gap C compares the reported C-index with re-computed Harrell C; Gap AUC with the same time point).",
      "Flagged signatures (%d) were kept in the main analysis and excluded in a sensitivity analysis.",
      "Sign concordance: number of genes whose extracted coefficient sign matches the direction of its univariable Cox association in TCGA; not applicable to gene-pair and gene-set models."), sum(fz$fidelity_flag)))

## S2 方向反轉 ----------------------------------------------------------------
pr <- s3[primary_null == TRUE & independence == "independent" & cohort %in% names(coh), .(signature_id, cohort, variant, null, obs_uno_c, p05, obs_lt_p05, eligible_main, tier)]
pr <- merge(pr, perf[, .(signature_id, cohort, variant, hr_sd, hr_lo, hr_hi)], by = c("signature_id", "cohort", "variant"), all.x = TRUE)
rv <- pr[obs_lt_p05 == TRUE | (!is.na(hr_hi) & hr_hi < 1)][order(variant != VR, signature_id, cohort)]
S2 <- rv[, .(Signature = lab(signature_id), Scoring = variant, Tier = tier, Cohort = coh[cohort], `Main-analysis cell` = yn(eligible_main & signature_id != DUP),
             `Uno C` = f3(obs_uno_c), `Null` = null, `Null 5th pct` = f3(p05), `Uno C < null 5th` = yn(obs_lt_p05), `Adjusted HR per SD (95% CI)` = ci(hr_sd, hr_lo, hr_hi),
             `HR upper bound < 1` = yn(!is.na(hr_hi) & hr_hi < 1))]
put("TableS2_reverse", S2, "Table S2. Signatures with a reversed association in independent cohorts",
    paste("Prespecified definition: Uno C below the 5th percentile of the primary null (N2; N1 for gene-set and approximate signatures).",
          "Descriptive extension (not prespecified): adjusted HR per SD with an upper 95% CI bound < 1.",
          "All independent cells meeting either criterion are shown for both scoring versions; 'Main-analysis cell' marks scope-consistent complete-coefficient cells used for H1/H2.",
          "Jiang 2020 (32884943) and Tang 2020 (32763782) have identical scores."))

## S3 對標準化敏感 --------------------------------------------------------------
pw <- dcast(perf[independence == "independent" & cohort %in% names(coh)], signature_id + cohort + tier ~ variant, value.var = "uno_c")
pw[, diff := center - zscore]
cw <- dcast(cc, signature_id + cohort ~ variant, value.var = "status"); setnames(cw, c("center", "zscore"), c("call_center", "call_zscore"))
sw <- dcast(sc, signature_id ~ variant, value.var = "status"); setnames(sw, c("center", "zscore"), c("sig_center", "sig_zscore"))
s3d <- merge(merge(pw, cw, by = c("signature_id", "cohort"), all.x = TRUE), sw, by = "signature_id", all.x = TRUE)
s3d <- s3d[abs(diff) > 0.03 | (!is.na(call_zscore) & call_zscore != call_center) | (!is.na(sig_zscore) & sig_zscore != sig_center)][order(-abs(diff))]
S3 <- s3d[, .(Signature = lab(signature_id), Tier = tier, Cohort = coh[cohort], `Uno C z-score` = f3(zscore), `Uno C center` = f3(center), `Difference (center − z-score)` = f3(diff),
              `Combination call z-score` = call_zscore, `Combination call center` = call_center, `Signature call z-score` = sig_zscore, `Signature call center` = sig_center)]
nind <- nrow(pw)
put("TableS3_standardization", S3, "Table S3. Signature–cohort cells sensitive to the standardisation of expression values",
    sprintf(paste("Uno C under z-score scoring (genes standardised to unit variance within cohort; main) and centring only (coefficients applied to mean-centred values; prespecified secondary).",
      "Listed when the absolute difference exceeded 0.03 (%d of %d independent cells; 58 of 291 when cells used in the original papers are included) or when the reproduction call differed between versions.",
      "Call columns are filled only for scope-consistent complete-coefficient cells; rows listed only because the signature-level call differed repeat across cohorts."),
      sum(abs(pw$diff) > 0.03, na.rm = TRUE), nind))

## S4 全部敏感度 ----------------------------------------------------------------
v11 <- fread(sprintf("results/step11_versions_%s.csv", D2))
v_en <- c(main = "Main analysis", thr_0.55 = "Uno C threshold 0.55", thr_0.65 = "Uno C threshold 0.65", p97.5 = "Null 97.5th percentile", null_N1 = "Null N1 (equal weights)",
          null_N3 = "Null N3 (immune pool, univariable Cox; N2 where not applicable)", metapcna = "meta-PCNA residualisation", all_cohorts = "All cohorts incl. those used in the original paper",
          missing_10 = "Missing-gene threshold 10%", missing_30 = "Missing-gene threshold 30%", incl_approx = "Including approximate tier", center = "Centring-only scoring",
          gse13507_os = "GSE13507 with OS", excl_flagged = "Excluding fidelity-flagged signatures", harrell = "Harrell C instead of Uno C",
          dup_keep = "Duplicate signature counted twice (not prespecified)", excl_figread = "Excluding figure-read coefficients (not prespecified)")
S4a <- v11[, .(Version = v_en[version], Signatures = n_sig, Combinations = n_combo, Reproduced = sprintf("%d (%.1f%%)", n_reproduced, 100 * prop_reproduced),
               `Above null in all cohorts` = sprintf("%d (%.1f%%)", n_beat_null_all, 100 * prop_beat_null_all), `H1 holds` = yn(H1_holds), `H2 holds` = yn(H2_holds),
               `Reproduced signatures` = gsub(";", "; ", sapply(strsplit(reproduced, ";"), function(x) paste(lab(x), collapse = ";"))))]
put("TableS4a_robustness", S4a, "Table S4a. Robustness of H1 and H2 to one-at-a-time changes in the analysis",
    "Each version changes one element of the main analysis. Prespecified robustness criterion: H1 and H2 keep their direction in ≥ 80% of versions. Both held in 16/16 versions (14/14 prespecified); because observed proportions were 0% to 10%, the criterion has little power to overturn the conclusions.")
gr <- fread(sprintf("results/step4_summary_grid_%s.csv", D))
S4b <- gr[, .(Scoring = variant, `Uno C threshold` = threshold, `Null percentile` = percentile, Duplicate = fifelse(dup == "merge", "counted once", "counted twice"), Tiers = tiers,
              Main = yn(main), Judged = n_sig_judged, Reproduced = n_reproduced, Partial = n_partial, `Chance expected` = f3(chance_expected), `P(chance ≥ observed)` = f3(p_chance_ge_obs),
              Combinations = n_combo, `Combinations reproduced` = n_combo_reproduced, `Combinations chance expected` = f3(combo_chance_expected), `Reverse combinations` = n_combo_reverse)]
put("TableS4b_grid", S4b, "Table S4b. Reproduction counts across 48 built-in settings with N2 chance calibration",
    "Chance expectation: the identical reproduction rule applied to 1,000 sets of N2 random gene sets. Settings counting the duplicate signature twice were not prespecified.")
ep <- fread(sprintf("results/step4b_epv_sensitivity_%s.csv", D))[variant == VR & signature_id != DUP]
S4c <- ep[, .(Signature = lab(signature_id), Layer = layer, Cohorts = gsub(";", ", ", cohorts), `Pooled HR, main covariates (lower 95% bound)` = paste0(f2(hr_main), " (", f2(hr_lo_main), ")"),
              `Pooled HR, single covariate in GSE32894 (95% CI)` = ci(hr_epv, hr_lo_epv, hr_hi_epv), `Significant, main` = yn(sig_main), `Significant, EPV rule` = yn(sig_epv))]
put("TableS4c_pooled_epv", S4c, "Table S4c. Pooled HR with the events-per-variable rule applied to GSE32894",
    "GSE32894 has 25 events; this sensitivity analysis restricts its covariates to T stage, as prespecified when events per variable < 10.")
s6 <- fread(sprintf("results/step6_summary_%s.csv", D))[level == "combo"]
base_en <- c(step6_spec = "Prespecified Step 6 baseline (main)", step6_spec_age = "Step 6 baseline + age", step2_set = "Step 2 covariate set")
S4d <- s6[order(base != "step6_spec", variant != VR, layer_role, cohort), .(Baseline = base_en[base], Scoring = variant, Layer = fifelse(layer_role == "primary", "Primary", "NMIBC transportability"),
              Cohort = coh[cohort], Combinations = n, `With increment` = n_increment, `ΔC ≥ 0.02` = n_dC_ge_002, `BH p < 0.05` = n_bh05, `Median ΔC` = f3(med_dC), `ΔC above T-effector` = n_beat_teff)]
put("TableS4d_increment_baselines", S4d, "Table S4d. Incremental value over clinical baselines under alternative baseline models",
    "Increment: ΔUno C ≥ 0.02 and likelihood-ratio BH p < 0.05. The main baseline (disease variables prespecified for Step 6) was fixed after the first output, which used the Step 2 covariate set; both are reported.")
q8 <- fread("results/step8_quality_vs_reproduction_20261008.csv")   # 2026-10-08 起品質分數改用兩位作者人工裁定（08h）
sc_en <- c(final = "Final (human adjudication, consensus)", final_user_values = "Final with rater 2's values (not prespecified)", rater1_sonnet = "Rater 1 only", rater3_codex = "Rater 3 only",
           adjudicator_CK = "Primary adjudicator only (not prespecified)", adjudicator_HH = "Secondary adjudicator only (not prespecified)", llm_adjudication = "Earlier LLM adjudication (superseded)")
S4e <- q8[order(match(scores, names(sc_en)), variant != VR), .(Scores = sc_en[scores], Scoring = variant, Outcome = fifelse(outcome == "n_reproduced", "Reproduced cohorts", "Proportion of cohorts reproduced"),
              Subset = fifelse(subset == "all", "All", "≥ 2 eligible cohorts"), n = n, `Any reproduced` = n_any_rep, `Spearman ρ` = f2(rho), p = f3(p), `Median total` = median_total)]
put("TableS4e_quality", S4e, "Table S4e. Association of reporting quality with reproducibility under alternative scores and outcomes",
    "H4 required ρ ≥ 0.35; it was not met in any version. Rater 1 scored at extraction before any results; rater 3 was blinded to other raters; the primary adjudicator did not know the reproduction results and the secondary adjudicator (rater 2) knew them. Adjudicator-specific and LLM-adjudication versions were added after the human adjudication and were not prespecified.")
scope_t <- fread(sprintf("results/signature_scope_%s.csv", D))
ds <- fread(sprintf("results/step5_drug_strata_%s.csv", D))[signature_id != DUP & independence == "independent" & signature_id %in% scope_t[tier == "complete", signature_id]]
ds[, auc_hi := pmin(auc_hi, 1)]
S4f <- ds[order(drug, -auc), .(Signature = lab(signature_id), Drug = drug, `n (responders)` = sprintf("%d (%d)", n, responders), `AUC (95% CI)` = ci(auc, auc_lo, auc_hi), `T-effector AUC` = f2(teff_auc))]
put("TableS4f_ici_drug", S4f, "Table S4f. Response AUC in GSE176307 stratified by drug",
    "Descriptive; strata are small and confidence intervals wide. Complete-coefficient signatures independent of GSE176307. Wald-type DeLong CIs; upper bounds above 1 were truncated at 1.")
uh <- fread(sprintf("results/step11_uromol_eortc_high_%s.csv", D2))
S4g <- uh[order(-uno_c_high), .(Signature = lab(signature_id), `n/events` = paste0(n, "/", events), `Uno C, EORTC high risk` = f3(uno_c_high), `Adjusted HR, EORTC high risk (lower 95%)` = paste0(f2(hr_high), " (", f2(hr_lo_high), ")"),
              `Uno C, all UROMOL` = f3(uno_c_all), `Adjusted HR, all UROMOL (lower 95%)` = paste0(f2(hr_all), " (", f2(hr_lo_all), ")"), Covariates = covariates)]
put("TableS4g_uromol_high", S4g, "Table S4g. UROMOL restricted to EORTC high-risk patients (descriptive)",
    sprintf("%d of the %d progression events in UROMOL occurred in the EORTC high-risk subgroup (n = %d). No random-gene-set null was computed for this subset.", uh$events[1], 31L, uh$n[1]))

s5s <- fread(sprintf("results/step5_summary_%s.csv", D))
S4h <- s5s[, .(Scoring = variant, Tiers = tiers, `Independent in both cohorts` = n_both_independent, `Associated in both` = n_resp_assoc_both, `Associated in any` = n_resp_assoc_any,
               `Better than T-effector in any` = n_better_teff_any, `H3 (strict reading)` = yn(H3_supported), `Independent in one cohort only` = n_one_independent, `Associated (one-cohort set)` = n_one_resp_assoc)]
put("TableS4h_ici_versions", S4h, "Table S4h. ICI analyses under alternative scoring versions and tiers",
    "'Associated': AUC lower 95% bound > 0.5. H3 (strict reading, plan Section 1): no signature associated in both cohorts and none better than T-effector; the boundary case Zhang 2022 (36421685) has a lower bound of 0.5001 in GSE176307.")
s7s <- fread(sprintf("results/step7_summary_%s.csv", D))[metric == "all_metrics" & version %in% c("main", "excl_fidelity_flagged", "center", "incl_nomogram", "fidelity_flagged_only")]
v7 <- c(main = "Main", excl_fidelity_flagged = "Excluding fidelity-flagged", fidelity_flagged_only = "Fidelity-flagged only", center = "Centring-only scoring", incl_nomogram = "Including nomogram values")
g7 <- c(A_same_cohort.train = "A: TCGA training", A_same_cohort.validation = "A: original validation cohort", B_new_cohort.train = "B: new cohort vs reported training", B_new_cohort.external_median = "B: new cohort vs reported external median")
S4i <- s7s[order(match(version, names(v7)), group, source), .(Version = v7[version], Comparison = g7[paste(group, source, sep = ".")], Pairs = n_pairs, Signatures = n_sig,
               `Median reported` = f3(med_reported), `Median re-evaluated` = f3(med_reeval), `Median difference` = f3(med_diff), `Re-evaluated lower` = sprintf("%.0f%%", 100 * prop_reeval_lower))]
put("TableS4i_reported_vs_reeval", S4i, "Table S4i. Reported versus re-evaluated performance under alternative selections",
    "Difference: reported minus re-evaluated value, same metric and time point; all metrics pooled. Per-metric results are in results/step7_summary_20260929.csv.")
ml <- fread(sprintf("results/step4b_meta_logitC_%s.csv", D))[signature_id != DUP]
S4j <- ml[order(layer, -C), .(Signature = lab(signature_id), Layer = layer, Cohorts = gsub(";", ", ", cohorts), k = k, Method = method, `Pooled Uno C (95% CI)` = ci(C, C_lo, C_hi, 3), `τ²` = signif(tau2, 2), `I²` = f2(I2))]
put("TableS4j_meta_logitC", S4j, "Table S4j. Random-effects meta-analysis of logit Uno C (secondary pooling method)",
    "REML estimate of τ² with Hartung-Knapp-Sidik-Jonkman CI when k ≥ 3; for k = 2 a fixed-effect estimate is shown without τ², and for k = 1 the single-cohort estimate. z-score scoring.")
fwrite(fread(sprintf("results/step9_supplement_%s.csv", D2)), sprintf("%s/DataS4_step9_sensitivity_%s.csv", TD, date))
readme <- data.table(file = c(rep("DataS1_step2_performance_all", 9), rep("DataS2_quality_scores", 2), rep("DataS3_core_genes", 3), "DataS4_step9_sensitivity"),
  column = c("variant", "cohort / layer / endpoint", "uno_c, uno_lo, uno_hi", "harrell_c; auc12/36/60", "hr_sd, hr_lo, hr_hi, hr_p", "covariates", "independence", "scope_claim / tier", "in_primary_layer / eligible_main",
             "q1–q7", "q*_adjudicated", "n_sig, n_risk, n_prot", "expected, p_chance, p_bh", "ratio_obs_exp", "table"),
  description = c("zscore (main) or center (centring-only) scoring", "evaluation cohort, its layer (MIBC, mixed, NMIBC) and survival endpoint (OS, DSS, CSS, PFS)",
                  "Uno C with 1,000-bootstrap 95% CI", "Harrell C; time-dependent AUC at 12, 36 and 60 months", "adjusted HR per 1 SD of score with 95% CI and p", "covariates used; 'EPV<10' marks single-covariate models",
                  "independent, validated (used for validation in the original paper) or train", "claimed scope (MIBC or all BLCA) and scoring tier (complete or approx)", "scope-consistent cell; cell used in H1/H2",
                  "reporting-quality items (1 = yes): coefficients, expression unit, prespecified cut-off, external validation, multivariable analysis, code, ICI cohort", "TRUE when the final value came from adjudication",
                  "number of signatures containing the gene and how many assign a risk or protective direction", "expected count from the starting gene pools, chance p and BH-adjusted p", "observed / expected",
                  "top10_pairs: concordance of top signatures by selection cohort; leave_cluster_out: core genes after removing related signatures; consensus_*: consensus score rank and independence"))
fwrite(readme, sprintf("%s/DataS_README_%s.csv", TD, date))

## S5 GSE87304 ------------------------------------------------------------------
g10 <- fread(sprintf("results/step10_gse87304_%s.csv", D2)); gref <- fread(sprintf("results/step10_gse87304_reference_%s.csv", D2))
g10 <- g10[signature_id != DUP]
gc <- g10[variant == "center", .(signature_id, eps_c = epsilon2, kwbh_c = kw_p_bh, rho_c = rho_cT, jtbh_c = jt_p_bh)]
g <- merge(g10[variant == VR], gc, by = "signature_id", all.x = TRUE)[order(-main, -epsilon2)]
S5 <- rbind(gref[, .(Signature = c(T_effector = "T-effector (reference)", meta_PCNA = "meta-PCNA (reference)", consensus_36 = "Consensus score (reference)")[reference], Set = "Reference",
                     `Kruskal-Wallis p` = signif(kw_p, 2), `BH p (subtype)` = "", `ε²` = f3(epsilon2), Highest = highest_subtype, Lowest = lowest_subtype,
                     `ρ with cT` = f2(rho_cT), `Jonckheere p` = signif(jt_p, 2), `BH p (cT)` = "", `ρ with T-effector` = f2(rho_teff))],
            g[, .(Signature = lab(signature_id), Set = fifelse(main, "Main (complete, deduplicated)", "Approximate (no BH)"),
                  `Kruskal-Wallis p` = signif(kw_p, 2), `BH p (subtype)` = signif(kw_p_bh, 2), `ε²` = f3(epsilon2), Highest = highest_subtype, Lowest = lowest_subtype,
                  `ρ with cT` = f2(rho_cT), `Jonckheere p` = signif(jt_p, 2), `BH p (cT)` = signif(jt_p_bh, 2), `ρ with T-effector` = f2(rho_teff),
                  `ε², centring-only` = f3(eps_c), `BH p (subtype), centring-only` = signif(kwbh_c, 2), `ρ with cT, centring-only` = f2(rho_c), `BH p (cT), centring-only` = signif(jtbh_c, 2))], fill = TRUE)
S5[is.na(Signature), Signature := ""]
put("TableS5_gse87304", S5, "Table S5. Signature scores by molecular subtype and clinical T stage in GSE87304 (exploratory)",
    "GSE87304 (n = 305 MIBC, pre-chemotherapy TURBT, Affymetrix exon array) has no public survival data. Subtypes: GSC classes (Luminal 118, Infiltrated Luminal 44, Basal 84, Claudin Low 59). cT2 142, cT3 109, cT4 49. Jonckheere p is asymptotic. BH within the main set.")

## S6 原文不一致 ----------------------------------------------------------------
inc <- fread("signatures/original_paper_inconsistencies_en_20261003.csv", encoding = "UTF-8")
S6 <- inc[, .(Signature = sapply(strsplit(signature_id, " / "), function(x) paste(lab(x), collapse = " / ")), Category = category, Description = description, `Identified during` = source)]
put("TableS6_inconsistencies", S6, "Table S6. Internal inconsistencies noted in the original papers (descriptive)",
    "Recorded during extraction and adjudication. Listed to document reporting issues; an entry does not imply that the paper's conclusions are wrong, and no cause is inferred.")

## 資料表（只輸出 CSV）---------------------------------------------------------------
fwrite(perf, sprintf("%s/DataS1_step2_performance_all_%s.csv", TD, date))
fwrite(fread("signatures/quality_scores_final_20261008.csv"), sprintf("%s/DataS2_quality_scores_%s.csv", TD, date))
fwrite(fread(sprintf("results/step9_core_genes_%s.csv", D2)), sprintf("%s/DataS3_core_genes_%s.csv", TD, date))

## Figure S1 z-score vs center ------------------------------------------------------
pw[, cohort_l := factor(coh[cohort], coh)]
pS1 <- ggplot(pw, aes(zscore, center)) + geom_abline(linetype = 2, colour = "grey50", linewidth = 0.3) +
  geom_abline(intercept = c(-0.03, 0.03), linetype = 3, colour = "grey60", linewidth = 0.3) +
  geom_point(aes(colour = abs(diff) > 0.03), size = 1.8, alpha = 0.7) + facet_wrap(~cohort_l, nrow = 1) + coord_equal() +
  scale_colour_manual(values = c(`FALSE` = "#6BAED6", `TRUE` = "#B2182B"), labels = c("|difference| ≤ 0.03", "|difference| > 0.03"), name = NULL) +
  labs(x = "Uno C, z-score scoring (main)", y = "Uno C, centring-only scoring") + th + theme(legend.position = "bottom")
save2(pS1, "FigureS1_standardisation", 180, 58)

## Figure S2 穩健性 ---------------------------------------------------------------
v11[, ver := factor(v_en[version], rev(v_en[version]))]
d2 <- melt(v11[, .(ver, `Reproduced (H1)` = prop_reproduced, `Above null in all cohorts (H2)` = prop_beat_null_all)], id.vars = "ver")
pS2a <- ggplot(d2, aes(value, ver, colour = variable)) + geom_vline(xintercept = 0.5, linetype = 2, colour = "#B2182B", linewidth = 0.3) +
  geom_point(size = PS, position = position_dodge(width = 0.5)) + scale_x_continuous(labels = scales::percent, limits = c(0, 0.6)) +
  scale_colour_manual(values = c("#08306B", "#6BAED6"), name = NULL) + labs(x = "Proportion of judged signatures", y = NULL) + th +
  guides(colour = guide_legend(nrow = 2)) + theme(legend.position = "bottom", axis.text.y = element_text(size = 6))
sv <- fread(sprintf("results/step11_signature_by_version_%s.csv", D2))
keep <- sv[all_rep == TRUE | all_beat == TRUE, unique(signature_id)]
sv <- sv[signature_id %in% keep][, st := factor(fcase(all_rep, "Reproduced", all_beat, "Above null only", default = "Neither"), c("Reproduced", "Above null only", "Neither"))]
sv[, ver := factor(v_en[version], rev(v_en))]
sv[, sig := factor(lab(signature_id), lab(names(sort(tapply(sv$all_rep * 2 + sv$all_beat, sv$signature_id, sum), decreasing = TRUE))))]
pS2b <- ggplot(sv, aes(sig, ver, fill = st)) + geom_tile(colour = "white") + scale_fill_manual(values = c(Reproduced = "#B2182B", `Above null only` = "#F4A582", Neither = "#DEEBF7"), name = NULL) +
  guides(fill = guide_legend(nrow = 2)) + labs(x = NULL, y = NULL) + th + theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 6), axis.text.y = element_blank(), axis.ticks.y = element_blank(), legend.position = "bottom", panel.grid = element_blank())
pS2 <- (pS2a | pS2b) + plot_layout(widths = c(1, 1.1)) + TAG
save2(pS2, "FigureS2_robustness", 180, 110)

## Figure S3 GSE87304 -------------------------------------------------------------
gm <- g10[variant == VR & main == TRUE][order(epsilon2)]
gm[, sig := factor(lab(signature_id), lab(signature_id))][, sigsub := kw_p_bh < 0.05]
pS3a <- ggplot(gm, aes(epsilon2, sig, fill = highest_subtype, alpha = sigsub)) + geom_col(width = 0.7) +
  geom_vline(xintercept = gref[reference == "T_effector", epsilon2], linetype = 2, colour = "grey30", linewidth = 0.3) +
  scale_alpha_manual(values = c(`TRUE` = 1, `FALSE` = 0.35), labels = c(`TRUE` = "BH p < 0.05", `FALSE` = "BH p ≥ 0.05"), name = NULL) +
  scale_fill_manual(values = c(`Claudin Low` = "#B2182B", Basal = "#F4A582", `Infiltrated Luminal` = "#92C5DE", Luminal = "#2166AC"), name = "Highest subtype") +
  labs(x = "ε² across molecular subtypes (dashed: T-effector)", y = NULL) + th + theme(axis.text.y = element_text(size = 5), legend.position = "bottom", legend.box = "vertical")
pS3b <- ggplot(gm, aes(rho_cT, rho_teff, colour = jt_p_bh < 0.05)) + geom_hline(yintercept = 0, colour = "grey70", linewidth = 0.3) + geom_vline(xintercept = 0, colour = "grey70", linewidth = 0.3) +
  geom_point(size = PS) + scale_colour_manual(values = c(`FALSE` = "#6BAED6", `TRUE` = "#B2182B"), labels = c("cT trend BH p ≥ 0.05", "cT trend BH p < 0.05"), name = NULL) +
  labs(x = "Spearman ρ with clinical T stage", y = "Spearman ρ with T-effector") + th + theme(legend.position = "bottom")
pS3 <- (pS3a | pS3b) + plot_layout(widths = c(1.2, 1)) + TAG
save2(pS3, "FigureS3_GSE87304", 180, 150)

## Figure S4 百分位排名（隨機組校準）---------------------------------------------------
pk <- s3[variant == VR & primary_null == TRUE & independence == "independent" & tier == "complete" & signature_id != DUP & cohort %in% names(coh)]
pk[, cohort_l := factor(coh[cohort], coh)]
pk[, cell := factor(fifelse(eligible_main, "Scope-consistent (main analysis)", "Other independent (incl. UROMOL)"), c("Scope-consistent (main analysis)", "Other independent (incl. UROMOL)"))]
pS4 <- ggplot(pk, aes(pct_rank, fill = cell)) + geom_histogram(breaks = seq(0, 1, 0.1), colour = "white") + scale_fill_manual(values = c("#2166AC", "#9ECAE1"), name = NULL) +
  geom_hline(aes(yintercept = n / 10), data = pk[, .N, by = cohort_l][, n := N], linetype = 2, colour = "#B2182B", linewidth = 0.3) +
  facet_wrap(~cohort_l, nrow = 1, scales = "free_y") + scale_x_continuous(breaks = c(0, 0.5, 1)) +
  labs(x = "Percentile rank of observed Uno C within its primary null distribution", y = "Cells (dashed: expected if no signal)") + th + theme(legend.position = "bottom")
save2(pS4, "FigureS4_null_percentile", 180, 68)

## Figure S5 增量 vs 隨機組 ------------------------------------------------------------
n6 <- fread(sprintf("results/step6b_increment_null_combo_%s.csv", D))[signature_id != DUP]
n6[, cohort_l := factor(coh[cohort], coh)]
pS5 <- ggplot(n6, aes(null_dC_p95, obs_dC, colour = increment)) + geom_abline(linetype = 2, colour = "grey50", linewidth = 0.3) + geom_hline(yintercept = 0.02, linetype = 3, colour = "grey50", linewidth = 0.3) +
  geom_point(size = PS, alpha = 0.8) + facet_wrap(~cohort_l, nrow = 1, scales = "free_x") + scale_x_continuous(breaks = scales::breaks_pretty(n = 3)) +
  scale_colour_manual(values = c(`FALSE` = "#6BAED6", `TRUE` = "#B2182B"), labels = c("No increment", "Increment (ΔC ≥ 0.02, BH p < 0.05)"), name = NULL) +
  labs(x = "95th percentile of ΔC for random gene sets", y = "Observed ΔUno C over clinical baseline") + th + theme(legend.position = "bottom")
save2(pS5, "FigureS5_increment_null", 180, 70)

## Word ---------------------------------------------------------------------------
ft <- function(x) { fs <- if (nrow(x$d) > 60 || ncol(x$d) > 12) 6 else 7
  flextable(x$d) |> font(fontname = "Arial", part = "all") |> fontsize(size = fs, part = "all") |> bold(part = "header") |> padding(padding = 1, part = "all") |>
    theme_booktabs() |> autofit() |> fontsize(size = fs, part = "all") |> add_header_lines(x$title) |> add_footer_lines(x$note) |> fontsize(size = fs - 0.5, part = "footer") }
land <- prop_section(page_size = page_size(orient = "landscape"), type = "nextPage")
doc <- body_set_default_section(read_docx(), prop_section(page_size = page_size(orient = "landscape")))
for (k in names(TAB)) { doc <- body_add_flextable(doc, ft(TAB[[k]])); if (k != tail(names(TAB), 1)) doc <- body_add_break(doc) }
tmpd <- tempfile(fileext = ".docx"); print(doc, target = tmpd)   # officer 直接寫中文路徑會截斷 zip
stopifnot(file.copy(tmpd, sprintf("results/tables/Supplementary_Tables_%s.docx", date), overwrite = TRUE))
for (k in names(TAB)) cat(k, nrow(TAB[[k]]$d), "rows\n")

## 投稿版：依稿件首次引用順序重新編號（Table S1 為英文偏離紀錄），輸出到 CSBJ投稿/supplementary/
SUB <- "CSBJ投稿/supplementary"; dir.create(file.path(SUB, "tables"), FALSE, TRUE); dir.create(file.path(SUB, "figures"), FALSE, TRUE)
dev <- fread(file.path(SUB, "deviation_log_en_20261004.csv"), encoding = "UTF-8", colClasses = "character")
setnames(dev, c("No.", "Date", "Stage", "Change", "Reason", "Commit"))
TAB2 <- c(list(DEV = list(d = dev, title = "Table S1. Protocol changes and post hoc decisions (deviation log, translated from the original Chinese record)",
                          note = "Dates are when each change was recorded. 'Internal review item EX-###' refers to items of an internal methodological review of the protocol. Commit identifiers refer to the original development repository.")), TAB)
coh <- fread("results/tables/supplement/TableS_cohorts_20261004.csv", encoding = "UTF-8", colClasses = "character")
TAB2$COH <- list(d = coh, title = "Table S2. Characteristics of the cohorts",
                 note = "Setting, design, enrolment period, eligibility, specimen and treatment are taken from the original publications and repository records; 'not reported' indicates that the information was not stated there. Survival cohorts: analysis samples with positive follow-up time and known event status. Median follow-up by the reverse Kaplan-Meier method. T category: Ta, T1, T2 or higher; stage: AJCC stage. Missing values: number of patients with missing data for each variable used.")
neworder <- c(DEV = "S1", COH = "S2", TableS1_fidelity = "S3", TableS2_reverse = "S4", TableS4b_grid = "S5", TableS4c_pooled_epv = "S6", TableS4j_meta_logitC = "S7",
              TableS4h_ici_versions = "S8", TableS4f_ici_drug = "S9", TableS4d_increment_baselines = "S10", TableS4i_reported_vs_reeval = "S11",
              TableS4e_quality = "S12", TableS6_inconsistencies = "S13", TableS5_gse87304 = "S14", TableS4a_robustness = "S15",
              TableS3_standardization = "S16", TableS4g_uromol_high = "S17")
stopifnot(setequal(names(neworder), names(TAB2)))
ks <- names(neworder)[order(as.integer(sub("S", "", neworder)))]
doc2 <- body_set_default_section(read_docx(), prop_section(page_size = page_size(orient = "landscape")))
for (k in ks) { x <- TAB2[[k]]; x$title <- sub("^Table S[0-9]+[a-j]?\\.", paste0("Table ", neworder[[k]], "."), x$title)
  fwrite(x$d, sprintf("%s/tables/Table%s_%s.csv", SUB, neworder[[k]], date))
  doc2 <- body_add_flextable(doc2, ft(x)); if (k != tail(ks, 1)) doc2 <- body_add_break(doc2) }
tmpd2 <- tempfile(fileext = ".docx"); print(doc2, target = tmpd2)
stopifnot(file.copy(tmpd2, sprintf("%s/Supplementary_Tables_CSBJ_%s.docx", SUB, date), overwrite = TRUE))
figmap <- c(FigureS4_null_percentile = "S1", FigureS5_increment_null = "S2", FigureS3_GSE87304 = "S3", FigureS2_robustness = "S4", FigureS1_standardisation = "S5")
for (f in names(figmap)) for (ext in c("pdf", "png"))
  file.copy(sprintf("%s/%s_%s.%s", FD, f, date, ext), sprintf("%s/figures/Figure%s_%s_%s.%s", SUB, figmap[[f]], sub("^FigureS[0-9]_", "", f), date, ext), overwrite = TRUE)
cat("submission supplement written:", length(ks), "tables,", length(figmap), "figures\n")
cat("S3 |diff|>0.03:", sum(abs(pw$diff) > 0.03, na.rm = TRUE), "of", nind, "; S2 rows:", nrow(S2), "; fidelity flagged:", sum(fz$fidelity_flag), "\n")
