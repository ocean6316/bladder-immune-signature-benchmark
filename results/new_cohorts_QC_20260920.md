# 新增世代 QC 與陽性對照（2026-09-20）

## E-MTAB-4321 UROMOL（NMIBC，PFS = progression to T2+）
- n = 454（原 476，排除 T2-4 16 例與缺 PFS 者），事件 31，基因 38272。
- FPKM 取 log2(FPKM+1)，同名基因取平均表現最高者；表現值範圍 0.00 到 21.71。
- 陽性對照（應為顯著不良預後）：
  - T1 vs Ta/CIS：HR 9.21 (4.24-20.04), p = 2.1e-08
  - high grade vs low：HR 4.43 (2.04-9.63), p = 0.00017
  - EORTC 高風險：HR 12.48 (4.37-35.69), p = 2.5e-06
- T-effector 8 基因（NMIBC 中方向不定，僅記錄）：HR 0.85 (0.57-1.26), p = 0.42

## GSE87304 Seiler 2017（MIBC，pre-NAC）
- n = 305，基因 46050，表現值範圍 -2.09 到 12.76（series matrix 已為 gene-level）。
- 存活資料不在 GEO，需使用者提供 Seiler 2017 Eur Urol 補充表（含 OS）後回填 clin$OS、clin$OS.time。
- 陽性對照（T-effector 分數依 bca_subtype 中位數，Basal/Claudin-low 應高於 Luminal）：
  - Basal: 0.03
  - Claudin Low: 0.47
  - Infiltrated Luminal: -0.28
  - Luminal: -0.48

