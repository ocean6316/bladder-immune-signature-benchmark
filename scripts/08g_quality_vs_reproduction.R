# 08g_quality_vs_reproduction.R — Step 8 報告品質與重現（設計 v2.1 Step 8）
# 母體：完整係數層、去重複、至少一個範圍一致獨立世代（Step 4 可判定的 51 個）。
# 結局：重現世代數（Step 4 主版 z-score，0 到該 signature 合格世代數）。
# 品質：最終分數（signatures/quality_scores_final_20261008.csv，三位評分者加兩位作者人工裁定的共識，08h；改投 NC 前為 20261003 的 Claude 裁定版）；q1 不進相關分析，只描述。
# 主：品質總分（q2–q7）與重現世代數的 Spearman rho（H4：rho ≥ 0.35 且顯著）。
# 次：q2–q7 各項與重現世代數的 Spearman（點雙列），BH（family = 六項）。
# 探索：Firth logistic，結局 = 至少一個合格世代重現，共變項為品質總分加預先指定的發表年、基因數、訓練樣本數（至多三個）。
# 敏感度：評分者 1（Sonnet，抽取時、早於任何結果）分數；評分者 3（Codex，盲性）分數；結局改為重現比例（重現世代數 / 合格世代數）；
#   只看 ≥ 2 個合格世代者；center 版重現世代數。裁定者知道重現結果，故以評分者 1 與 3 的版本檢查裁定是否影響結論。
#   2026-10-08 加（非預先規定，已登記偏離）：各裁定者自己的判定（adjudicator_CK、adjudicator_HH）與原 Claude 裁定版（llm_adjudication）。
# 用法：Rscript 08g_quality_vs_reproduction.R <date>
# 輸出：results/step8_quality_vs_reproduction_<date>.csv、step8_quality_items_<date>.csv、step8_firth_<date>.csv、step8_quality_descriptive_<date>.csv
set.seed(2026)
suppressPackageStartupMessages({ library(data.table); library(logistf) })
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261008"   # 2026-10-08 起輸入為人工裁定版，預設不再覆寫 20261003 的 Claude 裁定版輸出
DUP_DROP <- "Jiang_2020_32884943"
items <- paste0("q", 1:7); items6 <- paste0("q", 2:7)

fin <- fread("signatures/quality_scores_final_20261008.csv", colClasses = list(character = "pmid"))
fin_ck <- fread("signatures/quality_scores_adjudicator_CK_20261008.csv", colClasses = list(character = "pmid"))
fin_hh <- fread("signatures/quality_scores_adjudicator_HH_20261008.csv", colClasses = list(character = "pmid"))
fin_llm <- fread("signatures/quality_scores_final_20261003.csv", colClasses = list(character = "pmid"))
cdx <- fread("signatures/quality_rating_codex_20260929.csv", colClasses = list(character = "pmid"))
idx <- fread("signatures/signature_index.csv", colClasses = list(character = "pmid"))
r1 <- idx[, .(pmid, signature_id, q1 = as.integer(q1_coef_public), q2 = as.integer(q2_expr_unit), q3 = as.integer(q3_cutoff_prespecified),
              q4 = as.integer(q4_external_validation), q5 = as.integer(q5_multivariable), q6 = as.integer(q6_code_public), q7 = as.integer(q7_ici_tested))]
sc <- fread("results/step4_signature_calls_20260929.csv")

## 共變項：發表年、基因數、訓練樣本數（自 training_cohort 文字解析：優先 training ... n=，否則第一個 n=）
num_after <- function(s, pat) { m <- regmatches(s, regexpr(pat, s, perl = TRUE)); if (!length(m)) NA_real_ else as.numeric(gsub("[^0-9]", "", sub(".*n\\s*[=~≈]\\s*", "", m))) }
idx[, train_n := mapply(function(s) { a <- num_after(s, "train[a-z ]*\\(?[^()]*?n\\s*[=~≈]\\s*[0-9]+"); if (is.na(a)) num_after(s, "n\\s*[=~≈]\\s*[0-9]+") else a }, training_cohort)]
idx[, n_genes_num := as.numeric(sub("^([0-9]+).*", "\\1", n_genes))]
cov <- idx[, .(signature_id, year = as.numeric(year), n_genes = n_genes_num, train_n)]

build <- function(scores, vr = "zscore") {
  d <- merge(sc[variant == vr & signature_id != DUP_DROP, .(signature_id, n_cohorts, n_reproduced, status)], scores, by = "signature_id")
  d[, total := rowSums(.SD), .SDcols = items6][, prop_rep := n_reproduced / n_cohorts][, any_rep := as.integer(n_reproduced >= 1)]
  merge(d, cov, by = "signature_id")
}
sp <- function(x, y) { ct <- suppressWarnings(cor.test(x, y, method = "spearman", exact = FALSE)); c(rho = unname(ct$estimate), p = ct$p.value) }

usr <- fread("signatures/quality_rating_user_responses_20261001.csv", colClasses = list(character = "pmid"))
fin_user <- copy(fin)   # 敏感度：使用者評過的 12 篇中，裁定與使用者不同者改用使用者的分數（非預先指定）
for (i in seq_len(nrow(usr))) for (q in items) fin_user[pmid == usr$pmid[i], (q) := usr[[q]][i]]
versions <- list(final = fin[, c("signature_id", items), with = FALSE], final_user_values = fin_user[, c("signature_id", items), with = FALSE], rater1_sonnet = r1[, c("signature_id", items), with = FALSE],
                 rater3_codex = merge(cdx, idx[, .(pmid, signature_id)], by = "pmid")[, c("signature_id", items), with = FALSE],
                 adjudicator_CK = fin_ck[, c("signature_id", items), with = FALSE], adjudicator_HH = fin_hh[, c("signature_id", items), with = FALSE],
                 llm_adjudication = fin_llm[, c("signature_id", items), with = FALSE])
main <- list(); itm <- list()
for (vn in names(versions)) for (variant in c("zscore", "center")) {
  d <- build(versions[[vn]], variant)
  for (oc in c("n_reproduced", "prop_rep")) for (sub in c("all", "ge2_cohorts")) {
    dd <- if (sub == "all") d else d[n_cohorts >= 2]
    s <- sp(dd$total, dd[[oc]])
    main[[length(main) + 1]] <- data.table(scores = vn, variant = variant, outcome = oc, subset = sub, n = nrow(dd), n_any_rep = sum(dd$any_rep),
                                           rho = s[["rho"]], p = s[["p"]], H4_rho_ge_035 = s[["rho"]] >= 0.35, median_total = median(dd$total))
    if (oc == "n_reproduced" && sub == "all") {
      it <- rbindlist(lapply(items6, function(q) { s <- sp(dd[[q]], dd[[oc]])
        data.table(scores = vn, variant = variant, item = q, n_yes = sum(dd[[q]]), rho = s[["rho"]], p = s[["p"]],
                   mean_rep_yes = mean(dd[get(q) == 1, n_reproduced]), mean_rep_no = mean(dd[get(q) == 0, n_reproduced])) }))
      it[, p_bh := p.adjust(p, "BH")]; itm[[length(itm) + 1]] <- it
    }
  }
}
main <- rbindlist(main); itm <- rbindlist(itm)
fwrite(main, sprintf("results/step8_quality_vs_reproduction_%s.csv", date))
fwrite(itm, sprintf("results/step8_quality_items_%s.csv", date))

## 探索：Firth logistic（最終分數、z-score）
d <- build(versions$final, "zscore")
fm <- tryCatch(logistf(any_rep ~ total + year + n_genes + train_n, data = d[complete.cases(d[, .(total, year, n_genes, train_n)])]), error = function(e) NULL)
fr <- if (is.null(fm)) data.table(term = "fit_failed") else data.table(term = names(coef(fm)), or = exp(coef(fm)), lo = exp(fm$ci.lower), hi = exp(fm$ci.upper), p = fm$prob, n = fm$n, events = sum(fm$y))
fwrite(fr, sprintf("results/step8_firth_%s.csv", date))

## 描述：各項比例（最終分數，51 個；q1 只描述）
desc <- rbindlist(lapply(items, function(q) data.table(item = q, n = nrow(d), n_yes = sum(d[[q]]), prop_yes = mean(d[[q]]))))
desc <- rbind(desc, data.table(item = "total_q2_q7", n = nrow(d), n_yes = NA, prop_yes = NA), fill = TRUE)
desc[item == "total_q2_q7", `:=`(median = median(d$total), q1 = quantile(d$total, .25), q3 = quantile(d$total, .75))]
fwrite(desc, sprintf("results/step8_quality_descriptive_%s.csv", date))

## 非預先指定：結構性相關與檢定力模擬
cat("\n=== structural: eligible cohort count vs quality ===\n")
print(c(rho_q4_ncohorts = cor(d$q4, d$n_cohorts, method = "spearman"), rho_total_ncohorts = cor(d$total, d$n_cohorts, method = "spearman"),
        mean_ncoh_q4_1 = mean(d[q4 == 1, n_cohorts]), mean_ncoh_q4_0 = mean(d[q4 == 0, n_cohorts])))
sim_power <- function(beta, nsim = 2000) {
  tz <- as.numeric(scale(d$total)); target <- sum(d$n_reproduced) / sum(d$n_cohorts)
  a <- uniroot(function(a) mean(plogis(a + beta * tz) * d$n_cohorts) / mean(d$n_cohorts) - target, c(-20, 10))$root
  res <- replicate(nsim, { y <- rbinom(nrow(d), d$n_cohorts, plogis(a + beta * tz))
    if (sd(y) == 0) return(c(0, 1)); ct <- suppressWarnings(cor.test(d$total, y, method = "spearman", exact = FALSE)); c(ct$estimate, ct$p.value) })
  c(beta_per_SD = beta, or_per_SD = exp(beta), mean_rho = mean(res[1, ]), power_rho_ge_035_and_p05 = mean(res[1, ] >= 0.35 & res[2, ] < 0.05), power_p05 = mean(res[2, ] < 0.05))
}
pw <- rbindlist(lapply(c(0.5, 1, 1.5, 2), function(b) as.data.table(as.list(sim_power(b)))))
fwrite(pw, sprintf("results/step8_power_sim_%s.csv", date))
cat("\n=== post hoc power simulation (per-cohort reproduction probability logistic in standardized total; observed reproduction rate kept) ===\n"); print(pw, digits = 3)

options(width = 200)
cat("\n=== distribution: total score vs n_reproduced (final, zscore) ===\n"); print(table(total = d$total, n_reproduced = d$n_reproduced))
cat("\n=== main ===\n"); print(main, digits = 3)
cat("\n=== items ===\n"); print(itm[variant == "zscore"], digits = 3)
cat("\n=== Firth (exploratory) ===\n"); print(fr, digits = 3)
cat("\n=== descriptive ===\n"); print(desc, digits = 3)
cat("\ntrain_n parsed:", sum(!is.na(d$train_n)), "of", nrow(d), "| median", median(d$train_n, na.rm = TRUE), "\n")
