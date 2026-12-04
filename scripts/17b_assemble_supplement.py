# 17b_assemble_supplement.py — 組成投稿用補充資料 Word 檔（補充方法三節＋補充圖 S1–S5 與圖說）。
# 補充表另檔：CSBJ投稿/supplementary/Supplementary_Tables_CSBJ_20261003.docx（12c_supplement.R 產生，Table S1–S16 依引用順序）。
# 第 1 節依篩選紀錄照實改寫（條件納入為第一作者一次訂下的通則；無數值係數者仍納入；標題摘要篩選由 Claude 執行）。
# 用法：python scripts/17b_assemble_supplement.py
# 輸出：CSBJ投稿/Supplementary_Materials_CSBJ_draft_<date>.docx
import os, re, shutil, tempfile
import docx
from docx.shared import Cm, Pt
from docx.enum.text import WD_ALIGN_PARAGRAPH

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
S = os.path.join(R, 'CSBJ投稿', 'supplementary')
date = '20261004'
doc = docx.Document()
st = doc.styles['Normal']; st.font.name = 'Times New Roman'; st.font.size = Pt(10.5)
def H(t, lvl=1): doc.add_heading(t, level=lvl)
def P(t, bold_prefix=None):
    p = doc.add_paragraph()
    if bold_prefix: p.add_run(bold_prefix).bold = True
    p.add_run(t); p.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY; return p

doc.add_heading('Supplementary Materials', 0)
P('Published immune-related prognostic signatures in bladder cancer: a multi-cohort re-evaluation')
P('Contents: Supplementary Methods (1) search strategy and screening, (2) software and package versions, (3) AI-assisted tools, versions and full prompts; Figs. S1 to S5. Tables S1 to S17 are provided as a separate file, and Data files S1 to S4 as CSV files.')

H('Supplementary Methods')
H('1. Search strategy and screening', 2)
for t in [
 'PubMed was searched on 19 September 2026 for records published from 1 January 2018 onwards, using title and abstract field tags to avoid automatic MeSH expansion:',
 '(bladder[tiab] OR urothelial[tiab] OR BLCA[tiab]) AND (TCGA[tiab] OR "Cancer Genome Atlas"[tiab]) AND (immune[tiab] OR immune-related[tiab] OR "immune checkpoint"[tiab] OR PD-L1[tiab] OR PD-1[tiab] OR "tumor microenvironment"[tiab] OR immunotherapy[tiab]) AND (signature[tiab] OR "risk score"[tiab] OR "prognostic model"[tiab] OR "risk model"[tiab]), restricted to publication dates from 2018/01/01.',
 'The search returned 597 records. In the first round, a scripted rule-based filter excluded records by publication type (reviews, meta-analyses, editorials, comments, errata, retractions and letters; 3), records whose title did not mention bladder, urothelial or BLCA (49), pan-cancer studies (1), records without any signature, risk score, risk model, prognostic model, nomogram or scoring term in the title or abstract (5), single-cell-focused studies without a signature term in the title (8) and records without any immune, checkpoint, PD-1, PD-L1 or microenvironment term (5), leaving 526 records.',
 'Non-mRNA signatures (lncRNA 88, methylation 5, miRNA 2) were set aside. Among 431 mRNA records, 159 had both an immune term and a model term in the title (strict set); 65 of these explicitly described an immune-related, immune-checkpoint, PD-1/PD-L1 or immune-microenvironment signature in the title (core set), and the remaining 94 formed a recovery set.',
 'Titles and abstracts of the core and recovery sets were screened by an LLM-based assistant (Claude) against prespecified criteria: an original study of bladder or urothelial cancer; training data including TCGA-BLCA; a signature built from an immune-related gene source; a multi-gene risk score with claimed prognostic or immunotherapy-predictive value; and a published gene list. Studies whose primary theme was a non-immune process (for example pyroptosis, ferroptosis, hypoxia, epithelial–mesenchymal transition or metabolism) with immune infiltration reported only as a secondary analysis were excluded, as were single-gene studies and signatures not trained in TCGA-BLCA; papers without numeric coefficients were retained.',
 'The core set yielded 26 included and 6 conditional records, and the recovery set 24 included and 8 conditional records (signatures derived from tumour-microenvironment gene sets or ESTIMATE scores, gene-set-level scores, inflammatory-response gene sets, or machine-learning models). The first author decided to include the class of conditional records as a whole, giving 64 papers (32 core, 32 recovery). The two included papers published in journals with high retraction rates were checked in PubMed for retraction notices or expressions of concern on 20 September 2026; none were found.',
 'Per-record decisions with reasons, the screening scripts and the counts used in the flow diagram are provided in the project repository (literature/ and scripts/01–04).']:
    P(t)

H('2. Software and package versions', 2)
P('R 4.6.0 (2026-04-24): survival 3.8-6, timeROC 0.4.1, pROC 1.19.0.1, GSVA 2.6.2, metafor 5.2.1, logistf 1.26.1, clinfun 1.1.6, DESeq2 1.52.0, data.table 1.18.4, Matrix 1.7.5, msigdbr 26.1.0, GEOquery 2.80.0, ggplot2 4.0.3, patchwork 1.3.2, ComplexHeatmap 2.28.0, circlize 0.4.18, flextable 0.10.0 and officer 0.7.5. Python 3.14 with python-docx 1.2.0 and PyMuPDF 1.28.2 was used for screening, extraction checks and document assembly. The random seed was 2026 in all analyses.')

H('3. AI-assisted tools, versions and full prompts', 2)
md = open(os.path.join(S, 'Supplementary_Methods_S1_AI_use_20261003.md'), encoding='utf-8').read().split('\n')
in_code = False; code = []
for line in md:
    if line.startswith('# Supplementary Methods S1'): continue
    if line.startswith('```'):
        if in_code:
            p = doc.add_paragraph(); r = p.add_run('\n'.join(code)); r.font.name = 'Consolas'; r.font.size = Pt(7.5); code = []
        in_code = not in_code; continue
    if in_code: code.append(line); continue
    if line.startswith('#### '): H(line[5:], 4); continue
    if line.startswith('### '): H(line[4:], 3); continue
    if line.startswith('## '): H(line[3:], 3); continue
    if line.startswith('|'):
        cells = [c.strip() for c in line.strip('|').split('|')]
        if set(''.join(cells)) <= set('-: '): continue
        if not hasattr(doc, '_tbl_cur') or doc._tbl_cur is None or len(cells) != len(doc._tbl_cur.columns):
            doc._tbl_cur = doc.add_table(rows=0, cols=len(cells)); doc._tbl_cur.style = 'Table Grid'
        row = doc._tbl_cur.add_row().cells
        for c, v in zip(row, cells):
            c.text = v.replace('`', '')
            for pr in c.paragraphs:
                for rr in pr.runs: rr.font.size = Pt(7.5)
        continue
    doc._tbl_cur = None
    if line.strip(): P(line.replace('`', '').replace('Section 2.16', 'Materials and Methods (Use of AI-assisted tools)'))

H('Supplementary Figures')
leg = open(os.path.join(R, 'results', 'figures', 'supplement', 'Supplementary_legends_20261003.md'), encoding='utf-8').read()
figmap = {'S4': 'S1', 'S5': 'S2', 'S3': 'S3', 'S2': 'S4', 'S1': 'S5'}
blocks = re.findall(r'\*\*Figure (S\d)\. (.+?)\*\*\n(.*?)(?=\n\*\*Figure S|\Z)', leg, re.S)
legs = {figmap[k]: (t, ' '.join(x.strip() for x in body.strip().split('\n') if x.strip())) for k, t, body in blocks}
files = {re.match(r'Figure(S\d)_', f).group(1): f for f in os.listdir(os.path.join(S, 'figures')) if f.endswith('.png')}
for n in ['S1', 'S2', 'S3', 'S4', 'S5']:
    doc.add_paragraph().add_run().add_picture(os.path.join(S, 'figures', files[n]), width=Cm(16))
    t, body = legs[n]
    P(' ' + body, bold_prefix=f'Fig. {n}. {t}')
out = os.path.join(R, 'CSBJ投稿', f'Supplementary_Materials_CSBJ_draft_{date}.docx')
tmp = os.path.join(tempfile.gettempdir(), 'supp_tmp.docx'); doc.save(tmp); shutil.copy(tmp, out)
print('written', out, '| figure legends', sorted(legs))
