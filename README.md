# Multi-cohort re-evaluation of immune-related prognostic gene signatures in bladder cancer

Code, extracted signature data, protocol, deviation log and results for a multi-cohort re-evaluation of published immune-related prognostic gene signatures in bladder cancer.

**Status: manuscript under peer review. Please do not cite before publication.**

## What this study does
64 published immune-related prognostic gene signatures for bladder cancer (TCGA-trained, 2018–2026) were re-scored with the genes and coefficients reported in each paper and evaluated in scope-consistent independent cohorts (GSE31684, GSE48075, GSE32894, GSE13507), a transportability cohort (UROMOL), ICI-treated cohorts (IMvigor210, GSE176307) and an exploratory cohort (GSE87304), against random gene-set nulls, clinical baselines and the T-effector signature.

## Repository layout
| Path | Content |
|---|---|
| `protocol/` | Analysis protocol v2.1 with the deviation log (Section 10, in Chinese) and the technical pipeline document |
| `literature/` | Screening tables (abstracts removed), screening methodology, PRISMA counts |
| `signatures/` | One CSV per paper with genes and coefficients; `signature_index.csv`; cohort-independence flags; reporting-quality ratings, adjudication record and blinded evidence; blinded second extraction (`second_extraction/`) |
| `scripts/` | All analysis scripts, run in numerical order (see below) |
| `results/` | Result tables (CSV), step-by-step reports (in Chinese), figures (`figures/`) and tables (`tables/`) |
| `data/reference/` | ImmPort gene lists and the meta-PCNA gene list |
| `ai_disclosure/` | AI tools and versions, the record of interactive sessions and the full prompts used: original language (`Supplementary_Methods_S1_AI_use_20261003.md`, `ai_prompts/`) and English translation (`AI_sessions_and_prompts_EN_v1_20261123.md`) |
| `component_protocol/` | Post hoc component protocol: frozen protocol and execution log (in Chinese), scripts and bladder-cancer result tables (see its README) |

## Reproducing the analysis
- R 4.6.0 (survival, timeROC, pROC, GSVA, metafor, logistf, clinfun, DESeq2, data.table, ggplot2, ComplexHeatmap) and Python 3; seed 2026.
- Expression and clinical data are public: TCGA-BLCA (UCSC Xena GDC hub, TCGA-CDR), GEO (GSE13507, GSE31684, GSE32894, GSE48075, GSE176307, GSE87304), ArrayExpress E-MTAB-4321 (UROMOL) and the IMvigor210CoreBiologies R package. Download them to `data/raw/` and build the normalised cohort object with `scripts/00_prepare_data_from_routeB.R`, the DESeq2 VST step in `scripts/upstream_routeB/vst_excerpt_from_routeB_02_build_signature.R` and `scripts/00c_prepare_new_cohorts.R` (`data/processed/cohorts_norm_v3.rds`). `data/processed/gene_universe.csv` (genes measurable in each cohort; required by `03_random_null.R`) is included and can be regenerated with `scripts/00e_gene_universe.R`. `results/signature_scope_20260929.csv` (claimed scope and coefficient tier of each signature) was curated from the extraction index (claimed scope from the training cohort, title and abstract, as specified in the protocol) and is an input, not an output.
- Scripts use absolute paths of the original workstation (`C:/專案/PDL1_manuscript/...`); edit the `setwd()` line at the top of each script.
- Order: `01_score_signatures.R` (uniform scoring) → `02a_*` (fidelity) → `02_step2_performance.R` → `03_random_null.R` → `04_reproducibility.R`, `04b_pooled.R`, `04c_*` → `05_ici.R` → `06_increment.R`, `06b_*` → `07_reported_vs_reeval.R` → `08*` (reporting quality) → `09*` (concordance, core genes) → `10_gse87304.R` → `11*` (sensitivity) → `12a/12b/12c` (tables and figures) → `13*` (second extraction and its sensitivity analysis). Each script header states inputs, outputs and usage.

## Notes on provenance
- Full texts and supplementary files of the included papers are not redistributed because of copyright; every paper is identified by PMID.
- This repository is a clean snapshot. The original development repository, which contains the complete version history (including the protocol commit 370ac59 of 29 September 2026) together with the copyrighted full texts, is available to editors and reviewers on request.
- Large language model tools were used extensively under the authors' supervision; see `ai_disclosure/`.

## Licence
Code: MIT. Data, tables and figures: CC BY 4.0. See `LICENSE`.
