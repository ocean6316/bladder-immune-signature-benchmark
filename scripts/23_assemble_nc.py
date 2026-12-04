# 23_assemble_nc.py — 組成 Nature Communications 版初投稿件與 Supplementary Information（CSBJ 版不動）。
# 輸入：NatCommun投稿/manuscript/ 四節 md（01 標題摘要引言、02 Results、03 Discussion、04 Methods）、NatCommun投稿/supplementary/SI_Methods_additional_v4_20261011.md、
#       CSBJ 版共用素材（refs_formatted、主圖與圖說、Tables_main、補充表 docx、補充圖、AI 補充資料、作者與聲明 CSV/md）。
# 規則：
#   - 期刊初投不限格式；依期刊建議：章節順序 Introduction、Results、Discussion、Methods；Methods 後為 Data/Code availability、References、
#     Acknowledgements、Author contributions、Competing interests、Figure legends 與圖、Tables。
#   - 文獻依首次出現編號；64 篇納入論文只有在正文具名討論者進入參考文獻，其餘以 PMID 列在 Supplementary Table（原 Table 1）。
#   - 補充資料以 {ST:key}／{SF:key} 標記，依全文首次出現順序編為 Supplementary Table n／Supplementary Fig. n；SI 依同一順序組成。
#   - 主表：原 Table 2、3 改為 Table 1、2；原 Table 1、4 與 Fig. 9 移到 SI（圖表總數 8 圖 + 2 表 = 10）。
# 用法：python scripts/23_assemble_nc.py
#   2026-10-22：環境變數 JOURNAL=commsbio → Communications Biology 版（讀寫 投稿_CommsBiol/；Arial；通訊作者以星號標示；
#   Methods 改讀 04_CB_Methods_v1_20261022.md（統計小節標為 Statistical analyses）；主圖讀 results/figures/commsbio/（Arial、面板小寫）；
#   正文與圖說的面板字母改小寫；SI 第一頁加作者名單；輸出檔名 *_CommsBiol_draft_20261022.*）。未設定時與原 NC 版相同。
#   2026-11-06：JOURNAL=jtm → Journal of Translational Medicine 版（讀寫 投稿_JTM/；Background、Methods、Results、Discussion、Conclusions、
#   List of abbreviations、Declarations；雙行距、無分頁符；圖不嵌入，另存到 投稿_JTM/figures/；Table 1 為精簡版，完整表移到補充資料；
#   補充項目稱 Additional file n；參考文獻依 Vancouver 範例調整並加資料集）。
#   2026-11-08：JTM 版併入成分計畫（路線 F）：Methods／Results／Discussion v2、SI 第 3 節、三張補充表與一張補充圖（先跑 23e）、
#   Additional files 8、9；輸出日期改為 20261108。
# 2026-11-11（JTM 技術檢查補件）：SI 表標題一律移出表格、放在表上方獨立段落；正文 Additional file 1 說明加逐表標題（ST_TITLES，組 SI 後核對）；輸出日期改為 20261111。
# 2026-11-13：JOURNAL=ploscb → PLOS Computational Biology 版（讀寫 投稿_PLOSCB/）。沿用 JTM 模式的全部內容（JTM 旗標同時為真），另改：章節 Introduction、Results、
#   Discussion、Materials and methods；短標題與 Author summary；不放 Declarations（經費、利益衝突、資料可得性、作者貢獻填在投稿系統）；
#   圖嵌入、圖說與主表放在第一次引用的段落之後；補充項目改稱 S1 Text、S1 Checklist、S1–S7 Data（依正文首次引用）；Fig. 改為 Fig。
# 2026-11-08（獨立複審 A1）：Additional files 依正文首次引用順序編號（JTM 規定 cited in sequence），組稿時檢查；編號寫進 supp_numbering JSON 的 AF，23d、25c 讀同一份。
#   Methods、Results、Discussion 改讀 v3；成分計畫補充方法改讀 v2；Table S20–S22 的模型名稱改為 full-score／joint model，層 A／B 改稱 group A／B。
# 2026-11-24：JOURNAL=hg → Human Genomics 版（BMC；讀寫 投稿_HumGenomics/）。版面沿用 JTM 模式（Background、Methods、Results、Discussion、Conclusions、Declarations、Additional file n），
#   內容為 HG 版 md（01 v3、04 v3、02 v3、03 v2）；摘要分 Background、Results、Conclusions；主圖 5 張讀 results/figures/hg/（圖說讀 投稿_HumGenomics/figures/Figure_legends_HG_v1_20261124.md，不套 retable）；
#   主表只有 Table 1（ICI 表為補充表）；Additional files 依正文首次引用編號（檢查表 1、補充資料 2…）；補充表標題與表註的內部代號改白話（HG_PLAIN）；偏離紀錄讀 deviation_log_en_HG_20261123.csv；AI 補充讀 v4（不含 prompt）。
# 2026-11-27：JOURNAL=do → Discover Oncology 版（Springer Nature Discover；讀寫 投稿_DiscoverOnc/）。HG 旗標同時為真（內容與版面沿用 HG 版），另改：Introduction 不改稱 Background；
#   圖與 Table 1 放在正文第一次引用的段落之後（同 PLOS 做法），圖說「Fig. n 標題 圖說」編號後與結尾不加標點；面板小寫（12b FIG_STYLE=do → results/figures/do/）；
#   補充檔稱 Online Resource n、清單一節稱 Supplementary Information；md 讀 DO 版（01、02、03、04）與 Figure_legends_DO。
# 輸出：NatCommun投稿/Manuscript_NC_draft_<date>.docx、NatCommun投稿/Supplementary_Information_NC_draft_<date>.docx、
#       NatCommun投稿/references/reference_order_NC_<date>.csv、NatCommun投稿/supplementary/data/Supplementary_Data_1–5.csv
import re, csv, copy, os, shutil, tempfile, json
import docx
from docx.shared import Cm, Pt
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING
from docx.enum.section import WD_ORIENT, WD_SECTION
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
CB = os.environ.get('JOURNAL') == 'commsbio'
CCR = os.environ.get('JOURNAL') == 'ccr'   # 2026-10-29：Clinical Cancer Research 版（讀寫 投稿_CCR/）
PLOS = os.environ.get('JOURNAL') == 'ploscb'   # 2026-11-13：PLOS Computational Biology 版（讀寫 投稿_PLOSCB/；以 JTM 版為底）
CBM = os.environ.get('JOURNAL') == 'cbm'   # 2026-11-21：Cancer Biology & Medicine 版（讀寫 投稿_CBM/；以 JTM 版的版面為底、PLOS 版的內容為底）
HG = os.environ.get('JOURNAL') in ('hg', 'do')   # 2026-11-24：Human Genomics 版（BMC；版面同 JTM）；2026-11-27 DO 版沿用
DO = os.environ.get('JOURNAL') == 'do'   # 2026-11-27：Discover Oncology 版
MO = os.environ.get('JOURNAL') == 'molonc'   # 2026-11-21：Molecular Oncology 版（讀寫 投稿_MolOnc/；版面與內容同 CBM 版，另加章節編號、Conclusions、題名頁關鍵字與縮寫表；文獻方括號、圖標記 Fig.）
CBMX = CBM or MO   # CBM 與 MolOnc 共用的版面
JTM = os.environ.get('JOURNAL') in ('jtm', 'ploscb', 'cbm', 'molonc', 'hg', 'do')   # 2026-11-06：Journal of Translational Medicine 版（讀寫 投稿_JTM/）
NC = os.path.join(R, '投稿_CommsBiol' if CB else '投稿_CCR' if CCR else '投稿_PLOSCB' if PLOS else '投稿_CBM' if CBM else '投稿_MolOnc' if MO else '投稿_DiscoverOnc' if DO else '投稿_HumGenomics' if HG else '投稿_JTM' if JTM else 'NatCommun投稿'); M = os.path.join(NC, 'manuscript'); CS = os.path.join(R, 'CSBJ投稿')
date = '20261004'                                   # 輸入檔（refs_formatted、作者表）的日期標記
OUT = ('DiscoverOnc', '20261127') if DO else ('HumGenomics', '20261124') if HG else ('PLOSCB', '20261113') if PLOS else ('CBM', '20261121') if CBM else ('MolOnc', '20261121') if MO else ('CommsBiol', '20261022') if CB else ('CCR', '20261029') if CCR else ('JTM', '20261111') if JTM else ('NC', date)   # 輸出檔名的期刊標記與日期
FONT = 'Arial' if (CB or CCR or JTM) else 'Times New Roman'
FIGDIR = os.path.join(R, 'results', 'figures', 'commsbio') if CB else os.path.join(R, 'results', 'figures', 'do') if DO else os.path.join(R, 'results', 'figures', 'hg') if HG else os.path.join(R, 'results', 'figures')
SEC = ['01_NC_Title_Abstract_Introduction_v4_20261011.md', '02_NC_Results_v5_20261011.md', '03_NC_Discussion_v4_20261011.md',
       '04_CB_Methods_v1_20261022.md' if CB else '04_NC_Methods_v3_20261011.md']
if CCR:   # CCR：Introduction、Materials and Methods、Results、Discussion；標題頁後接 Translational Relevance 與結構式摘要
    SEC = ['01_CCR_Title_Abstract_Introduction_v3_20261029.md', '04_CCR_Methods_v2_20261029.md', '02_NC_Results_v5_20261011.md', '03_NC_Discussion_v4_20261011.md']
if JTM:   # JTM：Background、Methods、Results、Discussion、Conclusions 與縮寫表
    # 2026-11-08：併入成分計畫（路線 F）→ Methods、Results、Discussion 改讀 v2
    SEC = ['01_JTM_Title_Abstract_Background_v1_20261106.md', '04_JTM_Methods_v4_20261108.md', '02_JTM_Results_v4_20261108.md', '03_JTM_Discussion_v4_20261108.md', '05_JTM_Conclusions_Abbreviations_v3_20261109.md']   # v4／v3：第二輪複審修正（2026-11-08）；縮寫 v3 補 CSS、PFS（2026-11-09）
if PLOS:   # PLOS CB：Introduction、Results、Discussion（末段為 JTM 的 Conclusions）、Materials and methods；Results 與 JTM v4 相同
    SEC = ['01_PLOSCB_Title_Abstract_Introduction_v2_20261113.md', '02_PLOSCB_Results_v1_20261113.md', '03_PLOSCB_Discussion_v2_20261113.md', '04_PLOSCB_Methods_v1_20261113.md']   # v2：投稿前審查修正（2026-11-13）
if CBM:   # CBM：Introduction、Materials and methods、Results、Discussion；內容為 PLOS 版，Fig. 8 與 Table 2 改為補充圖表（{SF:qualfig}、{ST:icitab}）
    SEC = ['01_CBM_Title_Abstract_Introduction_v1_20261121.md', '04_CBM_Methods_v1_20261121.md', '02_CBM_Results_v1_20261121.md', '03_CBM_Discussion_v1_20261121.md']
if HG:   # HG：Background、Methods、Results、Discussion（03 檔內 # Conclusions）；D2/D5/D6 與圖重排後的版本
    SEC = ['01_HG_Title_Abstract_Background_v3_20261124.md', '04_HG_Methods_v4_20261124.md', '02_HG_Results_v4_20261124.md', '03_HG_Discussion_Conclusions_v3_20261124.md']   # 2026-11-24 投稿前獨立審查後的版本
if DO:   # DO：Introduction、Methods、Results、Discussion、Limitations、Conclusions
    SEC = ['01_DO_Title_Abstract_Introduction_v2_20261127.md', '04_DO_Methods_v1_20261127.md', '02_DO_Results_v1_20261127.md', '03_DO_Discussion_Limitations_Conclusions_v2_20261127.md']   # v2：摘要 < 250 字、Limitations 獨立一節（使用者 2026-11-27 同意）
if MO:   # MolOnc：Discussion 末段移為 Conclusions（03 檔內 # Conclusions）
    SEC = ['01_MolOnc_Title_Abstract_Introduction_v1_20261121.md', '04_MolOnc_Methods_v1_20261121.md', '02_MolOnc_Results_v1_20261121.md', '03_MolOnc_Discussion_Conclusions_v1_20261121.md']
CBM_PHONE = '[PHONE]'
MO_AI_ACK = ' '.join(l.strip() for l in open(os.path.join(NC, 'declarations', 'Acknowledgements_AI_DO_v1_20261127.md' if DO else 'Acknowledgements_AI_MolOnc_v1_20261121.md'), encoding='utf-8') if l.strip() and not l.startswith('#')) if (MO or HG) else ''   # HG：同一段文字（不含期刊名），放在 Declarations 的 Acknowledgements   # FEBS 政策：AI 用於文字時在 Acknowledgements 揭露（2026-11-21 使用者定稿）   # CBM 題名頁要通訊作者電話（待使用者提供）
CCR_ADDR = {'Chia-Hsin Liu': 'Graduate Institute of Clinical Medicine, College of Medicine, Kaohsiung Medical University, No. 100, Shih-Chuan 1st Road, Sanmin District, Kaohsiung 80708, Taiwan',
            'Shu-Pin Huang': 'Department of Urology, Kaohsiung Medical University Hospital, No. 100, Tzyou 1st Road, Sanmin District, Kaohsiung 80756, Taiwan'}
def lowpanel(t):   # Communications Biology：面板字母小寫（Fig. 4A → Fig. 4a；圖說 (A) → (a)）
    if not CB: return t
    t = re.sub(r'(Figs?\. \d)([A-H])(?![A-Za-z])', lambda m: m.group(1) + m.group(2).lower(), t)
    return re.sub(r'\(([A-H])\)', lambda m: '(' + m.group(1).lower() + ')', t)

# ---- 補充資料來源（key → CSBJ 補充表 docx 的表序；sigs、quality 取自主表 docx；adjud 由 results/step8_adjudication_agreement_20261008.csv 直接建表）
ST_SRC = {'dev': 0, 'coh': 1, 'fid': 2, 'rev': 3, 'grid48': 4, 'epv': 5, 'logitC': 6, 'icicenter': 7, 'drug': 8, 'incbase': 9, 's7sens': 10,
          'qualsens': 11, 'incons': 12, 'gse87304': 13, 'versions': 14, 'std': 15, 'eortc': 16, 'sigs': 'main0', 'quality': 'main3', 'adjud': None, 'iciOS': None}
if JTM: ST_SRC['repro'] = 'main1'   # JTM：原 Table 1（132 列 15 欄）超過 A4 橫向寬度，完整表移到補充資料
if JTM: ST_SRC.update({'fcomp': None, 'fsens': None, 'fpos': None})   # 2026-11-08：成分計畫的三張補充表（23e 產生的 CSV）
if CBMX or HG: ST_SRC['icitab'] = 'main2'   # CBM：圖表合計上限 8，原 Table 2（ICI 世代）移到補充資料
ST_TITLES = ['Protocol changes and post hoc decisions (deviation log, translated from the original Chinese record)', 'Characteristics of the cohorts', 'Components and joint models of the 24 evaluable signatures in the component protocol', 'Characteristics of the 64 included immune-related prognostic signatures', 'Implementation fidelity in the TCGA-BLCA training cohort', 'Signatures with a reversed association in independent cohorts', 'Reproducibility of complete-coefficient signatures in scope-consistent independent cohorts', 'Reproduction counts across 48 built-in settings with N2 chance calibration', 'Random-effects meta-analysis of logit Uno C (secondary pooling method)', 'Pooled HR with the events-per-variable rule applied to GSE32894', 'ICI analyses under alternative scoring versions and tiers', 'Response AUC in GSE176307 stratified by drug', 'Overall survival under immune checkpoint inhibitor treatment in IMvigor210 and GSE176307 (main set)', 'Incremental value over clinical baselines under alternative baseline models', 'Reported versus re-evaluated performance under alternative selections', 'Reporting-quality items, inter-rater agreement and association with reproducibility', 'Internal inconsistencies noted in the original papers (descriptive)', 'Association of reporting quality with reproducibility under alternative scores and outcomes', 'Agreement between the two human adjudicators, their consensus and the earlier LLM adjudication for the 35 disputed reporting-quality items', 'Signature scores by molecular subtype and clinical T stage in GSE87304 (exploratory)', 'Sensitivity versions of the component protocol', 'Positive controls for the component criteria in IMvigor210', 'Robustness of H1 and H2 to one-at-a-time changes in the analysis', 'Signature–cohort cells sensitive to the standardisation of expression values', 'UROMOL restricted to EORTC high-risk patients (descriptive)']   # JTM 正文 Additional file 1 的逐表標題（S13 為縮短版；組 SI 後與表標題核對）
AF = {'si': 1, 'checklists': 2, 'data5': 3, 'fattr': 4, 'data1': 5, 'data2': 6, 'data3': 7, 'data4': 8, 'fici': 9}
if HG: AF = {'checklists': 1, 'si': 2, 'data5': 3, 'fattr': 4, 'data1': 5, 'data2': 6, 'data3': 7, 'data4': 8, 'fici': 9}   # HG 版 Methods 先引用檢查表，再引用補充資料（組稿後檢查順序）   # JTM 的 Additional file 編號＝正文首次引用順序（組稿後檢查）
AF_SEEN = []
def rng(ns):   # [3, 5, 6, 7, 8] → '3 and 5–8'
    s = compress(ns).strip('[]').split(', ')   # compress() 為文獻編號加方括號；Additional files 不要括號
    return s[0] if len(s) == 1 else ', '.join(s[:-1]) + ' and ' + s[-1]
DATA_AF = [AF[f'data{i}'] for i in range(1, 6)]   # Supplementary Data 1–5 → Additional file n
RF = os.path.join(R, '投稿_PLOSCB' if PLOS else '投稿_CBM' if CBM else '投稿_MolOnc' if MO else '投稿_DiscoverOnc' if DO else '投稿_HumGenomics' if HG else '投稿_JTM', 'supplementary', 'routeF')   # 23e 的輸出（PLOS 版為 2026-11-13 自 投稿_JTM 複製的同一份；CBM 版 2026-11-21 自 投稿_PLOSCB 複製）
SF_SRC = {'pctrank': ('FigureS1_null_percentile_20261003.png', 'S4'), 'incnull': ('FigureS2_increment_null_20261003.png', 'S5'),
          'gse87304': ('FigureS3_GSE87304_20261003.png', 'S3'), 'robust': ('FigureS4_robustness_20261003.png', 'S2'),
          'std': ('FigureS5_standardisation_20261003.png', 'S1'), 'coregenes': ('Figure9', 9)}
if JTM: SF_SRC['fnull'] = ('FigS_fnull.png', 'routeF')
if CBMX: SF_SRC['qualfig'] = ('Figure8', 8)
if HG: SF_SRC.update({'prisma': ('Figure2', 'hg'), 'qualfig': ('Figure8', 'hg'), 'coregenes': ('Figure9', 'hg')})   # HG：PRISMA 與品質圖移到補充資料，三張都讀 results/figures/hg/   # CBM：原 Fig. 8（報告品質）移到補充資料
ST_N, SF_N = {}, {}
# 正文精簡（v3r）時退到表註的數字
ST_NOTES = {
    'fid': 'Re-computed Uno C in TCGA-BLCA: median 0.604, IQR 0.573–0.638, range 0.499–0.687. Among the 42 signatures with a comparable reported time-dependent AUC, the reported value exceeded the re-computed value by more than 0.10 in 18. The five largest shortfalls (0.18–0.24) involved performance reported in a training subset, optimised cut-offs, or unspecified time points or expression units.',
    'grid48': 'Of the 48 settings, 24 were not prespecified (counting the duplicate signature twice).',
    'logitC': 'Secondary random-effects meta-analysis (REML with Hartung–Knapp–Sidik–Jonkman adjustment) of logit-transformed Uno C for signatures with at least three cohorts: median pooled C 0.54; only 1 of 28 signatures had a lower confidence bound above 0.5.',
    'incbase': 'Disease-variable models alone (stage, and grade where available) reached Uno C values of 0.654 in GSE31684, 0.593 in GSE48075, 0.739 in GSE32894 and 0.786 in GSE13507.',
    'std': 'Centring-only scoring changed Uno C by more than 0.03 in 38 of 211 independent signature–cohort cells.',
    'epv': 'Because GSE32894 had only 25 events (fewer than 10 per covariate), restricting its covariates to T stage was examined as a sensitivity analysis; log HRs changed by at most 0.024.',
    'gse87304': 'Of the 39 scores that differed across molecular subtypes after Benjamini–Hochberg correction, the median ε² was 0.066 (maximum 0.33).',
}
SF_NOTES = {
    'pctrank': 'Because the null distribution is centred near C = 0.5, a percentile rank above 0.5 is nearly equivalent to an observed C above 0.5.',
    'coregenes': 'After removal of five signatures closely related to the duplicated signature, 30 of the 39 core genes still appeared in at least three signatures, and 16 did so after removal of all 11 signatures sharing three or more of its genes. The consensus score was reproduced in GSE32894, partially reproduced in GSE31684 and GSE13507 and not reproduced in GSE48075.',
}
PL_LAB = {}   # PLOS：Additional file 的 key → S1 Text／S1 Checklist／Sn Data（依首次引用）
def plab(k):
    if k not in PL_LAB:
        if MO:   # MolOnc（Wiley 慣例）：補充方法、補充圖表與檢查表合為 Appendix S1；資料檔依首次引用編為 Data S1–S7
            PL_LAB[k] = 'Appendix S1' if k in ('si', 'checklists') else f"Data S{sum(1 for v in PL_LAB.values() if v.startswith('Data S')) + 1}"
        elif CBM:   # CBM：補充方法、補充圖表與檢查表合為一份 Supplementary Materials；資料檔依首次引用編為 Supplementary Data n（共 8 檔）
            PL_LAB[k] = 'Supplementary Materials' if k in ('si', 'checklists') else f"Supplementary Data {sum(1 for v in PL_LAB.values() if v.startswith('Supplementary Data')) + 1}"   # 不換行空格：避免 SI 後處理把已轉好的標籤再轉一次"
        else:
            PL_LAB[k] = 'S1 Text' if k == 'si' else 'S1 Checklist' if k == 'checklists' else f"S{sum(1 for v in PL_LAB.values() if v.endswith(' Data')) + 1} Data"
    return PL_LAB[k]
def dnum(v): return int(re.sub(r'\D', '', v.split()[-1]))   # 'Supplementary Data 3'／'Data S3' → 3
def drng(labs):   # {'Data S1', 'Data S3', 'Data S4', ...} → 'Data S1 and S3–S6'（C5）
    ns = sorted(dnum(v) for v in labs); parts = []; i = 0
    while i < len(ns):
        j = i
        while j + 1 < len(ns) and ns[j + 1] == ns[j] + 1: j += 1
        parts.append(f'S{ns[i]}–S{ns[j]}' if j - i >= 2 else ', '.join(f'S{x}' for x in ns[i:j + 1])); i = j + 1
    return 'Data ' + (parts[0] if len(parts) == 1 else ', '.join(parts[:-1]) + ' and ' + parts[-1])
def afl(k): return plab(k) if (PLOS or CBMX) else f'Additional file {AF[k]}'   # 單一檔的稱呼
def snum(kind, key):
    d = ST_N if kind == 'ST' else SF_N
    if key not in (ST_SRC if kind == 'ST' else SF_SRC): raise KeyError(key)
    d.setdefault(key, len(d) + 1); return d[key]
def supp(text):
    if JTM:
        for m in re.finditer(r'\{AF:(\w+)\}|\{S[TF]:\w+\}|Supplementary Methods', text):
            k = m.group(1) or 'si'
            if k not in AF_SEEN: AF_SEEN.append(k)
        if PLOS:
            text = re.sub(r'\{AF:(\w+)\}', lambda m: plab(m.group(1)), text)
            text = re.sub(r'\{ST:(\w+)\}', lambda m: f'Table S{snum("ST", m.group(1))} in {plab("si")}', text)
            text = re.sub(r'\{SF:(\w+)\}([A-Ca-c]?)', lambda m: f'Fig S{snum("SF", m.group(1))}{m.group(2)} in {plab("si")}', text)
            return text.replace('Supplementary Methods', 'Supplementary Methods in ' + plab('si'))
        if CBMX:   # CBM：Table S3、Figure S2（皆在 Supplementary Materials）；MolOnc：Table S3、Fig. S2（皆在 Appendix S1）
            plab('si') if 'Supplementary Methods' in text else None
            text = re.sub(r'\{AF:(\w+)\}', lambda m: plab(m.group(1)), text)
            text = re.sub(r'\{ST:(\w+)\}', lambda m: f'Table S{snum("ST", m.group(1))}', text)
            text = re.sub(r'\{SF:(\w+)\}([A-Ca-c]?)', lambda m: f'{"Fig." if MO else "Figure"} S{snum("SF", m.group(1))}{m.group(2)}', text)
            return text.replace('Supplementary Methods', 'Supplementary Methods in Appendix S1') if MO else text
        text = re.sub(r'\{AF:(\w+)\}', lambda m: f'Additional file {AF[m.group(1)]}', text)
        text = re.sub(r'\{ST:(\w+)\}', lambda m: f'Additional file {AF["si"]}: Table S{snum("ST", m.group(1))}', text)
        text = re.sub(r'\{SF:(\w+)\}([A-Ca-c]?)', lambda m: f'Additional file {AF["si"]}: Fig. S{snum("SF", m.group(1))}{m.group(2)}', text)
        return text.replace('Supplementary Methods', f'Additional file {AF["si"]}: Supplementary Methods')
    text = re.sub(r'\{ST:(\w+)\}', lambda m: f'Supplementary Table {snum("ST", m.group(1))}', text)
    return re.sub(r'\{SF:(\w+)\}([A-C]?)', lambda m: f'Supplementary Fig. {snum("SF", m.group(1))}{m.group(2)}', text)

# ---- 文獻
refs = {r['key']: r for r in csv.DictReader(open(os.path.join(CS, 'references', f'refs_formatted_{date}.csv'), encoding='utf-8'))}
if JTM:
    refs.update({r['key']: r for r in csv.DictReader(open(os.path.join(NC, 'references', 'refs_added_JTM_20261108.csv'), encoding='utf-8'))})   # 20261108：加成分計畫 4 篇
def ref_text(t):   # JTM：依官方 Vancouver 範例（6 位作者後 et al.、不列期號、起訖頁省略相同位數、有頁碼時不列 doi）
    if not JTM: return t
    t = t.replace('?.', '?')
    t = t.replace('Dhingra L, et al.', 'Dhingra L, Singh M, Jit S, Yadav D, Bhalla S.')
    t = t.replace('https://www.R-project.org/', 'https://www.R-project.org/. Accessed 6 Nov 2026.')
    t = t.replace('R package version 3.8-6. https://CRAN.R-project.org/package=survival', 'R package version 3.8-6. 2026. https://CRAN.R-project.org/package=survival. Accessed 6 Nov 2026.')
    t = re.sub(r';(\d+)\(\d+\)\. doi:10\.3390/[a-z]+\d{4}(\d+)$', lambda m: f';{m.group(1)}:{int(m.group(2))}.', t)   # MDPI：文章號在 DOI 末段
    if t.startswith(('R Core Team', 'Genentech', 'UCSC Xena')): return t
    au, rest = t.split('. ', 1)
    names = [x for x in au.split(', ') if x != 'et al']
    if len(names) > 6 or au.endswith('et al'): au = ', '.join(names[:6]) + ', et al'
    t = au + '. ' + rest
    if not CBM: t = re.sub(r';(\d+)\(\d[\d\-]*\):', r';\1:', t)   # CBM 範例保留期號：2021;19(2):175–86
    def elide(m):
        a, b = m.group(2), m.group(3)
        if len(a) == len(b):
            i = 0
            while i < len(a) - 1 and a[i] == b[i]: i += 1
            b = b[i:]
        return f'{m.group(1)}:{a}{"–" if CBM else "-"}{b}.'
    t = re.sub(r'(;\d+(?:\([^)]*\))?):(\d+)-(\d+)\.', elide, t)
    if re.search(r';\d+(\([^)]*\))?:[\w–-]+\.', t): t = re.sub(r' doi:\S+$', '', t)
    return t
idx = list(csv.DictReader(open(os.path.join(R, 'signatures', 'signature_index.csv'), encoding='utf-8')))
pmid2sid = {r['pmid']: r['signature_id'] for r in idx}
order = []
def num(key):
    if key not in refs: raise KeyError(key)
    if key not in order: order.append(key)
    return order.index(key) + 1
def compress(ns):
    ns = sorted(set(ns)); out = []; i = 0
    while i < len(ns):
        j = i
        while j + 1 < len(ns) and ns[j + 1] == ns[j] + 1: j += 1
        out.append(f'{ns[i]}–{ns[j]}' if j - i >= 2 else ', '.join(str(x) for x in ns[i:j + 1])); i = j + 1
    return '[' + ', '.join(out) + ']'
KEY_RE = re.compile(r'\[([A-Z][A-Za-z\-]*(?: [A-Z][a-z]+)* \d{4}(?:; [A-Z][A-Za-z\-]*(?: [A-Z][a-z]+)* \d{4})*|[A-Za-z]+_\d{4}_\d{8})\]')
SIG_RE = re.compile(r'\b([A-Z][a-z]+) (\d{4}) [\(\[](\d{8})[\)\]]')
def cite(text):
    if CCR: text = text.replace('[Dhingra 2026]', '(bioRxiv 2026.07.09.737472)')   # AACR：預印本在正文標示，不列入參考文獻表
    text = supp(text)
    text = SIG_RE.sub(lambda m: f'{m.group(1)} {m.group(2)} [{num(pmid2sid[m.group(3)])}]' if m.group(3) in pmid2sid else m.group(0), text)
    return lowpanel(KEY_RE.sub(lambda m: compress([num(k.strip()) for k in m.group(1).split(';')]), text))

def blocks(md):
    out, buf = [], []
    def flush():
        if buf: out.append(('p', ' '.join(buf))); buf.clear()
    for line in open(os.path.join(M, md), encoding='utf-8').read().split('\n'):
        s = line.strip()
        if s.startswith(('References are given', 'Supplementary items are written', 'Numbers marked')): continue
        if not s: flush(); continue
        if HG and s.startswith('### '): flush(); out.append(('h3', s[4:])); continue
        if s.startswith('# '): flush(); out.append(('h1', s[2:]))
        elif s.startswith('## '): flush(); out.append(('h2', s[3:]))
        else: buf.append(s)
    flush(); return out

# ---- 文件設定：Times New Roman 12、1.5 倍行距、行號、頁碼
def new_doc(line_no=True):
    d = docx.Document(); st = d.styles['Normal']; st.font.name = FONT; st.font.size = Pt(12)
    st.element.rPr.rFonts.set(qn('w:eastAsia'), FONT)
    st.paragraph_format.line_spacing = 2.0 if (JTM and line_no) else 1.5; st.paragraph_format.space_after = Pt(4)
    for h in ('Heading 1', 'Heading 2', 'Heading 3', 'Title'):
        d.styles[h].font.name = FONT; d.styles[h].font.color.rgb = None
        if CB or CCR or JTM:   # 標題樣式預設用佈景主題字型（Calibri）；CB 版去掉主題屬性，標題也用 Arial
            rf = d.styles[h].element.get_or_add_rPr().find(qn('w:rFonts'))
            for att in ('w:asciiTheme', 'w:hAnsiTheme', 'w:eastAsiaTheme', 'w:cstheme'):
                if rf is not None and rf.get(qn(att)) is not None: del rf.attrib[qn(att)]
    sec = d.sections[0]
    for m in ('left_margin', 'right_margin', 'top_margin', 'bottom_margin'): setattr(sec, m, Cm(2.5))
    if line_no:
        sp = sec._sectPr; ln = OxmlElement('w:lnNumType'); ln.set(qn('w:countBy'), '1'); ln.set(qn('w:restart'), 'continuous')
        after = [c for c in sp if c.tag in (qn('w:pgSz'), qn('w:pgMar'), qn('w:paperSrc'), qn('w:pgBorders'))]
        (after[-1].addnext(ln) if after else sp.insert(0, ln))
    # 頁碼（頁尾置中）
    fp = sec.footer.paragraphs[0]; fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r = fp.add_run(); f1 = OxmlElement('w:fldChar'); f1.set(qn('w:fldCharType'), 'begin'); it = OxmlElement('w:instrText'); it.text = 'PAGE'
    f2 = OxmlElement('w:fldChar'); f2.set(qn('w:fldCharType'), 'end'); r._r.append(f1); r._r.append(it); r._r.append(f2)
    return d
doc = new_doc(); body = doc.element.body
def P(text='', bold=False, align=WD_ALIGN_PARAGRAPH.JUSTIFY, size=None, italic=False):
    p = doc.add_paragraph(); r = p.add_run(text); r.bold = bold; r.italic = italic
    if size: r.font.size = Pt(size)
    p.alignment = align; return p
def H(text, lvl=1): h = doc.add_heading(text, level=lvl); return h
def do_relabel(d):   # DO：Additional file n → Online Resource n；清單一節標題 → Supplementary Information（Springer 補充檔稱法）
    paras = list(d.paragraphs) + [p_ for t_ in d.tables for row in t_.rows for c_ in row.cells for p_ in c_.paragraphs]
    for p_ in paras:
        if p_.style.name.startswith('Heading') and p_.text.strip() == 'Additional files':
            for r_ in p_.runs: r_.text = ''
            p_.runs[0].text = 'Supplementary Information'; continue
        for r_ in p_.runs:
            if 'Additional file' in r_.text: r_.text = r_.text.replace('Additional files', 'Online Resources').replace('Additional file', 'Online Resource')
    left = [p_.text[:80] for p_ in paras if 'Additional file' in p_.text]
    assert not left, left

# ---- 標題、作者
src01 = open(os.path.join(M, SEC[0]), encoding='utf-8').read()
title = re.split(r'Full title[^:\n]*:', src01)[1].strip().split('\n')[0].strip()
P(title, bold=True, align=WD_ALIGN_PARAGRAPH.LEFT, size=16)
dd = os.path.join(CS, 'declarations')
aff = {r['key']: r['text'] for r in csv.DictReader(open(os.path.join(dd, 'affiliations_20261004.csv'), encoding='utf-8'))}
aus = sorted(csv.DictReader(open(os.path.join(dd, 'authors_20261004.csv'), encoding='utf-8')), key=lambda r: int(r['order']))
# 2026-11-24（改善方案 A6）：Word 檔屬性改為第一作者，拿掉 python-docx 預設的作者與註解；各期刊模式都套用（只動檔案屬性，不動內容）
import datetime
def set_props(d):
    cp = d.core_properties; now = datetime.datetime.now()
    cp.author = aus[0]['name']; cp.last_modified_by = aus[0]['name']; cp.comments = ''; cp.revision = 1; cp.created = now; cp.modified = now
anum = {}
for a in aus:
    for k in a['affiliations'].split(';'): anum.setdefault(k, len(anum) + 1)
assert next(iter(anum)) == 'GICM'
ap = P(align=WD_ALIGN_PARAGRAPH.LEFT)
for i, a in enumerate(aus):
    ap.add_run(a['name'])
    ap.add_run(','.join(str(anum[k]) for k in sorted(a['affiliations'].split(';'), key=anum.get)) + (('*' if (CB or CCR or JTM) else '✉') if a['corresponding'] == '1' else '')).font.superscript = True
    if i < len(aus) - 1: ap.add_run(', ')
for k, n in anum.items():
    p = P(align=WD_ALIGN_PARAGRAPH.LEFT, size=10); p.add_run(str(n)).font.superscript = True; p.add_run(aff[k] + '.').font.size = Pt(10)
if JTM:   # JTM 題名頁：標題、作者全名與機構地址、通訊作者
    for a in aus:
        if a['corresponding'] == '1':
            p = P(align=WD_ALIGN_PARAGRAPH.LEFT, size=10); p.add_run('*').font.superscript = True
            p.add_run(f"Corresponding author: {a['name']}, {CCR_ADDR[a['name']]}." + (f" Tel: {CBM_PHONE}." if CBM and a['name'] == 'Shu-Pin Huang' else '') + f" E-mail: {a['email']}").font.size = Pt(10)
    if PLOS: P('Short title: ' + src01.split('## Short title')[1].strip().split(chr(10))[0].strip(), align=WD_ALIGN_PARAGRAPH.LEFT, size=10)
    if CBM:   # CBM 題名頁：主要聯絡人（列在最後）、running title、作者貢獻、經費
        P('Shu-Pin Huang is the primary corresponding author responsible for all communication.', align=WD_ALIGN_PARAGRAPH.LEFT, size=10)
        P('Running title: ' + src01.split('## Running title')[1].strip().split(chr(10))[0].strip(), align=WD_ALIGN_PARAGRAPH.LEFT, size=10)
        p = P(align=WD_ALIGN_PARAGRAPH.LEFT, size=10); p.add_run('Author contributions: ').bold = True; p.add_run(open(os.path.join(dd, 'CRediT_20261004.md'), encoding='utf-8').read().strip())
        p = P(align=WD_ALIGN_PARAGRAPH.LEFT, size=10); p.add_run('Source of support: ').bold = True; p.add_run(open(os.path.join(dd, 'Funding_20261004.md'), encoding='utf-8').read().strip())
        for p_ in doc.paragraphs[-2:]:
            for r_ in p_.runs: r_.font.size = Pt(10)
    if MO:   # MolOnc 題名頁：running title（≤ 50 字元）、關鍵字（≤ 6）、縮寫表（只列正文用到的）
        rt_ = src01.split('## Running title')[1].strip().split(chr(10))[0].strip()
        kw_ = src01.split('## Keywords')[1].strip().split(chr(10))[0].strip()
        print('running title chars', len(rt_), '| keywords', len(kw_.split(';')))
        P('Running title: ' + rt_, align=WD_ALIGN_PARAGRAPH.LEFT, size=10)
        P('Keywords: ' + kw_, align=WD_ALIGN_PARAGRAPH.LEFT, size=10)
        ab_src = open(os.path.join(M, '05_JTM_Conclusions_Abbreviations_v3_20261109.md'), encoding='utf-8').read().split('# List of abbreviations')[1].strip()
        body_md = ' '.join(open(os.path.join(M, f_), encoding='utf-8').read() for f_ in SEC)
        ab_used = [x.strip() for x in ab_src.rstrip('.').split('; ') if re.search(r'(?<![A-Za-z])' + re.escape(x.split(':')[0].strip()) + r'(?![A-Za-z])', body_md)]
        ab_drop = [x.split(':')[0] for x in ab_src.rstrip('.').split('; ') if x.strip() not in ab_used]
        print('abbreviations kept', len(ab_used), '| dropped (not in text)', ab_drop)
        p = P(align=WD_ALIGN_PARAGRAPH.LEFT, size=10); p.add_run('Abbreviations: ').bold = True; p.add_run('; '.join(ab_used) + '.')
        for r_ in p.runs: r_.font.size = Pt(10)
elif not CCR:
    p = P(align=WD_ALIGN_PARAGRAPH.LEFT, size=10); p.add_run('*' if CB else '✉').font.superscript = True
    # NC 技術檢查（2026-10-15）要求明寫 "Corresponding author"
    p.add_run('Corresponding authors: ' + '; '.join(f"{a['name']} ({a['email']})" for a in aus if a['corresponding'] == '1')).font.size = Pt(10)
else:   # AACR 題名頁：running title、通訊作者全名／郵寄地址／email、利益衝突、字數與圖表數
    def words_of(md, start=None):
        t = open(os.path.join(M, md), encoding='utf-8').read()
        if start: t = t.split(start, 1)[1]
        t = re.sub(r'\[[^\]]*\]|\{S[TF]:\w+\}[A-C]?|^#.*$', ' ', t, flags=re.M)
        return len(t.split())
    nw = words_of(SEC[0], '## Introduction') + words_of(SEC[2]) + words_of(SEC[3])
    rt = src01.split('## Running title')[1].strip().split(chr(10))[0].strip()
    P('Running title: ' + rt, align=WD_ALIGN_PARAGRAPH.LEFT, size=10)
    for a in aus:
        if a['corresponding'] == '1':
            p = P(align=WD_ALIGN_PARAGRAPH.LEFT, size=10); p.add_run('*').font.superscript = True
            p.add_run(f"Corresponding author: {a['name']}, {CCR_ADDR[a['name']]}. E-mail: {a['email']}").font.size = Pt(10)
    P('Conflict of interest disclosure: The authors declare no potential conflicts of interest.', align=WD_ALIGN_PARAGRAPH.LEFT, size=10)
    P(f'Word count (Introduction, Results and Discussion): {nw:,}. Figures: 8. Tables: 2.', align=WD_ALIGN_PARAGRAPH.LEFT, size=10)

DATA_AV = ('All expression and clinical data analysed in this study are publicly available: TCGA-BLCA (UCSC Xena GDC hub and the TCGA Pan-Cancer Clinical Data Resource), Gene Expression Omnibus accessions GSE13507, GSE31684, GSE32894, GSE48075, GSE176307 and GSE87304, ArrayExpress E-MTAB-4321 (UROMOL) and the IMvigor210CoreBiologies R package. '
       'The genes, coefficients and source locations of every signature with extractable gene information (63 of 64 papers; Supplementary Data 5), cohort-independence flags, reporting-quality ratings and adjudications, the analysis protocol with its deviation log and all result tables are provided in the Supplementary Information and Supplementary Data 1–5 and will be archived at Zenodo on publication under the reserved DOI 10.5281/zenodo.23132808. '
       'Full texts of the included papers are not redistributed because of copyright; every paper is identified by PMID.')
CODE_AV = 'All analysis code (R 4.6.0 and Python) is available at https://github.com/ocean6316/bladder-immune-signature-benchmark (private during peer review; access for editors and reviewers on request, public on publication) and will be archived at Zenodo on publication under the reserved DOI 10.5281/zenodo.23132808.'

# ---- 圖說（依 CSBJ 圖說；Fig. 9 移到 SI；表號改為新表號）
leg, cur = {}, None
for line in open(os.path.join(R, 'results', 'figures', 'Figure_legends_20261003.md'), encoding='utf-8').read().split('\n'):
    m = re.match(r'\*\*Figure (\d)\. (.+?)\*\*', line.strip())
    if m: cur = int(m.group(1)); leg[cur] = [m.group(2)]; continue
    if cur and line.strip() and not line.startswith('#'): leg[cur].append(line.strip())
if HG:   # HG：5 張主圖的圖說與 3 張補充圖（12b）的圖說；表號已是最終編號，不套 retable
    leg, cur = {}, None; HG_SFLEG = {}
    for line in open(os.path.join(NC, 'figures', 'Figure_legends_DO_v1_20261127.md' if DO else 'Figure_legends_HG_v2_20261124.md'), encoding='utf-8').read().split('\n'):
        m = re.match(r'\*\*Figure (\d)\. (.+?)\*\*', line.strip()); ms = re.match(r'\*\*\{SF:(\w+)\} (.+?)\*\*', line.strip())
        if m: cur = int(m.group(1)); leg[cur] = [m.group(2)]; continue
        if ms: cur = ms.group(1); HG_SFLEG[cur] = [ms.group(2)]; continue
        if line.startswith('#'): cur = None; continue
        if cur and line.strip(): (leg if isinstance(cur, int) else HG_SFLEG)[cur].append(line.strip())
    assert sorted(leg) == [1, 2, 3, 4, 5] and sorted(HG_SFLEG) == ['coregenes', 'prisma', 'qualfig'], (sorted(leg), sorted(HG_SFLEG))
def retable(t): return t if HG else t.replace('Table 3', 'Table §2').replace('Table 2', 'Table §1').replace('§', '')

figfiles = {int(re.match(r'Figure(\d)_', f).group(1)): f for f in os.listdir(FIGDIR) if re.match(r'Figure\d_.*_20261003\.png$', f)}
if HG: figfiles = {1: 'Figure1_study_design_20261003.png', 2: 'HG_Figure2_heatmap_forest_20261003.png', 3: 'Figure4_observed_vs_chance_20261003.png', 4: 'Figure6_ICI_AUC_20261003.png', 5: 'Figure7_reported_vs_reeval_20261003.png'}   # HG 主圖對照（圖重排 E）
# ---- Tables（橫向頁）
tdoc = docx.Document(os.path.join(R, 'results', 'tables', 'Tables_main_20261003.docx'))
def relabel_tbl(tbl, old, new):
    for tnode in tbl.iter(qn('w:t')):
        if tnode.text and old in tnode.text: tnode.text = tnode.text.replace(old, new)
def landscape():
    sec = doc.add_section(WD_SECTION.NEW_PAGE); sec.orientation = WD_ORIENT.LANDSCAPE
    sec.page_width, sec.page_height = doc.sections[0].page_height, doc.sections[0].page_width
def small(tb):
    for row in tb.rows:
        for c in row.cells:
            for pr in c.paragraphs:
                pr.paragraph_format.line_spacing = 1.0
                for rr in pr.runs: rr.font.size = Pt(8)
def no_vlines(tb):   # 表格外框左右與內部直線設為 nil，只留水平線
    pr = tb._tbl.tblPr; old = pr.find(qn('w:tblBorders'))
    if old is not None: pr.remove(old)
    bd = OxmlElement('w:tblBorders')
    for side in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'):
        e = OxmlElement(f'w:{side}')
        if side in ('left', 'right', 'insideV'): e.set(qn('w:val'), 'nil')
        else: e.set(qn('w:val'), 'single'); e.set(qn('w:sz'), '4'); e.set(qn('w:space'), '0'); e.set(qn('w:color'), 'auto')
        bd.append(e)
    after = [c for c in pr if c.tag in (qn('w:tblStyle'), qn('w:tblpPr'), qn('w:tblOverlap'), qn('w:bidiVisual'), qn('w:tblStyleRowBandSize'), qn('w:tblStyleColBandSize'), qn('w:tblW'), qn('w:jc'), qn('w:tblCellSpacing'), qn('w:tblInd'))]
    (after[-1].addnext(bd) if after else pr.insert(0, bd))
def jtm_table(n):   # JTM／PLOS 主表（JTM 在文末依序呼叫；PLOS 在第一次引用的段落後呼叫）
    if n == 1:
        src = tdoc.tables[1]; KEEP = ('Chen 2024 (39160525)', 'Zhou 2024 (38848880)', 'Zhang 2022 (36421685)', 'Jiang 2020 (32096345)')
        srows, cur = {}, None
        for row in src.rows[2:-1]:
            cs = [c.text for c in row.cells]
            cur = cs[0] or cur
            srows.setdefault(cur, []).append(cs)
        hdr = ['Signature', 'Signature call', 'Cohort', 'Endpoint', 'n/events', 'Uno C (95% CI)', 'Adjusted HR per SD (95% CI)', 'N2 95th percentile', 'N2 percentile rank', 'Combination call', 'Pooled cohorts (k)', 'Pooled HR, primary layer (95% CI)', 'Pooled > null 95th', 'Pooled > null, BH']
        if HG: hdr = ['Signature', 'Signature call', 'Cohort', 'Endpoint', 'n/events', 'Uno C (95% CI)', 'Adjusted HR per SD (95% CI)', 'Random-set 95th percentile', 'Percentile rank among random sets', 'Combination call', 'Pooled cohorts (k)', 'Pooled HR, eligible cohorts (95% CI)', 'Pooled > random 95th', 'Pooled > random, BH']
        landscape()
        P('Table 1. Signatures reproduced or partially reproduced in eligible independent cohorts' if HG else 'Table 1. Signatures reproduced or partially reproduced in scope-consistent independent cohorts', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT, size=10)
        tb1 = doc.add_table(rows=1, cols=len(hdr)); tb1.style = 'Table Grid'
        for c, h_ in zip(tb1.rows[0].cells, hdr): c.text = h_
        assert [c.text for c in src.rows[1].cells][10] == 'Reverse'
        for sig in KEEP:
            for cs in srows[sig]:
                assert cs[10] == ''
                vals = cs[:10] + cs[11:]
                if vals[10]: vals[12:14] = [x or 'No' for x in vals[12:14]]   # 原表空白代表未超過，精簡版寫明
                for c, v in zip(tb1.add_row().cells, vals): c.text = v
        small(tb1)
        if MO or HG: no_vlines(tb1)   # MolOnc：表格不用直線（2026-11-21 獨立審查 A3）
        if HG: P(cite(TAB1_NOTE_HG), align=WD_ALIGN_PARAGRAPH.LEFT, size=8)
        else: P(cite('Main analysis: z-score scoring, complete-coefficient tier, signature–cohort combinations in scope-consistent independent cohorts; all 51 signatures and 129 combinations are in {ST:repro}. A combination was reproduced when (1) Uno C ≥ 0.60, (2) the adjusted HR per SD was > 1 with a 95% CI excluding 1, and (3) Uno C exceeded the 95th percentile of the N2 null (1000 random gene sets with the signature\'s own coefficients permuted); partial when criterion 1 or 2 held but not all three. Signature call: reproduced when all of its eligible combinations were reproduced; partial when at least one but not all were reproduced. Pooled HR: one-stage Cox model stratified by cohort across the signature\'s primary-layer cohorts; when k = 1 it equals the single-cohort HR. \'Pooled > null 95th\' compares it with the same model fitted to the random gene sets (uncorrected); \'BH\' after Benjamini–Hochberg correction of the empirical p across signatures. Uno C 95% CI by 1000 bootstrap resamples. CI, confidence interval; DSS, disease-specific (cancer-specific) survival; HR, hazard ratio; OS, overall survival; SD, standard deviation.'), align=WD_ALIGN_PARAGRAPH.LEFT, size=8)
    else:
        landscape()
        P('Table 2. Association with response and overall survival in ICI-treated cohorts', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT, size=10)
        src2 = tdoc.tables[2]; rows2 = src2.rows[1:-1]   # 原表欄寬超過頁面，依原值重建
        tb2 = doc.add_table(rows=0, cols=len(src2.columns)); tb2.style = 'Table Grid'
        for row in rows2:
            for c, v in zip(tb2.add_row().cells, [c.text for c in row.cells]):
                if '†' in v:   # JTM：表註用上標小寫字母
                    c.text = v.replace('†', ''); c.paragraphs[0].add_run('a').font.superscript = True
                else: c.text = v
        small(tb2)
        n_a, n_b = tdoc.tables[2].rows[-1].cells[0].text.split('†')
        p = P(n_a, align=WD_ALIGN_PARAGRAPH.LEFT, size=8); r_ = p.add_run('a'); r_.font.superscript = True; r_.font.size = Pt(8)
        p.add_run(n_b + ' AUC, area under the curve; CI, confidence interval; CR, complete response; HR, hazard ratio; ICI, immune checkpoint inhibitor; OS, overall survival; PD, progressive disease; PR, partial response; SD, stable disease or, for HR, standard deviation; T-eff, T-effector signature; TMB, tumour mutational burden.').font.size = Pt(8)
TAB1_NOTE_HG = ('Main analysis: z-score scoring, signatures with complete coefficients, signature–cohort combinations in eligible cohorts (independent cohorts matching the claimed population); all 51 signatures and 129 combinations are in {ST:repro}. '
                'A combination was reproduced when (1) Uno C ≥ 0.60, (2) the adjusted HR per SD was > 1 with a 95% CI excluding 1, and (3) Uno C exceeded the 95th percentile of 1,000 random gene sets carrying a permutation of the signature\'s own coefficients; partial when criterion 1 or 2 held but not all three. '
                'Signature call: reproduced when all of its eligible combinations were reproduced; partial when at least one but not all were reproduced. '
                'Pooled HR: one-stage Cox model stratified by cohort across the signature\'s eligible cohorts; when k = 1 it equals the single-cohort HR. \'Pooled > random 95th\' compares it with the same model fitted to the random gene sets (uncorrected); \'BH\' after Benjamini–Hochberg correction of the empirical p across signatures. '
                'Uno C 95% CI by 1,000 bootstrap resamples. CI, confidence interval; DSS, disease-specific (cancer-specific) survival; HR, hazard ratio; OS, overall survival; SD, standard deviation.')
def portrait():   # PLOS：主表之後回到直向頁
    sec = doc.add_section(WD_SECTION.NEW_PAGE); sec.orientation = WD_ORIENT.PORTRAIT
    sec.page_width, sec.page_height = doc.sections[0].page_width, doc.sections[0].page_height
def legend_for(n):   # PLOS：單張圖說（與 JTM 版 legend_texts 相同的改寫）
    if DO:   # DO：同 HG 版圖說（Fig. 2 補結局縮寫）；結尾句號由 place_after 去掉
        t, b = leg[n][0], cite(' '.join(leg[n][1:]))
        if n == 2: b += ' Endpoints (under cohort names): OS, overall survival; DSS, disease-specific survival; CSS, cancer-specific survival; PFS, progression-free survival.'
        return t, b
    t, b = leg[n][0], cite(retable(' '.join(leg[n][1:])))
    if n == 5:
        assert 'results are given in Table 1.' in b
        b = b.replace('results are given in Table 1.', 'results are given in ' + supp('{ST:repro}') + '.')
    if n == 3: b += ' Endpoints under the cohort names: OS; DSS, disease-specific survival; CSS, cancer-specific survival; PFS, progression-free survival (progression to muscle-invasive disease).'
    return t, b.replace('(CR/PR versus SD/PD)', '(complete or partial response [CR/PR] versus stable or progressive disease [SD/PD])')

# ---- PLOS：圖說與主表就地插入（leg、retable、表格函式在下方定義；place_after 在正文迴圈中呼叫）
PLACED_F, PLACED_T = [], []
def place_after(raw):
    for grp in re.findall(r'Figs?\. ((?:\d[A-Ha-h]?(?:, | and |–)?)+)', raw):
        for n in sorted({int(x) for x in re.findall(r'\d', grp)}):
            if n not in PLACED_F:
                assert n == len(PLACED_F) + 1, ('Fig order', n, PLACED_F)
                PLACED_F.append(n); t, b = legend_for(n)
                doc.add_paragraph().add_run().add_picture(os.path.join(FIGDIR, figfiles[n]), width=Cm(16))
                p = P(align=WD_ALIGN_PARAGRAPH.JUSTIFY)
                if DO: p.add_run(f'Fig. {n} {t}').bold = True; p.add_run(' ' + b.rstrip().rstrip('.'))   # Springer：編號後與圖說結尾不加標點
                else: p.add_run(f'Fig {n}. {t}').bold = True; p.add_run(' ' + b)
    for n in sorted({int(x) for x in re.findall(r'\bTables? (\d)', raw)}):
        if n not in PLACED_T:
            assert n == len(PLACED_T) + 1, ('Table order', n, PLACED_T)
            PLACED_T.append(n); jtm_table(n); portrait()

# ---- 正文
DISPLAY_TABLE = {1: 1, 2: 2}   # 新表號 → Tables_main 的索引（原 Table 2、3）
for md in SEC:
    seen_abs = False
    for kind, text in blocks(md):
        if md.startswith('01'):
            if kind == 'h1' or text == 'Title': continue
            if kind == 'p' and (text.startswith('Full title') or re.match(r'^\(\d+ words\)$', text)): continue
            if CCR:
                if kind == 'h2' and text == 'Running title': seen_abs = 'rt'; continue
                if seen_abs == 'rt' and kind == 'p': seen_abs = False; continue
                if kind == 'h2' and text in ('Translational Relevance', 'Abstract'): doc.add_page_break(); H(text); continue
                m_lab = re.match(r'^(Purpose|Experimental Design|Results|Conclusions): (.*)$', text) if kind == 'p' else None
                if m_lab: p = P(); p.add_run(m_lab.group(1) + ': ').bold = True; p.add_run(cite(m_lab.group(2))); continue
                if kind == 'h2' and text == 'Introduction': doc.add_page_break()
            if PLOS:
                if kind == 'h2' and text == 'Short title': seen_abs = 'st'; continue
                if seen_abs == 'st' and kind == 'p': seen_abs = False; continue
                if kind == 'h2' and text in ('Abstract', 'Author summary', 'Introduction'): H(text); continue
            elif JTM:
                if HG and kind == 'h2' and text == 'Running title': seen_abs = 'rt'; continue   # HG：本刊不要 running title
                if HG and seen_abs == 'rt' and kind == 'p': seen_abs = False; continue
                if HG and kind == 'h3': seen_abs = ('lab', text); continue   # 結構式摘要的小標 → 下一段開頭的粗體標籤
                if HG and isinstance(seen_abs, tuple) and kind == 'p': p = P(); p.add_run(seen_abs[1] + ': ').bold = True; p.add_run(cite(text)); seen_abs = False; continue
                if HG and not DO and kind == 'h2' and text == 'Introduction': H('Background'); continue   # BMC：Introduction 一節稱 Background
                if CBMX and kind == 'h2' and text == 'Running title': seen_abs = 'rt'; continue   # running title 已放在題名頁
                if CBMX and seen_abs == 'rt' and kind == 'p': seen_abs = False; continue
                if MO and kind == 'h2' and text == 'Keywords': seen_abs = 'kw'; continue   # MolOnc：關鍵字在題名頁
                if MO and seen_abs == 'kw' and kind == 'p': seen_abs = False; continue
                if kind == 'h2' and text in ('Abstract', 'Keywords', 'Background'): H(text); continue
                m_lab = re.match(r'^(Background|Objective|Methods|Results|Conclusions?): (.*)$', text) if kind == 'p' else None
                if m_lab: p = P(); p.add_run(m_lab.group(1) + ': ').bold = True; p.add_run(cite(m_lab.group(2))); continue
            if kind == 'h2' and text == 'Abstract': H('Abstract'); continue
            if kind == 'h2' and text == 'Introduction': H('Introduction'); continue
            if kind == 'p': P(cite(text)); continue
        if kind == 'h1': H(text); continue
        if kind == 'h2': H(text, 2); continue
        P(cite(text))
        if PLOS or DO: place_after(text)   # 圖與主表放在第一次引用的段落之後（DO 同）
    if CCR and md.startswith('04'):   # AACR：Data Availability 為 Materials and Methods 最後一節；另附 Code Availability
        H('Code Availability', 2); P(CODE_AV); H('Data Availability', 2); P(cite(DATA_AV))   # Data Availability 須為最後一節

if PLOS:   # PLOS：8 張圖、2 張主表都已在第一次引用處插入；每個補充檔都在正文引用過
    assert PLACED_F == list(range(1, 9)) and PLACED_T == [1, 2], (PLACED_F, PLACED_T)
    assert set(PL_LAB) == set(AF), (sorted(PL_LAB), sorted(AF))
if DO: assert PLACED_F == list(range(1, 6)) and PLACED_T == [1], (PLACED_F, PLACED_T)
if JTM and not (PLOS or CBMX):   # JTM 規定 Additional files 在正文主體依序引用
    assert [AF[k] for k in AF_SEEN] == list(range(1, len(AF) + 1)), [(k, AF[k]) for k in AF_SEEN]
if CBMX:   # CBM／MolOnc：每個補充檔都在正文引用過；補充檔共 8 個（Supplementary Materials＋7 個資料檔）
    assert set(PL_LAB) == set(AF), (sorted(PL_LAB), sorted(AF))
    assert len(set(PL_LAB.values())) == 8, PL_LAB
# ---- Data / Code availability
fund = open(os.path.join(dd, 'Funding_20261004.md'), encoding='utf-8').read().strip()
credit = open(os.path.join(dd, 'CRediT_20261004.md'), encoding='utf-8').read().strip()
if CBM:   # CBM：Discussion 之後依序為 Acknowledgements、Conflict of Interest Statement、Data Availability Statement，再接 References；作者貢獻與經費在題名頁
    def rf(*ks): return compress([num(k) for k in ks])
    H('Acknowledgements'); P(fund)
    H('Conflict of Interest Statement'); P('No potential conflicts of interest are disclosed.')
    H('Data Availability Statement')
    P(f"All expression and clinical data analysed in this study are publicly available: TCGA-BLCA (UCSC Xena GDC hub and the TCGA Pan-Cancer Clinical Data Resource) {rf('DATA_XENA', 'Liu 2018')}, Gene Expression Omnibus accessions GSE13507, GSE31684, GSE32894, GSE48075, GSE176307 and GSE87304 {rf('DATA_GSE13507', 'DATA_GSE31684', 'DATA_GSE32894', 'DATA_GSE48075', 'DATA_GSE176307', 'DATA_GSE87304')}, ArrayExpress E-MTAB-4321 (UROMOL) {rf('DATA_EMTAB4321')} and the IMvigor210CoreBiologies R package {rf('DATA_IMVIGOR')}. "
      f"The genes, coefficients and source locations of every signature with extractable gene information (63 of 64 papers; {plab('data5')}), cohort-independence flags, reporting-quality ratings and adjudications, the protocol deviation log and all result tables are provided in the Supplementary Materials and {', '.join(sorted({plab(f'data{i}') for i in range(1, 6)}, key=lambda v: int(v.split()[-1])))}; the gene-level attribution and the component-level results in the ICI cohorts of the component protocol are in {plab('fattr')} and {plab('fici')}. "
      'The analysis protocol and the component protocol with its execution log (both written in Chinese) are available to editors and reviewers on request. '
      'All analysis code (R 4.6.0 and Python) is at https://github.com/ocean6316/bladder-immune-signature-benchmark (private during peer review; access for editors and reviewers on request, public on publication). '
      'The code, protocols and data files will be archived at Zenodo on publication under the reserved DOI 10.5281/zenodo.23132808. '
      'Full texts of the included papers are not redistributed because of copyright; every paper is identified by PMID.')
elif MO:   # MolOnc：Conclusions 之後為 Data accessibility、Author contributions、Acknowledgements、Funding sources and disclosure of conflicts of interest，再接 References
    def rf(*ks): return compress([num(k) for k in ks])
    H('Data accessibility')
    P(f"All expression and clinical data analysed in this study are publicly available: TCGA-BLCA (UCSC Xena GDC hub and the TCGA Pan-Cancer Clinical Data Resource) {rf('DATA_XENA', 'Liu 2018')}, Gene Expression Omnibus accessions GEO: GSE13507, GSE31684, GSE32894, GSE48075, GSE176307 and GSE87304 {rf('DATA_GSE13507', 'DATA_GSE31684', 'DATA_GSE32894', 'DATA_GSE48075', 'DATA_GSE176307', 'DATA_GSE87304')}, ArrayExpress: E-MTAB-4321 (UROMOL) {rf('DATA_EMTAB4321')} and the IMvigor210CoreBiologies R package {rf('DATA_IMVIGOR')}. "
      f"The genes, coefficients and source locations of every signature with extractable gene information (63 of 64 papers; {plab('data5')}), cohort-independence flags, reporting-quality ratings and adjudications, the protocol deviation log and all result tables are provided in Appendix S1 and {drng({plab(f'data{i}') for i in range(1, 6)})}; the gene-level attribution and the component-level results in the ICI cohorts of the component protocol are in {plab('fattr')} and {plab('fici')}. "
      'The analysis protocol and the component protocol with its execution log (both written in Chinese) are available to editors and reviewers on request. '
      'All analysis code (R 4.6.0 and Python) is at https://github.com/ocean6316/bladder-immune-signature-benchmark (private during peer review; access for editors and reviewers on request; public without restriction from the date of publication). '
      'The code, protocols and data files will be archived at Zenodo on publication under the reserved DOI 10.5281/zenodo.23132808. '
      'Full texts of the included papers are not redistributed because of copyright; every paper is identified by PMID.')
    H('Author contributions'); P(credit)
    H('Acknowledgements'); P(MO_AI_ACK)
    H('Funding sources and disclosure of conflicts of interest'); P(fund + ' The authors declare no conflict of interest.')
elif JTM and not PLOS:   # JTM：Declarations 的小標全部要有，不適用寫 Not applicable（PLOS：經費、利益衝突、資料可得性、作者貢獻填在投稿系統）
    def rf(*ks): return compress([num(k) for k in ks])
    H('Declarations')
    H('Ethics approval and consent to participate', 2)
    P('All data were publicly available and de-identified, and informed consent and ethics approval had been obtained in the original studies, as stated in their publications. '
      'This secondary analysis was exempt from institutional review board review under Article 5, Paragraph 1 of the Human Subjects Research Act of Taiwan and the Ministry of Health and Welfare announcement "Scope of Human Subjects Research Exempt from Review by an Ethics Review Committee" (Wei-Shu-Yi-Zi No. 1010265075, 5 July 2012).')
    H('Consent for publication', 2); P('Not applicable.')
    H('Availability of data and materials', 2)
    P(f"All expression and clinical data analysed in this study are publicly available: TCGA-BLCA (UCSC Xena GDC hub and the TCGA Pan-Cancer Clinical Data Resource) {rf('DATA_XENA', 'Liu 2018')}, Gene Expression Omnibus accessions GSE13507, GSE31684, GSE32894, GSE48075, GSE176307 and GSE87304 {rf('DATA_GSE13507', 'DATA_GSE31684', 'DATA_GSE32894', 'DATA_GSE48075', 'DATA_GSE176307', 'DATA_GSE87304')}, ArrayExpress E-MTAB-4321 (UROMOL) {rf('DATA_EMTAB4321')} and the IMvigor210CoreBiologies R package {rf('DATA_IMVIGOR')}. "
      f"The genes, coefficients and source locations of every signature with extractable gene information (63 of 64 papers; Additional file {AF['data5']}), cohort-independence flags, reporting-quality ratings and adjudications, the protocol deviation log and all result tables are provided in Additional files {rng([AF['si']] + DATA_AF)}; the gene-level attribution and the component-level results in the ICI cohorts of the component protocol are in Additional files {AF['fattr']} and {AF['fici']}. The analysis protocol and the component protocol with its execution log (both written in Chinese){', the data-extraction template, the reporting-quality rating protocol, all LLM prompts' if HG else ''} and code are available to editors and reviewers on request, and all of these materials will be archived at Zenodo on publication under the reserved DOI 10.5281/zenodo.23132808. "
      'Full texts of the included papers are not redistributed because of copyright; every paper is identified by PMID.')
    P('Project name: bladder-immune-signature-benchmark. Project home page: https://github.com/ocean6316/bladder-immune-signature-benchmark (private during peer review; access for editors and reviewers on request, public on publication). '
      'Archived version: reserved DOI 10.5281/zenodo.23132808, to be released on publication. Operating system: platform independent. Programming languages: R 4.6.0 and Python. '
      f'Other requirements: package versions listed in Additional file {AF["si"]}: Supplementary Methods. License: MIT. Any restrictions to use by non-academics: none.')
    H('Competing interests', 2); P('The authors declare that they have no competing interests.')
    H('Funding', 2); P(fund)
    H("Authors' contributions", 2); P(credit)
    H('Acknowledgements', 2); P(MO_AI_ACK if HG else 'Not applicable.')
if not (CCR or JTM): H('Data availability')
if not (CCR or JTM): P(cite(DATA_AV))
if not (CCR or JTM): H('Code availability'); P(CODE_AV)

# ---- References
H('References')

# ---- 聲明
ai_ack = ('Large language model tools were used under the first author\'s direction as described in Methods (Use of AI-assisted tools) and in the Supplementary Methods, which give the tools, versions and full prompts; '
          'the first author reviewed all outputs, and the authors take full responsibility for the content of this publication.')


# 參考文獻現在寫入（圖說不含引用 key；若有會在 cite 時加入 order）
NFIG = 5 if HG else 7 if CBMX else 8   # CBM：Fig. 8 移到補充資料
legend_texts = {} if (PLOS or DO) else {n: (leg[n][0], cite(retable(' '.join(leg[n][1:])))) for n in range(1, NFIG + 1)}
if HG and not DO:   # HG：熱圖欄名下的結局縮寫在圖說定義（同 JTM 版 B3）
    t2, b2 = legend_texts[2]; legend_texts[2] = (t2, b2 + ' Endpoints (under cohort names): OS, overall survival; DSS, disease-specific survival; CSS, cancer-specific survival; PFS, progression-free survival.')   # 圖說 ≤ 300 字（PFS 定義見 Methods）
if JTM and not (PLOS or HG):   # Table 1 改為精簡版，Fig. 5 的 BH 結果改指完整表
    t5, b5 = legend_texts[5]; assert 'results are given in Table 1.' in b5
    legend_texts[5] = (t5, b5.replace('results are given in Table 1.', 'results are given in ' + supp('{ST:repro}') + '.'))
    t3, b3 = legend_texts[3]   # 2026-11-09 投稿前核對 B3：圖上欄標的結局縮寫在圖說定義（使用者同意）
    legend_texts[3] = (t3, b3 + ' Endpoints under the cohort names: OS; DSS, disease-specific survival; CSS, cancer-specific survival; PFS, progression-free survival (progression to muscle-invasive disease).')
if (CCR or JTM) and not (PLOS or HG):   # AACR：縮寫首次出現要寫全名（Fig. 6 圖說的療效分類）；JTM 同樣要求
    legend_texts = {n: (t, b.replace('(CR/PR versus SD/PD)', '(complete or partial response [CR/PR] versus stable or progressive disease [SD/PD])')) for n, (t, b) in legend_texts.items()}
for i, k in enumerate(order, 1):
    p = doc.add_paragraph(); r = p.add_run(f'{i}. ' + ref_text(refs[k]['text'])); r.font.size = Pt(11); p.alignment = WD_ALIGN_PARAGRAPH.LEFT
if not JTM:
    H('Acknowledgments' if CCR else 'Acknowledgements'); P(fund + ' ' + ai_ack)
    H('Author contributions'); P(credit)
    H('Competing interests'); P('The authors declare no competing interests.')

FAC_DESC = {'fattr': 'Cell-source attribution of every gene in the 43 signatures with additive scores. Columns: signature_id and pmid; gene, as published, and gene_used, the symbol matched in the expression data; coefficient; attribution, the cell source assigned to the gene, or nonspecific or not_detected; top_class, the cell class with the highest mean expression in the single-cell reference (blank for genes not detected or assigned to proliferation by meta-PCNA priority); share, the share of top_class in the mean expression of the gene summed over classes; log2fc, log2 fold change of top_class against the other classes; component, the component the gene entered (a named cell source with at least two genes, otherwise residual).',
            'fici': 'Component-level results for the 24 applicable signatures in IMvigor210 and GSE176307; hypothesis-generating, not used for any judgement. The column table gives the part of the file: models, Cox models for overall survival (model M0, full-score model; M1, each component alone; M2, joint model; term, the full score S or a component; hr_sd, hr_lo and hr_hi, HR per SD with 95% CI; variant, without covariates or adjusted for ECOG performance status); summary, one row per signature, cohort and variant (m0_hr_sd, full-score HR; lrt_p, joint versus full-score model; n_m2_nominal and n_m1_nominal, components with p < 0.05; opposing-component criteria); response, logistic models for objective response (or_sd, odds ratio per SD); counts, numbers of nominally significant tests against the number expected by chance. layer, group A or B; K, number of components; used_in_original, whether the original paper had used the cohort.'}
if HG: FAC_DESC['fici'] = FAC_DESC['fici'].replace('layer, group A or B;', 'layer, group A (at least two named cell-source components) or group B (one named component and a residual component);')   # 審查 B8
# ---- Figure legends 與圖
if CBMX: doc.add_page_break()   # CBM／MolOnc：圖說另頁
if not (PLOS or DO): H('Figure legends' if CBMX else 'Figure titles and legends' if JTM else 'Figure legends')
for n in ([] if (PLOS or DO) else range(1, NFIG + 1)):
    t, b = legend_texts[n]
    p = P(align=WD_ALIGN_PARAGRAPH.JUSTIFY); p.add_run(f'Figure {n}. {t}' if CBM else f'Fig. {n}. {t}' if JTM else f'Fig. {n} | {t}').bold = True; p.add_run(' ' + b)
if PLOS:   # PLOS：圖已嵌入正文；另存 Fig1–Fig8 供系統上傳；正文最後列 Supporting information 說明
    os.makedirs(os.path.join(NC, 'figures'), exist_ok=True)
    for n in range(1, 9): shutil.copy(os.path.join(FIGDIR, figfiles[n]), os.path.join(NC, 'figures', f'Fig{n}.png'))
    H('Supporting information')
    PL_DESC = {'si': ('Supplementary information', f'Supplementary methods (search strategy and screening, additional methodological details, the component protocol, software versions, AI-assisted tools with full prompts), Figs S1–S{len(SF_N)} and Tables S1–S{len(ST_N)}.'),
               'checklists': ('Reporting checklists', 'Completed PRISMA 2020 and TRIPOD+AI checklists.'),
               'data1': ('Performance of all signatures', 'Performance of 60 signatures in the five prognostic cohorts (GSE31684, GSE48075, GSE32894, GSE13507 and UROMOL) under both scoring versions. In the eligible_main column, the four combinations of Jiang 2020 (32884943), a duplicate of Tang 2020 (32763782) removed from the main analysis, are still flagged; excluding them leaves the 129 main-analysis combinations per scoring version.'),
               'data2': ('Reporting-quality scores', 'Reporting-quality ratings and adjudicated scores for the 55 papers with complete coefficients.'),
               'data3': ('Signature genes and core genes', 'All 460 genes in the signatures, with counts and directions; 39 appear in at least three signatures.'),
               'data4': ('Concordance sensitivity analyses', 'Sensitivity analyses of concordance between signatures and of the core genes.'),
               'data5': ('Signature genes and coefficients', 'Genes, coefficients and source locations of every signature with extractable gene information (63 of 64 papers).')}
    PL_ORDER = sorted(PL_LAB, key=lambda k: (0 if k == 'si' else 1 if k == 'checklists' else 2, int(PL_LAB[k][1:].split()[0]) if PL_LAB[k].endswith('Data') else 0))
    PL_FILES = {}
    for k in PL_ORDER:
        ttl, dsc = PL_DESC[k] if k in PL_DESC else ({'fattr': 'Gene attribution for the component protocol', 'fici': 'Component-level results in the ICI cohorts'}[k], FAC_DESC[k])
        p = P(align=WD_ALIGN_PARAGRAPH.LEFT); p.add_run(f'{PL_LAB[k]}. {ttl}.').bold = True; p.add_run(' ' + dsc); PL_FILES[k] = p
elif CBMX:   # CBM／MolOnc：圖另檔上傳；正文最後列補充檔說明
    os.makedirs(os.path.join(NC, 'figures'), exist_ok=True)
    for n in range(1, NFIG + 1): shutil.copy(os.path.join(FIGDIR, figfiles[n]), os.path.join(NC, 'figures', f'Figure_{n}.png'))
    CBM_DESC = {'si': ('Supplementary Materials', f'Supplementary methods (search strategy and screening, additional methodological details, the component protocol, software versions, AI-assisted tools with full prompts), Figures S1–S{len(SF_N)}, Tables S1–S{len(ST_N)} and the completed PRISMA 2020 and TRIPOD+AI checklists.'),
                'data1': ('Performance of all signatures', 'Performance of 60 signatures in the five prognostic cohorts (GSE31684, GSE48075, GSE32894, GSE13507 and UROMOL) under both scoring versions. In the eligible_main column, the four combinations of Jiang 2020 (32884943), a duplicate of Tang 2020 (32763782) removed from the main analysis, are still flagged; excluding them leaves the 129 main-analysis combinations per scoring version.'),
                'data2': ('Reporting-quality scores', 'Reporting-quality ratings and adjudicated scores for the 55 papers with complete coefficients.'),
                'data3': ('Signature genes and core genes', 'All 460 genes in the signatures, with counts and directions; 39 appear in at least three signatures.'),
                'data4': ('Concordance sensitivity analyses', 'Sensitivity analyses of concordance between signatures and of the core genes.'),
                'data5': ('Signature genes and coefficients', 'Genes, coefficients and source locations of every signature with extractable gene information (63 of 64 papers).'),
                'fattr': ('Gene attribution for the component protocol', FAC_DESC['fattr']), 'fici': ('Component-level results in the ICI cohorts', FAC_DESC['fici'])}
    if MO: CBM_DESC['si'] = ('Supplementary methods, figures, tables and reporting checklists', CBM_DESC['si'][1].replace('Figures S1', 'Figs S1'))
    H('Supporting information' if MO else 'Supplementary materials')
    for k in sorted(CBM_DESC, key=lambda k: 0 if k == 'si' else dnum(PL_LAB[k])):
        ttl, dsc = CBM_DESC[k]; p = P(align=WD_ALIGN_PARAGRAPH.LEFT); p.add_run(f'{PL_LAB[k]}. {ttl}.' if (k != 'si' or MO) else f'{ttl}.').bold = True; p.add_run(' ' + dsc)
elif JTM:   # JTM：圖分開上傳，正文只放標題與圖說；這裡接補充檔清單
    os.makedirs(os.path.join(NC, 'figures'), exist_ok=True)
    for n in range(1, NFIG + 1):
        shutil.copy(os.path.join(FIGDIR, figfiles[n]), os.path.join(NC, 'figures', f'Figure_{n}.png'))
        if HG: shutil.copy(os.path.join(FIGDIR, figfiles[n][:-4] + '.pdf'), os.path.join(NC, 'figures', f'Fig{n}.pdf' if DO else f'Figure_{n}.pdf'))   # HG：建議上傳向量 PDF
    H('Additional files')
    AF_LIST = [(AF['si'], 'pdf', 'Supplementary methods, figures and tables', '@@SI@@'),
               (AF['data1'], 'csv', 'Performance of all signatures', 'Performance of 60 signatures in the five prognostic cohorts (GSE31684, GSE48075, GSE32894, GSE13507 and UROMOL) under both scoring versions.'),
               (AF['data2'], 'csv', 'Reporting-quality scores', 'Reporting-quality ratings and adjudicated scores for the 55 papers with complete coefficients.'),
               (AF['data3'], 'csv', 'Signature genes and core genes', 'All 460 genes in the signatures, with counts and directions; 39 appear in at least three signatures.'),
               (AF['data4'], 'csv', 'Concordance sensitivity analyses', 'Sensitivity analyses of concordance between signatures and of the core genes.'),
               (AF['data5'], 'csv', 'Signature genes and coefficients', 'Genes, coefficients and source locations of every signature with extractable gene information (63 of 64 papers).'),
               (AF['checklists'], 'pdf', 'Reporting checklists', 'Completed PRISMA 2020 and TRIPOD+AI checklists.'),
               (AF['fattr'], 'csv', 'Gene attribution for the component protocol', FAC_DESC['fattr']),
               (AF['fici'], 'csv', 'Component-level results in the ICI cohorts', FAC_DESC['fici'])]
    af_paras = {}
    AF_LIST = [(n_, f'Additional file {n_} ({ext.upper()})' if HG else f'Additional file {n_}.{ext}', ttl, desc) for n_, ext, ttl, desc in sorted(AF_LIST)]
    for n_, fname, ttl, desc in AF_LIST:
        p = P(align=WD_ALIGN_PARAGRAPH.LEFT); p.add_run(fname).bold = True; p.add_run(f'. {ttl}. {desc}'); af_paras[n_] = p
else:
    for n in range(1, 9):
        doc.add_page_break()
        doc.add_paragraph().add_run().add_picture(os.path.join(FIGDIR, figfiles[n]), width=Cm(16))
        P(f'Fig. {n}', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT)

if JTM and not PLOS and not DO:   # DO：Table 1 已就地插入；JTM：表標題在表上、註在表下；Table 1 只列重現或部分重現的 4 個 signature，數值直接取自完整表
    jtm_table(1)
    if not (CBMX or HG): jtm_table(2)   # HG：ICI 表為補充表（icitab）   # CBM：Table 2 移到補充資料（Table S，見 icitab）
if PLOS or CBMX: pass
elif JTM:
    desc = (f'Supplementary methods (search strategy and screening, additional methodological details, the component protocol, software versions, AI-assisted tools with versions, human roles and verification), Figs. S1–S{len(SF_N)} and Tables S1–S{len(ST_N)}.' if HG else f'Supplementary methods (search strategy and screening, additional methodological details, the component protocol, software versions, AI-assisted tools with full prompts), Figs. S1–S{len(SF_N)} and Tables S1–S{len(ST_N)}.')
    if HG: ST_TITLES = [None] * len(ST_N)   # HG：逐表標題在組完 SI 後由表上方標題填入（見文末）
    assert len(ST_TITLES) == len(ST_N)
    if not HG: desc += ' ' + '; '.join(f'Table S{i}, {t_}' for i, t_ in enumerate(ST_TITLES, 1)) + '.'   # 2026-11-11 技術檢查：正文逐表標題
    af_paras[AF['si']].add_run(' ')
    for rr in af_paras[AF['si']].runs:
        if '@@SI@@' in rr.text: rr.text = rr.text.replace('@@SI@@', desc)
else:
    for new_n, i in DISPLAY_TABLE.items():
        t = copy.deepcopy(tdoc.tables[i]._tbl); relabel_tbl(t, f'Table {i + 1}.', f'Table {new_n} |')
        landscape()
        body.insert(len(body) - 1, t)

def figdot(d, skip=()):   # PLOS：圖的標記寫成 Fig 1、Figs 2 and 3、Fig S1（無句點）
    n_ = 0
    for tn in d.element.body.iter(qn('w:t')):
        if tn.text and id(tn) not in skip:
            x = re.sub(r'\b(Figs?)\.(?= ?S?\d)', r'\1', tn.text)
            if x != tn.text: tn.text = x; n_ += 1
    return n_
if PLOS: print('Fig. → Fig (manuscript)', figdot(doc))
def figword(d, skip=()):   # CBM：圖的標記寫成 Figure 1、Figures 2 and 3、Figure S1（依期刊已刊文章）
    n_ = 0
    for tn in d.element.body.iter(qn('w:t')):
        if tn.text and id(tn) not in skip:
            x = re.sub(r'\bFigs\.(?= ?S?\d)', 'Figures', tn.text); x = re.sub(r'\bFig\.(?= ?S?\d)', 'Figure', x)
            if x != tn.text: tn.text = x; n_ += 1
    return n_
CITE_RE = re.compile(r' ?\[(\d+(?:–\d+)?(?:, \d+(?:–\d+)?)*)\]')
def supcite(d):   # CBM：文獻編號改為上標（依期刊已刊文章：…cells1 and…；標點前），只處理正文段落
    n_ = 0
    for p_ in d.paragraphs:
        for r_ in list(p_.runs):
            if not CITE_RE.search(r_.text or ''): continue
            parts = CITE_RE.split(r_.text); r_.text = parts[0]; anchor = r_._r
            for i_, seg in enumerate(parts[1:], 1):
                if not seg: continue
                nr = copy.deepcopy(r_._r);
                for t_ in nr.findall(qn('w:t')): nr.remove(t_)
                t_ = OxmlElement('w:t'); t_.text = seg.replace(' ', '') if i_ % 2 else seg; t_.set(qn('xml:space'), 'preserve'); nr.append(t_)
                if i_ % 2:
                    rpr = nr.find(qn('w:rPr'))
                    if rpr is None: rpr = OxmlElement('w:rPr'); nr.insert(0, rpr)
                    va = OxmlElement('w:vertAlign'); va.set(qn('w:val'), 'superscript'); rpr.append(va); n_ += 1
                anchor.addnext(nr); anchor = nr
    return n_
if CBM: print('Fig. → Figure (manuscript)', figword(doc), '| superscript citations', supcite(doc))
if MO:   # MolOnc：Introduction 到 Conclusions 的章節編號 1.、1.1（摘要與聲明各節不編號）
    NUMBERED = ['Introduction', 'Materials and methods', 'Results', 'Discussion', 'Conclusions']; h1n = h2n = 0; on = False
    for p_ in doc.paragraphs:
        sn = p_.style.name
        if sn == 'Heading 1':
            on = p_.text in NUMBERED
            if on: h1n += 1; h2n = 0; p_.runs[0].text = f'{h1n}. ' + p_.runs[0].text
        elif sn == 'Heading 2' and on:
            h2n += 1; p_.runs[0].text = f'{h1n}.{h2n}. ' + p_.runs[0].text
    assert h1n == 5, h1n
    print('numbered sections', h1n)
out = os.path.join(NC, f'Manuscript_{OUT[0]}_draft_{OUT[1]}.docx')
if DO: do_relabel(doc)
tmp = os.path.join(tempfile.gettempdir(), 'nc_ms_tmp.docx'); set_props(doc); doc.save(tmp); shutil.copy(tmp, out)
os.makedirs(os.path.join(NC, 'references'), exist_ok=True)
with open(os.path.join(NC, 'references', f'reference_order_{OUT[0]}_{OUT[1]}.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.writer(f); w.writerow(['n', 'key', 'pmid']); [w.writerow([i, k, refs[k]['pmid']]) for i, k in enumerate(order, 1)]

# ================= Supplementary Information =================
si = new_doc(line_no=False); sbody = si.element.body
HG_GLOSSARY = ('Terms used in this file. The supplementary tables and figures keep several labels from the analysis protocol. '
               'N1, N2 and N3 are the equal-weight, primary (coefficient-preserving) and candidate-pool random-gene-set nulls of the main text. '
               'Scope-consistent cohorts, also called the primary layer, are the eligible cohorts of the main text, that is, independent cohorts matching the population claimed by the signature (its claimed scope); the MIBC layer comprises the two MIBC cohorts. '
               'The transportability cohort is the NMIBC cohort UROMOL. '
               'Tiers refer to coefficient availability: the complete-coefficient tier and the approximate tier (approximated signatures). '
               'The core and recovery sets are the screened records with and without an immune signature named in the title. '
               'H1 to H4 are the hypotheses defined in Methods, and Step numbers in the deviation log refer to the analysis steps of the protocol. '
               'Cells are signature–cohort combinations; the center version is the centring-only scoring of the main text; GSE13507_all is GSE13507 with all patients; '
               'machine labels in the tables (for example zscore, weighted_linear and not_reproduced) correspond to the terms of the main text (z-score scoring, weighted linear score, not reproduced). '
               'Protocol section and version numbers (for example plan Section 1 or version 6.9) refer to the analysis protocol and the component protocol, which are available to editors and reviewers on request. '
               'The independent reviews mentioned in this file (of the draft plan, step reports, the component protocol and the manuscript) and the spot check of parsed reported metrics were carried out by separate LLM instances (section 5).')
HG_CAP = {'Reproducibility of complete-coefficient signatures in scope-consistent independent cohorts': 'Reproducibility of complete-coefficient signatures in eligible independent cohorts',
          'Reproduction counts across 48 built-in settings with N2 chance calibration': 'Reproduction counts across 48 alternative settings, with chance calibration by random gene sets',
          'in IMvigor210 and GSE176307 (main set)': 'in IMvigor210 and GSE176307 (signatures independent of each cohort)',
          'ICI analyses under alternative scoring versions and tiers': 'ICI analyses under alternative scoring versions and coefficient availability',
          'Robustness of H1 and H2 to one-at-a-time changes in the analysis': 'Robustness of the primary conclusions to one-at-a-time changes in the analysis'}   # HG：補充表標題（正文 Additional file 說明也列出）改白話
HG_SIFIX = [('#N/A 4;', 'missing 4;'),   # Table S2：GSE87304 分期欄的試算表殘留與缺失數（審查 B12）
            ('age 5; sex 305; Tstage 0', 'age 5; sex 305; Tstage 4'),
            ('age 0; sex 0; stage 0; Tstage 0; grade 0; EORTC 0; BCG 0', 'age 0; sex 0; stage 0; Tstage 3; grade 0; EORTC 0; BCG 0'),   # UROMOL：T 欄 missing 3
            (' Per-metric results are in results/step7_summary_20260929.csv.', ''),   # Table S16（B9）
            ('typesetting or extraction error to be confirmed against the original', 'probable typographical error in the original'),   # Table S18（B10）
            ('Gap AUC with the same time point).', 'Gap AUC with the same time point, or, for a single reported AUC without a time point, with the mean of the re-computed 1-, 3- and 5-year AUCs; the reported 1/3/5-year columns are then blank).'),   # Table S5（B11；02a 第 48 行）
            ('; not applicable to gene-pair and gene-set models.', '; for gene-pair models it was computed gene by gene with the coefficient of the pair and is not interpretable, and it is not applicable to the gene-set model.'),
            ('Reverse: Uno C below the N2 5th percentile.', 'Reverse: Uno C below the N2 5th percentile. For the gene-set signature (Yi 2022), N2 columns refer to N1.'),   # Table S7（C14）
            ('q1 is tied to the scoring tier and was described only.', 'q1 (every gene\'s coefficient printed as a number) is tied to the scoring tier and was described only; complete-coefficient signatures could fail it, for example when coefficients were read from figure bars without printed values or the score was an unweighted gene set.')]   # Table S17（C7；評分規範 q1）
HG_SIFIX_HIT = {}
def SP(text='', bold=False, size=None, align=WD_ALIGN_PARAGRAPH.JUSTIFY):
    p = si.add_paragraph(); r = p.add_run(text); r.bold = bold
    if size: r.font.size = Pt(size)
    p.alignment = align; return p
SP('S1 Text. Supplementary information' if PLOS else 'Supplementary Materials' if CBM else 'Appendix S1. Supplementary methods, figures, tables and reporting checklists' if MO else f'Additional file {AF["si"]}: Supplementary Information' if JTM else 'Supplementary Information', bold=True, size=16, align=WD_ALIGN_PARAGRAPH.LEFT)
SP(title, align=WD_ALIGN_PARAGRAPH.LEFT)
if CB or CCR or JTM:   # Communications Biology／CCR／JTM：SI 第一頁要有標題與全部作者
    SP(', '.join(a['name'] for a in aus), align=WD_ALIGN_PARAGRAPH.LEFT)
if PLOS: SP('Contents: Supplementary Methods; Figs S1–S%d; Tables S1–S%d. %s are provided as separate CSV files.' % (len(SF_N), len(ST_N), ', '.join(sorted((v for v in PL_LAB.values() if v.endswith('Data')), key=lambda v: int(v[1:].split()[0])))), align=WD_ALIGN_PARAGRAPH.LEFT)
elif MO: SP('Contents: Supplementary Methods; Figs S1–S%d; Tables S1–S%d; Reporting checklists (PRISMA 2020 and TRIPOD+AI, at the end of this file). Data S1–S7 are provided as separate CSV files.' % (len(SF_N), len(ST_N)), align=WD_ALIGN_PARAGRAPH.LEFT)
elif CBM: SP('Contents: Supplementary Methods; Figures S1–S%d; Tables S1–S%d; Reporting checklists (PRISMA 2020 and TRIPOD+AI, at the end of this file). %s are provided as separate CSV files.' % (len(SF_N), len(ST_N), 'Supplementary Data 1–7'), align=WD_ALIGN_PARAGRAPH.LEFT)
elif JTM: SP('Contents: Supplementary Methods; Figs. S1–S%d; Tables S1–S%d. Additional files %s are provided as separate CSV files.' % (len(SF_N), len(ST_N), rng(DATA_AF + [AF['fattr'], AF['fici']])), align=WD_ALIGN_PARAGRAPH.LEFT)
else: SP('Contents: Supplementary Methods; Supplementary Figs. 1–%d; Supplementary Tables 1–%d. Supplementary Data 1–5 are provided as separate CSV files.' % (len(SF_N), len(ST_N)), align=WD_ALIGN_PARAGRAPH.LEFT)

si.add_heading('Supplementary Methods', 1)
# (1) 檢索與篩選、(2) 軟體版本：沿用 CSBJ 補充方法的文字（17b）
src17b = open(os.path.join(R, 'scripts', '17b_assemble_supplement.py'), encoding='utf-8').read()
blk = src17b[src17b.index("H('1. Search strategy and screening', 2)"):src17b.index("H('3. AI-assisted tools")]
s1 = re.findall(r"^ '(.+?)',?$|^ '(.+?)'\]:$", blk, re.M)
sec1 = [a or b for a, b in s1]
si.add_heading('1. Search strategy and screening', 2)
for t in sec1:
    if HG: t = t.replace(' The two included papers published in journals with high retraction rates were checked in PubMed for retraction notices or expressions of concern on 20 September 2026; none were found.', '')   # 審查 C11：第 2 節 Data extraction checks 已有
    if MO or HG: t = t.replace('The first author decided to include the class of conditional records as a whole,', 'The first author reviewed each conditional record individually and included all of them,')   # 2026-11-21 B1：使用者確認逐篇審閱，與正文 2.2 一致
    SP(t.replace('\\"', '"'))
si.add_heading('2. Additional methodological details', 2)
if HG: SP(HG_GLOSSARY)
for line in open(os.path.join(NC, 'supplementary', 'SI_Methods_additional_v5_20261124.md' if HG else 'SI_Methods_additional_v4_20261011.md'), encoding='utf-8').read().split('\n'):
    if line.startswith('# ') or line.startswith('Text moved') or not line.strip(): continue
    if line.startswith('## '): si.add_heading(line[3:], 3); continue
    SP(line)
SN = 3
if JTM:   # 2026-11-08：成分計畫（路線 F）的補充方法；{ST:}／{AF:} 在 SI 內直接寫成 Table Sn／Additional file n
    si.add_heading('3. Component protocol', 2); SN = 4
    for line in open(os.path.join(NC, 'supplementary', 'SI_Methods_component_protocol_v3_20261108.md'), encoding='utf-8').read().split('\n'):
        if line.startswith('# ') or line.startswith('Source:') or not line.strip(): continue
        if line.startswith('## '): si.add_heading(line[3:], 3); continue
        line = re.sub(r'\{ST:(\w+)\}', lambda m: f'Table S{ST_N[m.group(1)]}', line)
        SP(re.sub(r'\{AF:(\w+)\}', lambda m: afl(m.group(1)), line))
si.add_heading(f'{SN}. Software and package versions', 2)
SP(re.search(r"P\('(R 4\.6\.0 \(2026-04-24\).+?)'\)", src17b).group(1))
si.add_heading(f'{SN + 1}. AI-assisted tools, versions, human roles and verification' if HG else f'{SN + 1}. AI-assisted tools, versions and full prompts', 2)
# NC 技術檢查要求 SI 全英文：prompt 改讀英譯版（2026-10-15）
DEV_NEUTRAL = [('According to the CSBJ submission instructions', 'According to journal submission instructions'), ('`CSBJ_submission/supplementary/', '`submission/supplementary/'),
               ('Manuscript reformatted for Nature Communications:', 'Manuscript reformatted to a journal format:'), ('Nature Communications reformatting', 'Journal reformatting'),
               ('Nature Portfolio policy on AI use', 'Journal policy on AI use')]
def neutral_dev(s):   # JTM：偏離紀錄只把先前期刊名改為中性說法，內容不動
    for a, b in DEV_NEUTRAL: s = s.replace(a, b)
    assert not re.search(r'CSBJ|Nature|Communications Biology|Clinical Cancer Research', s), s[:80]
    return s
def fit_tbl(t, maxw):   # JTM：複製來的固定欄寬表若超過版面寬（twips），欄寬按比例縮到版面內（2026-11-09 投稿前核對 A1：6 張寬表被裁切）
    grid = t.find(qn('w:tblGrid')); cols = grid.findall(qn('w:gridCol')) if grid is not None else []
    tot = sum(int(g.get(qn('w:w'))) for g in cols)
    rows = [[c for c in tr.findall(qn('w:tc'))] for tr in t.findall(qn('w:tr'))]
    rmax = max((sum(int(w.get(qn('w:w'))) for c in r for w in c.findall(qn('w:tcPr') + '/' + qn('w:tcW')) if w.get(qn('w:type')) in (None, 'dxa')) for r in rows), default=0)
    fg, fc = maxw / max(tot, 1), maxw / max(rmax, 1)   # 格線與儲存格寬各自縮放（兩者總和可能不同）
    if fg >= 1 and fc >= 1: return 1.0
    if fg < 1:
        for g in cols: g.set(qn('w:w'), str(int(int(g.get(qn('w:w'))) * fg)))
    if fc < 1:
        for w in t.iter(qn('w:tcW')):
            if w.get(qn('w:type')) in (None, 'dxa'): w.set(qn('w:w'), str(int(int(w.get(qn('w:w'))) * fc)))
    f = (round(fg, 3), round(fc, 3))
    pr = t.find(qn('w:tblPr'))
    for tag in ('w:tblW', 'w:tblInd'):
        e = pr.find(qn(tag))
        if e is not None: pr.remove(e)
    if fg < 0.3:   # 欄寬原本依內容長度設定、縮放後窄欄會被擠成一字一行（Table S2）：改為表寬 100%、依內容自動調整
        lay = pr.find(qn('w:tblLayout'))
        if lay is not None: lay.set(qn('w:type'), 'autofit')
        tw = OxmlElement('w:tblW'); tw.set(qn('w:w'), '5000'); tw.set(qn('w:type'), 'pct'); st_ = pr.find(qn('w:tblStyle')); (st_.addnext(tw) if st_ is not None else pr.insert(0, tw))   # 依 schema 順序放在 tblStyle 之後
    return f
FIT_LOG = []
mdai = open(os.path.join(NC, 'supplementary', 'Supplementary_Methods_S1_AI_use_EN_v5_20261124.md' if HG else 'Supplementary_Methods_S1_AI_use_EN_v3_20261121.md' if MO else 'Supplementary_Methods_S1_AI_use_EN_v2_20261108.md' if JTM else 'Supplementary_Methods_S1_AI_use_EN_v1_20261015.md'),   # JTM v2：補成分計畫列、刪另一研究的描述
     encoding='utf-8').read().split('\n')
in_code, code, cur_tbl = False, [], None
TMPDIR_RE = re.compile(r'C:\\Users\\[^\\]+\\AppData\\Local\\Temp\\[^\s`\'"|)]*')
for line in mdai:
    if line.startswith('# Supplementary Methods S1'): continue
    line = TMPDIR_RE.sub('<local temporary folder>', line)   # 不公開本機暫存路徑
    if line.startswith('| Adjudication of rating disagreements |'):   # NC：改由兩位作者人工裁定（使用者 2026-10-04 決定）
        line = ('| Adjudication of rating disagreements (earlier version, superseded) | Claude Opus 5.5 (aware of reproducibility results) | 3 Oct | '
                'Replaced on 8 Oct by independent adjudication by two authors (C.-K.C. primary, H.-H.C. secondary); retained for comparison only | '
                'Agreement with the human adjudication reported in the Supplementary Tables |')
    if line.startswith('```'):
        if in_code: p = si.add_paragraph(); r = p.add_run('\n'.join(code)); r.font.name = 'Consolas'; r.font.size = Pt(7.5); code = []
        in_code = not in_code; continue
    if in_code: code.append(line); continue
    if line.startswith('#'): si.add_heading(line.lstrip('#').strip(), 3); cur_tbl = None; continue
    if line.startswith('|'):
        cells = [c.strip() for c in line.strip('|').split('|')]
        if set(''.join(cells)) <= set('-: '): continue
        if cur_tbl is None or len(cells) != len(cur_tbl.columns): cur_tbl = si.add_table(rows=0, cols=len(cells)); cur_tbl.style = 'Table Grid'
        row = cur_tbl.add_row().cells
        for c, v in zip(row, cells):
            c.text = v.replace('`', '')
            for pr in c.paragraphs:
                for rr in pr.runs: rr.font.size = Pt(7.5)
        continue
    cur_tbl = None
    if line.strip(): SP(line.replace('`', '').replace('Section 2.16', 'Methods (Use of AI-assisted tools)').replace('Supplementary Methods (search and selection)', 'Supplementary Methods, section 1'))

# 補充圖
si.add_page_break(); si.add_heading('Supplementary Figures', 1)
sleg_src = open(os.path.join(R, 'results', 'figures', 'supplement', 'Supplementary_legends_20261003.md'), encoding='utf-8').read()
sleg = {k: (t, ' '.join(x.strip() for x in b.strip().split('\n') if x.strip())) for k, t, b in re.findall(r'\*\*Figure (S\d)\. (.+?)\*\*\n(.*?)(?=\n\*\*Figure S|\Z)', sleg_src, re.S)}
for key, n in sorted(SF_N.items(), key=lambda x: x[1]):
    f, src = SF_SRC[key]
    if src == 'hg':   # HG：PRISMA、報告品質、核心基因（12b 的 HG 版，圖說取 HG 圖說檔）
        path = os.path.join(FIGDIR, next(x for x in os.listdir(FIGDIR) if re.match(f'{f}_.*_20261003\\.png$', x)))
        t, b = HG_SFLEG[key][0], ' '.join(HG_SFLEG[key][1:])
    elif src == 'routeF':   # 成分計畫的虛擬面板分布（23e 產生）
        path = os.path.join(RF, f)
        t, b = ('Signatures with opposing components in 1,000 virtual panels.',
                '(A) Unmatched null, with genes drawn from the 12,834-gene pool. (B) Cell-source-matched null, with each component drawn from genes attributed to the same cell source. '
                f'Each virtual panel consisted of the i-th random gene set of each of the {sum(1 for _ in open(os.path.join(RF, "TableS_fcomp.csv"), encoding="utf-8")) - 1} evaluable signatures, scored and modelled as the signatures. '
                'Red line, observed count (0); dashed line, drawn just above the 95th percentile of the panel counts (1 under both nulls), which the observed count had to exceed for the hypothesis to be supported.')
    elif src == 8:   # CBM：原 Fig. 8（報告品質）
        path = os.path.join(FIGDIR, figfiles[8]); t, b = leg[8][0], ' '.join(leg[8][1:])
    elif src == 9:
        f9 = next(x for x in os.listdir(FIGDIR) if re.match(r'Figure9_.*_20261003\.png$', x))
        path = os.path.join(FIGDIR, f9); t, b = leg[9][0], lowpanel(' '.join(leg[9][1:]))   # 補充圖只有這張來自 12b（CB 版面板小寫），其餘沿用 CSBJ 補充圖（大寫）
    else:
        path = os.path.join(CS, 'supplementary', 'figures', f); t, b = sleg[src]
    si.add_paragraph().add_run().add_picture(path, width=Cm(16))
    p = SP(); p.add_run(f'Supplementary Fig. {n} | {t}').bold = True; p.add_run(' ' + retable(b) + ((' ' + SF_NOTES[key]) if key in SF_NOTES and not (HG and key == 'pctrank') else ''))
    si.add_page_break()

# 補充表
si.add_heading('Supplementary Tables', 1)
CAP_MOVED = []
sdoc = docx.Document(os.path.join(CS, 'supplementary', 'Supplementary_Tables_CSBJ_20261003.docx'))
for key, n in sorted(ST_N.items(), key=lambda x: x[1]):
    src = ST_SRC[key]
    if key == 'iciOS':   # ICI 世代 OS 校正 HR（05_ici.R 輸出，主要集：z-score、完整係數、原文未用該世代）
        sec = si.add_section(WD_SECTION.NEW_PAGE); sec.orientation = WD_ORIENT.LANDSCAPE
        sec.page_width, sec.page_height = si.sections[0].page_height, si.sections[0].page_width
        SP(f'Supplementary Table {n} | Overall survival under immune checkpoint inhibitor treatment: adjusted hazard ratio per standard deviation of each signature score in IMvigor210 and GSE176307 (main set)', bold=True, size=10, align=WD_ALIGN_PARAGRAPH.LEFT)
        ici = [r_ for r_ in csv.DictReader(open(os.path.join(R, 'results', 'step5_ici_20260929.csv'), encoding='utf-8'))
               if r_['main'] == 'TRUE' and r_['variant'] == 'zscore']
        ici.sort(key=lambda r_: (r_['cohort'], r_['signature_id']))
        tb = si.add_table(rows=1, cols=7); tb.style = 'Table Grid'
        for c, h in zip(tb.rows[0].cells, ['Cohort', 'Signature', 'PMID', 'n (OS)', 'OS Uno C', 'Adjusted HR per SD (95% CI)', 'p']): c.text = h
        def fnum(v, d=2):
            try: return f'{float(v):.{d}f}'
            except (TypeError, ValueError): return '–'
        for r_ in ici:
            cs = tb.add_row().cells
            vals = [r_['cohort'], r_['signature_id'].rsplit('_', 1)[0].replace('_', ' '), r_['pmid'], r_['n_os'], fnum(r_['os_uno_c'], 3),
                    f"{fnum(r_['os_hr'])} ({fnum(r_['os_hr_lo'])}–{fnum(r_['os_hr_hi'])})", fnum(r_['os_hr_p'], 3)]
            for c, v in zip(cs, vals): c.text = v
        for row in tb.rows:
            for c in row.cells:
                for pr in c.paragraphs:
                    for rr in pr.runs: rr.font.size = Pt(7.5)
        SP(('Cox regression with the score oriented as published (higher score = worse prognosis) and standardised within cohort;' if HG else 'Cox regression with the negative-oriented score standardised within cohort (higher score = worse prognosis, as published);') + ' covariates: immune-cell PD-L1 status and tumour mutational burden (TMB) in IMvigor210, TMB in GSE176307. IMvigor210: 76 patients without TMB were excluded, leaving 272 of 348 with OS. GSE176307: 87 patients. Signatures shown are complete-coefficient signatures whose original paper had not used the cohort (24 in IMvigor210, 50 in GSE176307). p values are unadjusted. Neither cohort includes untreated patients, so these associations describe prognosis within treated patients and not benefit from treatment.', size=8, align=WD_ALIGN_PARAGRAPH.LEFT)
        continue
    if key in ('fcomp', 'fsens', 'fpos'):   # 成分計畫（路線 F）的補充表：由 23e 的 CSV 直接建表
        rows_ = list(csv.reader(open(os.path.join(RF, f'TableS_{key}.csv'), encoding='utf-8')))
        RF_T = {'fcomp': f'Components and joint models of the {len(rows_) - 1} evaluable signatures in the component protocol',
                'fsens': 'Sensitivity versions of the component protocol',
                'fpos': 'Positive controls for the component criteria in IMvigor210'}
        RF_N = {'fcomp': 'Pooled one-stage Cox models stratified by cohort, with a binary stage variable with cohort-specific coefficients, in each signature\'s ' + ('eligible cohorts' if HG else 'scope-consistent independent cohorts') + '. '
                         'Full-score model, the full signature score; joint model, all component scores jointly; HR per SD of the pooled sample; LRT, likelihood-ratio test of the joint model against the full-score model; CI, confidence interval. '
                         'Group A, at least two named components; group B, one named component and a residual component; named components: lymphoid, myeloid, stromal, endothelial, tumour epithelial or proliferation; number of genes per component in parentheses (gene-level attribution in ' + afl('fattr') + '). '
                         'Opposing components: two components with HRs in opposite directions and both 95% CIs excluding 1 in the joint model, LRT p < 0.05 and no collinearity (|r| ≤ 0.7, variance inflation factor ≤ 5). '
                         'Partial opposition: opposite directions in the joint model without the significance requirement (a sensitivity version). Pooled Uno C as in the main analysis. '
                         + open(os.path.join(RF, 'TableS_fcomp_note.txt'), encoding='utf-8').read().strip(),
                'fsens': 'Each version changed one element of the main component analysis; version numbers follow the protocol, and version 6.9 did not apply to this study. '
                         'Null columns give the median, the percentile used for judgement (95th; 97.5th in version 6.16) and the maximum of the counts in 1,000 virtual panels; the hypothesis was supported when the observed count exceeded that percentile. '
                         'Robustness required agreement in at least 80% of applicable versions (13 versions for the unmatched null and 14 for the cell-source-matched null, of which at least 11 and 12 had to agree). Descriptive versions were not judged (–). '
                         + ('No signature met the full criteria for opposing components in any version; the row for the version requiring only opposite directions counts partial opposing components (2, below the panel 95th percentiles of 4 and 5).' if (PLOS or CBMX or HG)
                          else 'No signature met the criteria for opposing components in any version.'),   # 2026-11-13 PLOS：路線 F 提醒 6.13 列計的是部分對立數（JTM 修改稿待辦）
                'fpos': 'Overall survival in IMvigor210 (atezolizumab), stratified by prior platinum treatment (platinum-pretreated versus platinum-naive patients); components defined as in the original publications. The CD16/IL-15/IL-15RA score was proposed in the same IMvigor210 data, so this control shows that the criteria identify a published pair, not independent replication. Separate models, each component alone; joint model, both components jointly; full-score model, the summed composite score. '
                        'CD16/IL-15/IL-15RA, composite score of FCGR3A, IL15 and IL15RA expression; NK, natural killer; pan-F-TBRS, pan-fibroblast TGF-β response signature; tGE8, eight-gene T-effector signature; HR, hazard ratio; SD, standard deviation; LRT, likelihood-ratio test; VIF, variance inflation factor. '
                        'For pan-F-TBRS and tGE8, which have no common summed score, the likelihood-ratio criterion was not assessed and only the opposing-pair and collinearity criteria were judged. '
                        'Neither pair entered any denominator of the component protocol. Normalisation (variance-stabilised counts) and covariates (no liver-metastasis data) differed from the original analyses. '
                        'Masking subtype: not both components significant in opposite directions when modelled alone.'}
        sec = si.add_section(WD_SECTION.NEW_PAGE); sec.orientation = WD_ORIENT.LANDSCAPE
        sec.page_width, sec.page_height = si.sections[0].page_height, si.sections[0].page_width
        SP(f'Supplementary Table {n} | {RF_T[key]}', bold=True, size=10, align=WD_ALIGN_PARAGRAPH.LEFT)
        RF_W = {'fcomp': [2.0, 1.6, 1.0, 3.3, 2.7, 1.6, 2.4, 5.0, 1.3, 1.2, 1.6, 1.6],   # 欄寬（cm；橫向頁可用約 25 cm）
                'fsens': [1.5, 5.7, 2.0, 2.0, 2.4, 2.2, 2.8, 2.8, 2.0, 2.2],
                'fpos': [3.4, 3.0, 2.2, 1.8, 3.0, 4.6, 1.6, 1.4, 1.4, 1.4, 1.6]}[key]
        tb = si.add_table(rows=0, cols=len(rows_[0])); tb.style = 'Table Grid'; tb.autofit = False
        for r_ in rows_:
            for c, v, w in zip(tb.add_row().cells, r_, RF_W): c.text = v; c.width = Cm(w)
        for row in tb.rows:
            for c in row.cells:
                for pr in c.paragraphs:
                    for rr in pr.runs: rr.font.size = Pt(7)
        SP(RF_N[key], size=8, align=WD_ALIGN_PARAGRAPH.LEFT)
        continue
    if key == 'adjud':   # adjud：人工裁定一致性（08h 產生）
        sec = si.add_section(WD_SECTION.NEW_PAGE); sec.orientation = WD_ORIENT.LANDSCAPE
        sec.page_width, sec.page_height = si.sections[0].page_height, si.sections[0].page_width
        SP(f'Supplementary Table {n} | Agreement between the two human adjudicators, their consensus and the earlier LLM adjudication for the 35 disputed reporting-quality items', bold=True, size=10, align=WD_ALIGN_PARAGRAPH.LEFT)
        pair_en = {'adjudicator_CK_vs_adjudicator_HH': ('Primary vs secondary adjudicator (independent)', 'primary', 'secondary'),
                   'final_human_vs_llm_adjudication_20261003': ('Consensus vs earlier LLM adjudication', 'consensus', 'LLM'),
                   'adjudicator_CK_vs_llm_adjudication_20261003': ('Primary adjudicator vs earlier LLM adjudication', 'primary', 'LLM'),
                   'adjudicator_HH_vs_llm_adjudication_20261003': ('Secondary adjudicator vs earlier LLM adjudication', 'secondary', 'LLM')}
        ag = list(csv.DictReader(open(os.path.join(R, 'results', 'step8_adjudication_agreement_20261008.csv'), encoding='utf-8')))
        tb = si.add_table(rows=1, cols=6); tb.style = 'Table Grid'
        for c, h in zip(tb.rows[0].cells, ['Comparison', 'Item', 'Items', 'Agreement, n (%)', "Cohen's κ", 'Rated yes (first / second)']): c.text = h
        for r_ in ag:
            lab, a_, b_ = pair_en[r_['pair']]
            cs = tb.add_row().cells
            vals = [lab, 'All' if r_['item'] == 'all' else r_['item'], r_['n'], f"{r_['n_agree']} ({100 * float(r_['agree']):.0f}%)",
                    f"{float(r_['kappa']):.2f}" if r_['kappa'] else '–', f"{r_['yes_a']} / {r_['yes_b']}"]
            for c, v in zip(cs, vals): c.text = v
        for row in tb.rows:
            for c in row.cells:
                for pr in c.paragraphs:
                    for rr in pr.runs: rr.font.size = Pt(7.5)
        SP('Primary adjudicator C.-K.C., who did not know the reproducibility results; secondary adjudicator H.-H.C. (rater 2, who knew the reproducibility results and had seen the LLM adjudication). The two adjudicators worked independently and recorded decisions only; the 10 items on which they differed were resolved by discussion (consensus matched the primary adjudicator in 8 and the secondary adjudicator in 2). The earlier LLM adjudication (3 October) was made with knowledge of the reproducibility results and is shown for comparison only. κ is not defined (–) when one of the two sets of decisions is constant. Agreement among the three original raters on the 12 papers rated by all three: Fleiss\' κ from 0.47 to 1.00 by item. The two adjudicators agreed independently on 25 of the 35 items (71%; Cohen\'s κ 0.44); the consensus agreed with the earlier LLM adjudication on 26 items (74%; κ 0.47).', size=8, align=WD_ALIGN_PARAGRAPH.LEFT)
        continue
    if key == 'dev':   # NC 版偏離紀錄：CSBJ 版 45 列 + NC 階段 2 列，由 CSV 直接建表
        sec = si.add_section(WD_SECTION.NEW_PAGE); sec.orientation = WD_ORIENT.LANDSCAPE
        sec.page_width, sec.page_height = si.sections[0].page_height, si.sections[0].page_width
        SP(f'Supplementary Table {n} | Protocol changes and post hoc decisions (deviation log, translated from the original Chinese record)', bold=True, size=10, align=WD_ALIGN_PARAGRAPH.LEFT)
        dv = list(csv.DictReader(open(os.path.join(NC, 'supplementary', 'deviation_log_en_HG_20261124.csv' if HG else 'deviation_log_en_NC_20261005.csv'), encoding='utf-8-sig')))   # HG：A3 白話版（去內部審查代號與 commit）
        tb = si.add_table(rows=1, cols=5); tb.style = 'Table Grid'
        for c, h in zip(tb.rows[0].cells, ['No.', 'Date', 'Stage', 'Change', 'Reason']): c.text = h
        for r_ in dv:
            cs = tb.add_row().cells
            for c, k in zip(cs, ['no', 'date', 'stage', 'change', 'reason']): c.text = neutral_dev(r_[k]) if JTM else r_[k]
        for row in tb.rows:
            for c in row.cells:
                for pr in c.paragraphs:
                    for rr in pr.runs: rr.font.size = Pt(7.5)
        if HG: SP('Figure and table numbers in earlier entries refer to working labels at the time of each entry. Formatting-only changes to the manuscript are not listed; the full record, including version-control identifiers, is in the code repository. Amendments to the component protocol are described in Supplementary Methods, section 3 (Timeline and blinding).', size=8, align=WD_ALIGN_PARAGRAPH.LEFT)
        else: SP('Figure and table numbers in earlier entries refer to working labels at the time of each entry (for example, the ' + ('formatting step of entry 43 preceded the reformatting of entry 46' if JTM else 'CSBJ formatting step of entry 43 preceded the Nature Communications reformatting of entry 46') + '); the full record with commit identifiers is in the project repository.' + (' Amendments to the component protocol are described in Supplementary Methods, section 3 (Timeline and blinding).' if JTM else ''), size=8, align=WD_ALIGN_PARAGRAPH.LEFT)
        continue
    if isinstance(src, str):
        mi = int(src[4:]); t = copy.deepcopy(tdoc.tables[mi]._tbl); relabel_tbl(t, f'Table {mi + 1}.', f'Supplementary Table {n} |')
    else:
        t = copy.deepcopy(sdoc.tables[src]._tbl)
        for tnode in t.iter(qn('w:t')):
            if tnode.text: tnode.text = re.sub(r'^Table S\d+\.', f'Supplementary Table {n} |', tnode.text)
    sec = si.add_section(WD_SECTION.NEW_PAGE); sec.orientation = WD_ORIENT.LANDSCAPE
    sec.page_width, sec.page_height = si.sections[0].page_height, si.sections[0].page_width
    if JTM: FIT_LOG.append((key, fit_tbl(t, int((sec.page_width - sec.left_margin - sec.right_margin) / 635))))
    if JTM:   # 2026-11-11 技術檢查：表格第一列的合併標題列移出，改為表上方的獨立標題段落
        tr0 = t.find(qn('w:tr')); cap = ''.join(x.text or '' for x in tr0.iter(qn('w:t'))).strip()
        if re.match(r'Supplementary Table \d+ \|', cap):
            assert len(tr0.findall(qn('w:tc'))) == 1, (key, cap)
            t.remove(tr0); SP(cap, bold=True, size=10, align=WD_ALIGN_PARAGRAPH.LEFT); CAP_MOVED.append(key)
    sbody.insert(len(sbody) - 1, t)
    if key in ST_NOTES: SP(ST_NOTES[key], size=8, align=WD_ALIGN_PARAGRAPH.LEFT)
if JTM:   # JTM：補充圖表的標籤改為 Table Sn／Fig. Sn、Supplementary Data n 改為 Additional file n+1；偏離紀錄是歷史紀錄，內文不改
    dev_tbls = [tb._tbl for tb in si.tables if tb.rows and tb.rows[0].cells[0].text == 'No.']
    keep = [x for tb in dev_tbls for x in tb.iter(qn('w:t'))]; skip = {id(x) for x in keep}   # keep 要留著，否則 lxml 物件被回收後 id 會重複
    for tn in list(si.element.body.iter(qn('w:t'))):
        if not tn.text or id(tn) in skip: continue
        x = re.sub(r'Supplementary Table (\d+) \|', r'Table S\1.', tn.text)
        x = re.sub(r'Supplementary Fig\. (\d+) \|', r'Fig. S\1.', x)
        x = re.sub(r'Supplementary Tables? (\d+)', r'Table S\1', x)
        x = re.sub(r'Supplementary Figs?\. (\d+)', r'Fig. S\1', x)
        x = x.replace('deviation log (Table S21)', 'deviation log (Table S1)').replace('see Code availability', ('see Data accessibility' if MO else 'see the Data Availability Statement') if (PLOS or CBMX) else 'see Availability of data and materials')
        x = re.sub(r' and follows the journal policy that the AI tools, their versions and the full prompts used in producing the work be disclosed', '', x)
        if HG:
            for a_, b_ in HG_CAP.items(): x = x.replace(a_, b_)
            for a_, b_ in HG_SIFIX:
                if a_ in x: x = x.replace(a_, b_); HG_SIFIX_HIT[a_] = HG_SIFIX_HIT.get(a_, 0) + 1
        if PLOS or CBMX:
            x = re.sub(r'Supplementary Data 1[–-]5', ', '.join(sorted((plab(f'data{i}') for i in range(1, 6)), key=dnum)) if CBMX else ', '.join(plab(f'data{i}') for i in range(1, 6)), x)
            x = re.sub(r'Supplementary Data (\d)', lambda m: plab(f'data{m.group(1)}'), x)
        x = re.sub(r'Supplementary Data 1[–-]5', 'Additional files ' + rng(DATA_AF), x)
        x = re.sub(r'Supplementary Data (\d)', lambda m: f'Additional file {DATA_AF[int(m.group(1)) - 1]}', x)
        if x != tn.text: tn.text = x
if JTM:   # 2026-11-11：每個補充表都要有表上方的獨立標題段落，且與正文逐表標題一致
    caps, prev = [], None
    for el in si.element.body.iterchildren():
        if el.tag == qn('w:p'):
            tx = ''.join(x.text or '' for x in el.iter(qn('w:t'))).strip()
            if tx: prev = tx
        elif el.tag == qn('w:tbl'):
            m_ = re.match(r'Table S(\d+)\. (.*)', prev or '')
            if m_: caps.append((int(m_.group(1)), m_.group(2)))
            prev = None
    assert [c[0] for c in caps] == list(range(1, len(ST_N) + 1)), caps
    for (i_, c_), t_ in ([] if (PLOS or CBMX or HG) else zip(caps, ST_TITLES)):
        assert c_ == t_ or (i_ == 13 and c_.startswith('Overall survival under immune checkpoint inhibitor treatment')), (i_, c_, t_)
    print('captions moved', len(CAP_MOVED), CAP_MOVED)
if HG:   # HG：補充表標題白話檢查後，回填正文 Additional file 的逐表標題並重存主稿
    for rr in af_paras[AF['si']].runs:
        if desc in rr.text: rr.text = rr.text.replace(desc, desc + ' ' + '; '.join(f'Table S{i_}, {c_.rstrip(".")}' for i_, c_ in caps) + '.')
    if DO: do_relabel(doc)
    tmp = os.path.join(tempfile.gettempdir(), 'nc_ms_tmp.docx'); set_props(doc); doc.save(tmp); shutil.copy(tmp, out)
if HG: assert all(HG_SIFIX_HIT.get(a_, 0) == (4 if a_.startswith('typesetting') else 1) for a_, _ in HG_SIFIX), {a_[:40]: HG_SIFIX_HIT.get(a_, 0) for a_, _ in HG_SIFIX}
if PLOS: print('Fig. → Fig (SI)', figdot(si, skip))
if CBM: print('Fig. → Figure (SI)', figword(si, skip))
sout = os.path.join(NC, f'Supplementary_Information_{OUT[0]}_draft_{OUT[1]}.docx')
if DO: do_relabel(si)
tmp = os.path.join(tempfile.gettempdir(), 'nc_si_tmp.docx'); set_props(si); si.save(tmp); shutil.copy(tmp, sout)

# Supplementary Data
os.makedirs(os.path.join(NC, 'supplementary', 'data'), exist_ok=True)
for i, f in enumerate(['DataS1_step2_performance_all_20261003.csv', 'DataS2_quality_scores_20261003.csv', 'DataS3_core_genes_20261003.csv', 'DataS4_step9_sensitivity_20261003.csv', 'DataS5_signature_genes_EN_20261015.csv'], 1):   # Data 5 改用英譯 note（23b，2026-10-15）
    shutil.copy(os.path.join(R, 'results', 'tables', 'supplement', f), os.path.join(NC, 'supplementary', 'data', f'Supplementary_Data_{i}.csv'))
if JTM:   # 2026-11-08：成分計畫的兩個 Additional files（檔名用 key，上傳時由 23d 依 AF 編號改名）
    for k, f in [('fattr', 'AdditionalFile_gene_attribution.csv'), ('fici', 'AdditionalFile_component_ICI.csv')]:
        shutil.copy(os.path.join(RF, f), os.path.join(NC, 'supplementary', 'data', f'Additional_file_{k}.csv'))
json.dump({'ST': ST_N, 'SF': SF_N, **({'AF': AF} if JTM else {}), **({'PLOS': PL_LAB} if PLOS else {}), **({'CBM': PL_LAB} if CBMX else {})}, open(os.path.join(NC, 'supplementary', f'supp_numbering_{OUT[0]}_{OUT[1]}.json'), 'w'), indent=1)
if JTM: print('fit', [x for x in FIT_LOG if x[1] != 1.0])
print('refs', len(order), '| ST', len(ST_N), '| SF', len(SF_N), '| order ST', [k for k, _ in sorted(ST_N.items(), key=lambda x: x[1])], '| SF', [k for k, _ in sorted(SF_N.items(), key=lambda x: x[1])])
