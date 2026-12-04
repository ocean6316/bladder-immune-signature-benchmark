# 25g_build_hg_checklists.py — PRISMA 2020 與 TRIPOD+AI 檢查表 Human Genomics 版（Additional file 1，獨立 PDF）。
# 2026-11-24：以 MolOnc 版 CSV（20261121，已複製到 投稿_HumGenomics/supplementary/checklists/）為底，機械改：
#   Appendix S1 → Additional file 2（檢查表本身 → Additional file 1）、Data Sn → Additional file m（依兩份 supp_numbering JSON）、
#   補充圖編號（PRISMA 加為 Fig. S1，其餘後移；補充表編號兩版相同）、主圖（MolOnc Fig. 1–7 → HG Fig. 1、S1、2A、3、2B、4、5）、
#   章節名（Introduction → Background、Materials and methods → Methods、聲明各節 → Declarations 各小標）、期刊名；
#   摘要（三段式）、Methods 新的 Protocol and deviations 一節等內容有變的列，由
#   投稿_HumGenomics/supplementary/checklists/checklist_overrides_HG_20261124.json 覆寫（item → [location, comment, status]）。
# 先跑：JOURNAL=hg python scripts/23_assemble_nc.py（產生 supp_numbering_HumGenomics_20261124.json）。
# 輸出：投稿_HumGenomics/supplementary/checklists/PRISMA2020_checklist_HG_20261124.csv、TRIPOD_AI_checklist_HG_20261124.csv、
#       Reporting_checklists_PRISMA2020_TRIPOD-AI_HG_20261124.docx
import csv, json, os, re, shutil, tempfile, datetime
from collections import Counter
import docx
from docx.shared import Pt, Cm
from docx.enum.section import WD_ORIENT

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
SRC = os.path.join(R, '投稿_HumGenomics', 'supplementary', 'checklists')
mo = json.load(open(os.path.join(R, '投稿_HumGenomics', 'supplementary', 'supp_numbering_MolOnc_20261121.json')))
hg = json.load(open(os.path.join(R, '投稿_HumGenomics', 'supplementary', 'supp_numbering_HumGenomics_20261124.json')))
assert mo['ST'] == hg['ST'], 'Table S numbering differs: add a Table S remap'
mapF = {str(v): hg['SF'][k] for k, v in mo['SF'].items()}
NT, NF = len(hg['ST']), len(hg['SF'])
SI_AF, CL_AF = hg['AF']['si'], hg['AF']['checklists']
DLAB = {v: f"Additional file {hg['AF'][k]}" for k, v in mo['CBM'].items() if v.startswith('Data S')}   # 'Data S3' → 'Additional file 5'
MAINF = {'1': '1', '2': f"S{hg['SF']['prisma']}", '3': '2A', '4': '3', '5': '2B', '6': '4', '7': '5'}   # MolOnc 主圖 → HG（圖重排 E）
TITLE = 'Benchmarking 60 published immune gene signatures for bladder cancer against random gene sets and clinical variables'
# HG 版內容有變的列：逐列 (舊字串, 新字串) 替換，舊字串必須存在（L 欄、C 欄都套）；status 另設。
# 新摘要（三段式，262 字）：Background 4 句（1 背景與缺口、2 研究問題、3 系統性 PubMed 檢索與重新計分、4 比較對象與偶然校準）；
#   Results 4 句（1 重現 2／51 對 0.15、3 個優於隨機；2 MIBC 中位 C 對臨床、增量 2／129；3 ICI 無優於 T-effector；4 原文落差 0.155）；Conclusions 2 句。
AB = 'Abstract (structured: Background, Results, Conclusions; 262 words, limit 350)'
EDITS = {
 'P:1': [('Abstract (sentence 2)', 'Abstract (Background, sentence 3)')],
 'P:2': [('Abstract (single unstructured paragraph, 180 words, the journal limit)', AB),
         ('The abstract gives the context (sentence 1), the information source and the numbers of signatures identified and scored (sentence 2), the comparators and chance calibration (sentence 3), the main results (sentences 4-7) and the interpretation (sentence 8); the search date, the limitations, the funding and the registration status are not given within the 180-word limit.',
          'The Background section gives the context (sentence 1), the question (sentence 2), the information source and the numbers of signatures identified and scored (sentence 3) and the comparators and chance calibration (sentence 4); the Results section gives the main results (sentences 1-4) and the Conclusions section the interpretation (sentences 1-2); the search date, the limitations, the funding and the registration status are not given.')],
 'P:5': [('(claimed scope, independence flags, tiers, deduplication, H1/H2 denominator)', '(claimed population, independence flags, coefficient availability, deduplication, H1/H2 denominator)'),
         ('(complete versus approximate coefficient tier, MIBC versus all-bladder-cancer scope,', '(complete coefficients versus approximated signatures, MIBC versus all-bladder-cancer claimed population,')],
 'P:9': [('Additional file 2: Supplementary Methods, section 5 (C1 extraction template and protocol, C3.28-C3.30 second extraction)', 'Additional file 2: Supplementary Methods, section 5 (tool, human role and verification for extraction and second extraction; prompts archived in the code repository)')],
 'P:10b': [('Data extraction and quality control (claimed scope, independence flags); Uniform scoring (approximate tier)', 'Data extraction and quality control (claimed population, independence flags); Uniform scoring (approximated signatures)'),
           ('claimed scope assigned from training cohort', 'claimed population assigned from training cohort'),
           ('scored with equal weights in the approximate tier', 'scored with equal weights as approximated signatures')],
 'P:13a': [('(eligible cohorts; UROMOL as transportability cohort)', '(eligible cohorts; UROMOL as a separate NMIBC cohort)'),
           ('defined by coefficient tier, claimed scope,', 'defined by coefficient availability, claimed population,')],
 'P:17': [('(66 references)', '(70 references)'),
          (' (deviation log, Additional file 2: Table S1, entry 46)', ' (a manuscript-format decision, which is not listed in the deviation log)')],
 'P:24a': [("Methods: Study design, hypotheses and ethics ('version-controlled but not publicly registered')", "Methods: Protocol and deviations ('version-controlled but not publicly registered')")],
 'P:24b': [('Methods: Study design, hypotheses and ethics;', 'Methods: Protocol and deviations;')],
 'P:24c': [('Methods: Study design, hypotheses and ethics (changes after the pilot: Uno C, primary null, cohort layers, independence flags)', 'Methods: Protocol and deviations (changes after the pilot: Uno C, primary null, cohort layers, independence flags; choices made after first outputs; analyses added after finalisation)'),
           ('(deviation log, 48 entries with dates and reasons)', '(deviation log, 46 entries with dates and reasons)'),
           ('Amendments and post hoc decisions are listed with dates and reasons, including the historical entries for the reformatting of earlier versions of the manuscript (rows 43 and 46; no analysis or number was changed) and the replacement of the LLM adjudication by two-author adjudication (rows 47-48). The reformatting for the present journal has no entry of its own because no analysis or number changed.',
            'Amendments and post hoc decisions are listed with dates and reasons, including the replacement of the LLM adjudication by two-author adjudication (entries 45-46). Changes made only to the manuscript format for journals are not listed, because no analysis or number changed; the full record is in the code repository.')],
 'P:27': [('Additional file 2: Supplementary Methods, section 5 (C1 extraction template and protocol, C2 rating protocol, all prompts)', 'code repository (extraction template, rating protocol and all prompts; available to editors and reviewers on request, public on publication)'),
          ('extraction template and rating protocol reproduced in Additional file 2: Supplementary Methods, section 5;', 'extraction template, rating protocol and all prompts archived in the code repository;')],
 'P:A1': [('Title; Abstract (sentence 2)', 'Title; Abstract (Background, sentence 3)')],
 'P:A2': [('Abstract (sentences 1-3)', 'Abstract (Background, sentences 1-2)'),
          ('the objective is conveyed by the design in sentences 2-3 rather than stated as a question.', 'the objective is stated as a question in Background, sentence 2 (whether published signatures still hold when applied, without refitting, to independent patients).')],
 'P:A3': [('Abstract (sentences 1-2)', 'Abstract (Background, sentences 1 and 3)')],
 'P:A4': [('Abstract (sentence 2)', 'Abstract (Background, sentence 3)')],
 'P:A6': [('Abstract (sentences 2-3)', 'Abstract (Background, sentences 3-4)')],
 'P:A7': [('Abstract (sentences 2 and 4)', 'Abstract (Background, sentence 3; Results, sentence 1)')],
 'P:A8': [('Abstract (sentences 4-7)', 'Abstract (Results, sentences 1-4)'), ('0.63 for clinical baselines', '0.63 for clinical variables')],
 'P:A9': [('but not in the 180-word abstract.', 'but not in the abstract.')],
 'P:A10': [('Abstract (sentence 8)', 'Abstract (Conclusions, sentences 1-2)'),
           ('published immune signatures for bladder cancer rarely provide reproducible prognostic biomarkers, and new signatures should be tested without refitting against random and clinical benchmarks.',
            'few published immune signatures for bladder cancer reproduce in independent patients, and much of their reported performance appears specific to the data in which they were built; new signatures should be tested without refitting, in independent cohorts matched to the claimed population, against random gene sets and clinical variables.')],
 'P:A12': [('Not in abstract; Methods: Study design, hypotheses and ethics', 'Not in abstract; Methods: Protocol and deviations')],
 'T:2': [('Abstract (single unstructured paragraph, 180 words, the journal limit)', AB),
         ('the context (sentence 1), the evaluation design and data source (sentence 2), the performance comparators (sentence 3), numerical results (sentences 4-7) and the interpretation (sentence 8); endpoints, sample sizes and registration are not given within the 180-word limit.',
          'the context and question (Background, sentences 1-2), the evaluation design and data source (Background, sentence 3), the performance comparators (Background, sentence 4), numerical results (Results, sentences 1-4) and the interpretation (Conclusions); endpoints, sample sizes and registration are not given.')],
 'T:3b': [('Methods: Data extraction and quality control (claimed scope)', 'Methods: Data extraction and quality control (claimed population)')],
 'T:12g': [('gene-set and approximate-tier scores)', 'gene-set and approximated-signature scores)')],
 'T:18c': [('Methods: Study design, hypotheses and ethics;', 'Methods: Protocol and deviations;')],
 'T:18d': [("Methods: Study design, hypotheses and ethics ('version-controlled but not publicly registered')", "Methods: Protocol and deviations ('version-controlled but not publicly registered')")],
 'T:A2': [('Abstract (sentences 1-2)', 'Abstract (Background, sentences 1-2)')],
 'T:A3': [('Abstract (sentences 1-3)', 'Abstract (Background, sentences 2-4)'),
          ('The objective is conveyed by the design rather than stated as a question: 60 published', 'The objective is stated as a question (Background, sentence 2) and conveyed by the design: 60 published')],
 'T:A4': [('Abstract (sentences 1-2)', 'Abstract (Background, sentences 1 and 3)'), ('except the muscle-invasive cohorts in sentence 5.', 'except the muscle-invasive cohorts in Results, sentence 2.')],
 'T:A5': [('Abstract (sentences 2 and 5)', 'Abstract (Background, sentence 3; Results, sentence 2)')],
 'T:A6': [('Abstract (sentences 1, 5 and 6)', 'Abstract (Background, sentence 1; Results, sentences 2-3)')],
 'T:A8': [('Abstract (sentences 3 and 5)', 'Abstract (Background, sentence 4; Results, sentence 2)')],
 'T:A11': [('Abstract (sentences 4-7)', 'Abstract (Results, sentences 1-4)')],
 'T:A12': [('Abstract (sentence 8)', 'Abstract (Conclusions, sentences 1-2)'),
           ('published immune signatures for bladder cancer rarely provide reproducible prognostic biomarkers, and new signatures should be tested without refitting against random and clinical benchmarks.',
            'few published immune signatures for bladder cancer reproduce in independent patients, and much of their reported performance appears specific to the data in which they were built; new signatures should be tested without refitting, in independent cohorts matched to the claimed population, against random gene sets and clinical variables.')],
 'T:A13': [('Not in abstract; Methods: Study design, hypotheses and ethics', 'Not in abstract; Methods: Protocol and deviations')],
}
STATUS = {'P:A2': 'Reported', 'T:A3': 'Reported'}   # 新摘要把研究問題寫成一句問句

# 2026-11-24 投稿前獨立審查（`投稿_HumGenomics/投稿前獨立審查_v1_20261124.md` A7–A9、B2、B19、B20、C12）後追加的逐列修正
NOFT_OLD = 'the paper without full text (PMID 35169299) has no extractable gene list.'
NOFT_NEW = 'of the two papers without full text, one (PMID 35169299) has no extractable gene list.'
EDITS2 = {
 'P:8': [('Additional file 2: Supplementary Methods, sections 1 and 5 (tools, versions, prompts)', 'Additional file 2: Supplementary Methods, sections 1 and 5 (tools, versions, human roles); prompts archived in the code repository'),
         ('tool names, versions and prompts are in Additional file 2: Supplementary Methods, section 5.', 'tool names and versions are in Additional file 2: Supplementary Methods, section 5, and the prompts are archived in the code repository.')],
 'P:11': [('Additional file 2: Supplementary Methods, section 5 (C2 rating protocol)', 'code repository (rating protocol)')],
 'P:13c': [('Figure legends in the Results text (Figs. 2-5; Fig. S4); Table 1 and Table S11;', 'Figure titles and legends section (Figs. 1-5); Table 1; Additional file 2: Table S11 and legends of Figs. S1-S9;'),
           ('are described in the figure legends (placed in the text after the paragraph that first cites each figure) and table titles.', 'are described in the figure legends (Figure titles and legends section; Additional file 2 for supplementary figures) and table titles.'),
           ('ICI results (Table S11)', 'ICI results (Additional file 2: Table S11)')],
 'P:17': [(' (a manuscript-format decision, which is not listed in the deviation log)', ' (a formatting decision, not listed in the deviation log)')],
 'P:19': [('; Table S11 (ICI response AUC', '; Additional file 2: Table S11 (ICI response AUC')],
 'P:24c': [('(changes after the pilot: Uno C, primary null, cohort layers, independence flags;', '(changes after the pilot: Uno C, primary null, cohort sets for pooling, independence flags, GSE13507 endpoint;'),
           ('Changes made only to the manuscript format for journals are not listed, because no analysis or number changed;', 'Formatting-only changes to the manuscript are not listed, because no analysis or number changed;')],
 'P:27': [('Additional file 3, Additional file 5, Additional file 6, Additional file 7 and Additional file 8; code repository', 'Additional files 3-9; code repository'),
          ('all signature genes and coefficients in Additional file 3, Additional file 5, Additional file 6, Additional file 7 and Additional file 8;', 'all signature genes and coefficients in Additional files 3 and 5-8, and the gene attribution and component-level ICI results of the component protocol in Additional files 4 and 9;'),
          (NOFT_OLD, NOFT_NEW)],
 'T:6c': [('Treatment was not used as a covariate in the prognostic cohorts (BCG is a covariate in UROMOL).', 'Treatment was not used as a covariate in the prognostic cohorts (BCG was prespecified for UROMOL but removed by the events-per-variable rule, leaving T1 alone).')],
 'T:9b': [(NOFT_OLD, NOFT_NEW)],
 'T:12d': [],
 'T:12e': [],
 'T:18e': [('Additional file 3, Additional file 5, Additional file 6, Additional file 7 and Additional file 8; Additional file 2: Tables S1 and S4', 'Additional files 3-9; Additional file 2: Tables S1 and S4'),
           ('all signature genes and coefficients are in Additional file 3, Additional file 5, Additional file 6, Additional file 7 and Additional file 8;', 'all signature genes and coefficients are in Additional files 3 and 5-8, and the component-protocol files in Additional files 4 and 9;'),
           (NOFT_OLD, NOFT_NEW)],
 'T:21': [('; Table S11;', '; Additional file 2: Table S11;')],
 'T:23a': [('Additional file 2: Table S7; Table S11;', 'Additional file 2: Tables S7 and S11;')],
}
for k_, v_ in EDITS2.items(): EDITS.setdefault(k_, []).extend(v_)
STATUS.update({'P:8': 'Partially reported', 'P:21': 'Not reported', 'P:22': 'Not reported', 'T:12d': 'Partially reported', 'T:12e': 'Partially reported'})   # P:8 自承全文合格判定者未說明；P:21–22 沒有做（不是不適用）；T:12d 與 PRISMA 13d 同一缺口；T:12e 未談臨床效用
OVR_F = os.path.join(SRC, 'checklist_overrides_HG_20261124.json')
OVR = json.load(open(OVR_F, encoding='utf-8')) if os.path.exists(OVR_F) else {}
aus = sorted(csv.DictReader(open(os.path.join(R, 'CSBJ投稿', 'declarations', 'authors_20261004.csv'), encoding='utf-8')), key=lambda r: int(r['order']))


def remap_figs(m):   # 'Figs. S3 and S5' 片段內的補充圖編號改新號；範圍展開後重組
    s = m.group(0)
    def one(x): return 'S§' + str(mapF[x.group(1)]) + (x.group(2) or '')
    s = re.sub(r'S(\d+)([A-C]?)', one, s)
    return s.replace('S§', 'S')


def main_fig(m):   # 'Fig. 3'、'Figs. 3-7'（MolOnc 主圖）→ HG
    a, b = m.group(2), m.group(3)
    if b:   # 範圍：逐張轉換後列出
        new = [MAINF[str(i)] for i in range(int(a), int(b) + 1)]
        mains = sorted({x[0] for x in new if not x.startswith('S')}); sups = [x for x in new if x.startswith('S')]
        out = 'Figs. ' + (f'{mains[0]}-{mains[-1]}' if len(mains) > 2 else ' and '.join(mains))
        return out + (f'; Additional file {SI_AF}: Fig. {sups[0]}' if sups else '')
    n = MAINF[a] + (m.group(4) or '')
    if n.startswith('S'): return f'Additional file {SI_AF}: Fig. {n}'
    if m.group(4) and len(MAINF[a]) > 1: n = MAINF[a]   # 原 Fig. 4B → HG 3B（4→3，面板沿用）
    return f'Fig. {n}'


def mech(t):
    t = re.sub(r'Figs?\. S\d+[A-C]?(?:(?:, | and |-|–)S\d+[A-C]?)*', remap_figs, t)
    t = re.sub(r'(?<![S\w])(Figs?)\. (\d)(?:[-–](\d))?([A-C])?(?![\d])', main_fig, t)
    t = t.replace('Appendix S1 (reporting checklists)', f'Additional file {CL_AF}').replace('Appendix S1', f'Additional file {SI_AF}')
    t = re.sub(r'\bData S\d\b', lambda m: DLAB[m.group(0)], t)
    t = t.replace('Materials and methods', 'Methods').replace('Introduction', 'Background')
    t = t.replace('Methods: Study design, protocol and ethics', 'Methods: Study design, hypotheses and ethics')
    t = t.replace('Data accessibility', 'Declarations: Availability of data and materials')
    t = t.replace('Funding sources and disclosure of conflicts of interest', 'Declarations: Funding; Competing interests')
    t = t.replace('Author contributions', "Declarations: Authors' contributions")
    t = t.replace('end-matter statements', 'Declarations')
    t = t.replace('Molecular Oncology', 'Human Genomics')
    t = t.replace('scope-consistent', 'eligible').replace('Scope-consistent', 'Eligible')
    return t


def build(name, key):
    rows = list(csv.DictReader(open(os.path.join(SRC, f'{name}_checklist_MolOnc_20261121.csv'), encoding='utf-8-sig')))
    hdr = list(rows[0].keys())
    for r in rows:
        r['location_in_manuscript'] = mech(r['location_in_manuscript'])
        r['how_addressed_or_comment'] = mech(r['how_addressed_or_comment'])
        for a_, b_ in EDITS.get(f"{key}:{r['item']}", []):
            hit = sum(r[c].count(a_) for c in ('location_in_manuscript', 'how_addressed_or_comment')); assert hit >= 1, (key, r['item'], a_[:60])
            for c in ('location_in_manuscript', 'how_addressed_or_comment'): r[c] = r[c].replace(a_, b_)
        if f"{key}:{r['item']}" in STATUS: r['status'] = STATUS[f"{key}:{r['item']}"]
        o = OVR.get(f"{key}:{r['item']}")
        if o: r['location_in_manuscript'], r['how_addressed_or_comment'], r['status'] = o
    with open(os.path.join(SRC, f'{name}_checklist_HG_20261124.csv'), 'w', newline='', encoding='utf-8-sig') as f:
        w = csv.DictWriter(f, fieldnames=hdr); w.writeheader(); w.writerows(rows)
    return hdr, rows


pH, P_ = build('PRISMA2020', 'P')
tH, T_ = build('TRIPOD_AI', 'T')

doc = docx.Document(); st = doc.styles['Normal']; st.font.name = 'Arial'; st.font.size = Pt(9)
sec = doc.sections[0]; sec.orientation = WD_ORIENT.LANDSCAPE; sec.page_width, sec.page_height = sec.page_height, sec.page_width
for m in ('left_margin', 'right_margin', 'top_margin', 'bottom_margin'): setattr(sec, m, Cm(1.5))
doc.add_heading(f'Additional file {CL_AF}: Reporting checklists', 0)


def add_table(title, hdr, rows, widths):
    doc.add_heading(title, 1)
    doc.add_paragraph(f'Manuscript: "{TITLE}" (Human Genomics). Locations refer to the section headings of the main text (Abstract, Background, Methods with its subsections, Results, Discussion, Conclusions and Declarations), '
                      f'Additional file {SI_AF} (Supplementary Methods, Figs. S1-S{NF}, Tables S1-S{NT}) and the data files (Additional files 3-9).')
    t = doc.add_table(rows=1, cols=len(hdr)); t.style = 'Table Grid'
    for c, h in zip(t.rows[0].cells, hdr):
        c.text = ''; r = c.paragraphs[0].add_run(h); r.bold = True
    for row in rows:
        cells = t.add_row().cells
        for c, k in zip(cells, hdr): c.text = row[k]
    for row in t.rows:
        for c, w in zip(row.cells, widths):
            c.width = Cm(w)
            for p in c.paragraphs:
                for r in p.runs: r.font.size = Pt(8)
    doc.add_paragraph()


add_table('PRISMA 2020 checklist', pH, P_, [2.2, 1.0, 6.0, 5.5, 9.5, 1.8])
doc.add_page_break()
add_table('TRIPOD+AI checklist (evaluation of existing models)', tH, T_, [2.4, 0.9, 0.9, 5.3, 5.2, 9.5, 1.8])
cp = doc.core_properties; now = datetime.datetime.now()   # A6：Word 屬性為第一作者
cp.author = aus[0]['name']; cp.last_modified_by = aus[0]['name']; cp.comments = ''; cp.revision = 1; cp.created = now; cp.modified = now
tmp = os.path.join(tempfile.gettempdir(), 'checklists_hg_tmp.docx'); doc.save(tmp)
shutil.copy(tmp, os.path.join(SRC, 'Reporting_checklists_PRISMA2020_TRIPOD-AI_HG_20261124.docx'))
print('overrides', len(OVR), '| SI = Additional file', SI_AF, '| checklists = Additional file', CL_AF)
for name, rows in (('PRISMA', P_), ('TRIPOD', T_)):
    print(name, len(rows), dict(Counter(r['status'] for r in rows)))
    for r in rows:
        tx = r['location_in_manuscript'] + ' || ' + r['how_addressed_or_comment']
        if re.search(r'Appendix|Data S\d|sentences? \d|paragraphs? \d|\d+ words|unstructured|\btiers?\b|transportab|\bN[123]\b|Study design|protocol', tx):
            print('  CHECK', f'{name[0]}:{r["item"]}', '|', tx[:260])
