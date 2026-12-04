# 11b_robustness.R — Step 11 敏感度彙整與穩健判準（設計 v2.1 Step 11）
# 每個敏感度版本一次只改一個因素（相對主分析：z-score、Uno C ≥ 0.60、校正 HR 下限 > 1、優於主要空分布第 95 百分位、
#   範圍一致且 independent、完整係數、去重複 Tang 2020），重新判定每個 signature：
#   H1 指標 = 在所有合格世代都「重現」的比例（< 50% 為 H1 成立）；
#   H2 指標 = 在所有合格世代 Uno C（或該版本指標）都高於空分布第 95 百分位的比例（< 50% 為 H2 成立）。
# 穩健判準（預先規定）：H1、H2 各自在 ≥ 80% 的版本下方向不變才稱穩健；全部版本皆報告。
# 版本：門檻 0.55、0.65；空分布 N1、N3（N3 不適用者沿用主要空分布）；第 97.5 百分位；meta-PCNA 殘差化；世代全納入（不排除 train/validated）；
#   缺失門檻 10%（移除缺失 > 10% 的組合）、30%（加入 20% 到 30% 重新計分的組合）；含近似計分層；center 版；GSE13507 改用 OS；
#   排除 Step 2a 忠實度標記者；Harrell C 取代 Uno C；另加已登記的「重複 signature 當 2 個」「排除圖上讀值」。
#   UROMOL 只取 EORTC 高風險（NMIBC 可轉用性層）與 GSE176307 藥物分層（Step 5）不屬 H1、H2 的分母，不納入判準，另述。
# 用法：Rscript 11b_robustness.R <date>
# 輸出：results/step11_versions_<date>.csv、step11_signature_by_version_<date>.csv
set.seed(2026)
suppressPackageStartupMessages(library(data.table))
setwd("C:/專案/PDL1_manuscript/路線C_benchmark_20260919")
args <- commandArgs(trailingOnly = TRUE); date <- if (length(args)) args[1] else "20261003"
D3 <- "20260929"; DUP <- "Jiang_2020_32884943"
perf <- fread(sprintf("results/step2_performance_%s.csv", D3))
s3 <- fread(sprintf("results/step3_null_summary_%s.csv", D3)); s3m <- fread(sprintf("results/step3_null_summary_%s_metapcna.csv", D3))
rg <- fread(sprintf("results/step11_regen_%s.csv", date))
fid <- fread(sprintf("results/fidelity_check_%s.csv", D3))[variant == "zscore"]
idx <- fread("signatures/signature_index.csv")
slog <- fread(sprintf("results/scoring_log_%s.csv", D3))
flagged <- fid[fidelity_flag == TRUE, unique(signature_id)]
figread <- idx[extraction_status == "partial_figure_read", signature_id]

base_rows <- function(vr = "zscore", tiers = "complete", indep_only = TRUE, dup = "merge") {
  d <- perf[variant == vr & in_primary_layer == TRUE & tier %in% tiers]
  if (indep_only) d <- d[independence == "independent"]
  if (dup == "merge") d <- d[signature_id != DUP]
  prim <- s3[variant == vr & primary_null == TRUE, .(signature_id, cohort, p95, p975, p05)]
  merge(d[, .(signature_id, cohort, uno_c, harrell_c, hr_sd, hr_lo)], prim, by = c("signature_id", "cohort"))
}
judge <- function(d, thr = 0.60, metric = "uno_c", ref = "p95") {
  d <- copy(d); d[, m := get(metric)][, r := get(ref)]
  d[, c1 := m >= thr][, c2 := !is.na(hr_lo) & hr_sd > 1 & hr_lo > 1][, c3 := m > r][, rep := c1 & c2 & c3]
  sg <- d[, .(n_coh = .N, n_rep = sum(rep), all_rep = all(rep), all_beat = all(c3)), by = signature_id]
  list(combo = d, sig = sg)
}
V <- list()
add <- function(name, factor, d, ...) { j <- judge(d, ...); s <- j$sig
  V[[name]] <<- list(row = data.table(version = name, factor = factor, n_sig = nrow(s), n_combo = nrow(j$combo), n_reproduced = sum(s$all_rep), prop_reproduced = mean(s$all_rep),
      n_beat_null_all = sum(s$all_beat), prop_beat_null_all = mean(s$all_beat), reproduced = paste(sort(s[all_rep == TRUE, signature_id]), collapse = ";")), sig = cbind(version = name, s)) }

B <- base_rows()
add("main", "主分析", B)
add("thr_0.55", "門檻 0.55", B, thr = 0.55)
add("thr_0.65", "門檻 0.65", B, thr = 0.65)
add("p97.5", "第 97.5 百分位", B, ref = "p975")
for (nl in c("N1", "N3")) {
  alt <- s3[variant == "zscore" & null == nl, .(signature_id, cohort, p95_alt = p95)]
  d <- merge(B, alt, by = c("signature_id", "cohort"), all.x = TRUE); d[!is.na(p95_alt), p95 := p95_alt]; d[, p95_alt := NULL]
  add(paste0("null_", nl), paste0("空分布 ", nl, if (nl == "N3") "（不適用者沿用主要）" else ""), d) }
pm <- s3m[variant == "zscore" & primary_null == TRUE, .(signature_id, cohort, uno_pc = obs_uno_c, p95_pc = p95)]
hrp <- rg[type == "metapcna_hr", .(signature_id, cohort, hr_pc = hr_sd, hrlo_pc = hr_lo)]
d <- merge(merge(B, pm, by = c("signature_id", "cohort")), hrp, by = c("signature_id", "cohort"))
d[, `:=`(uno_c = uno_pc, p95 = p95_pc, hr_sd = hr_pc, hr_lo = hrlo_pc)]; add("metapcna", "meta-PCNA 殘差化", d)
add("all_cohorts", "世代全納入（含原文用過者）", base_rows(indep_only = FALSE))
fm <- slog[, .(signature_id, src = cohort, frac_missing)]
d <- copy(B)[, src := sub("_all$", "", cohort)]; d <- merge(d, fm, by = c("signature_id", "src")); add("missing_10", "缺失門檻 10%", d[frac_missing <= 0.10])
m30 <- rg[type == "miss30" & independence == "independent", .(signature_id, cohort, uno_c, harrell_c, hr_sd, hr_lo, p95 = null_p95, p975 = null_p975, p05 = null_p05, scope_claim)]
m30 <- m30[(scope_claim == "MIBC" & cohort %in% c("GSE31684", "GSE48075")) | scope_claim == "all_BLCA"][, scope_claim := NULL]
add("missing_30", "缺失門檻 30%", rbind(B, m30[signature_id %in% B$signature_id | TRUE], fill = TRUE))
add("incl_approx", "含近似計分層", base_rows(tiers = c("complete", "approx")))
add("center", "center 計分版", base_rows(vr = "center"))
os <- rg[type == "os13507", .(signature_id, cohort = "GSE13507_all", uno_os = uno_c, hr_os = hr_sd, hrlo_os = hr_lo, p95_os = null_p95)]
d <- merge(B, os, by = c("signature_id", "cohort"), all.x = TRUE)
d[cohort == "GSE13507_all", `:=`(uno_c = uno_os, hr_sd = hr_os, hr_lo = hrlo_os, p95 = p95_os)]; add("gse13507_os", "GSE13507 改用 OS", d)
add("excl_flagged", "排除忠實度標記者", B[!signature_id %in% flagged])
hp <- rg[type == "harrell", .(signature_id, cohort, p95_h = null_p95)]
d <- merge(B, hp, by = c("signature_id", "cohort")); d[, p95 := p95_h]; add("harrell", "Harrell C 取代 Uno C", d, metric = "harrell_c")
add("dup_keep", "重複 signature 當 2 個", base_rows(dup = "keep"))
add("excl_figread", "排除圖上讀值", B[!signature_id %in% figread])

tab <- rbindlist(lapply(V, `[[`, "row")); sig <- rbindlist(lapply(V, `[[`, "sig"))
tab[, `:=`(H1_holds = prop_reproduced < 0.5, H2_holds = prop_beat_null_all < 0.5)]
sens <- tab[version != "main"]
verdict <- data.table(n_versions = nrow(sens), H1_holds = sum(sens$H1_holds), H2_holds = sum(sens$H2_holds),
                      H1_robust = mean(sens$H1_holds) >= 0.8, H2_robust = mean(sens$H2_holds) >= 0.8)
rep_freq <- sig[all_rep == TRUE, .(n_versions_reproduced = .N), by = signature_id][order(-n_versions_reproduced)]
fwrite(tab, sprintf("results/step11_versions_%s.csv", date)); fwrite(sig, sprintf("results/step11_signature_by_version_%s.csv", date))
options(width = 220)
print(tab[, .(version, factor, n_sig, n_combo, n_reproduced, prop = round(prop_reproduced, 3), n_beat = n_beat_null_all, prop_beat = round(prop_beat_null_all, 3), H1_holds, H2_holds, reproduced)])
cat("\n=== verdict (sensitivity versions only) ===\n"); print(verdict)
cat("\n=== how often each signature is 'reproduced' across", nrow(tab), "versions (incl. main) ===\n"); print(rep_freq)
cat("\nflagged:", length(flagged), "| figure-read:", length(intersect(figread, B$signature_id)), "\n")
