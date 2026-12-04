# 25c_build_jtm_checklists.py — PRISMA 2020 與 TRIPOD+AI 檢查表 Journal of Translational Medicine（JTM）版。
# 2026-11-06：以 CCR 版 CSV 為底，機械改章節名與補充項目編號（依 supp_numbering JSON），再用下方 OVERRIDE 改受影響的列；CCR 版與其輸出不動。
# 另外刪掉寫給作者看的改稿建議句（"Add ..."、"consider ..."），因為 BMC 規定檢查表要提供給編輯與審稿人。
# 輸出：投稿_JTM/supplementary/checklists/PRISMA2020_checklist_JTM_20261108.csv、TRIPOD_AI_checklist_JTM_20261108.csv、
#       Reporting_checklists_PRISMA2020_TRIPOD-AI_JTM_20261108.docx
import csv, json, os, re, shutil, tempfile
from collections import Counter
import docx
from docx.shared import Pt, Cm
from docx.enum.section import WD_ORIENT

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
SRC = os.path.join(R, '投稿_JTM', 'supplementary', 'checklists')
ccr = json.load(open(os.path.join(R, '投稿_JTM', 'supplementary', 'supp_numbering_CCR_20261029.json')))
jtm = json.load(open(os.path.join(R, '投稿_JTM', 'supplementary', 'supp_numbering_JTM_20261108.json')))
mapT = {str(v): jtm['ST'][k] for k, v in ccr['ST'].items()}
mapF = {str(v): jtm['SF'][k] for k, v in ccr['SF'].items()}
NT, NF = len(jtm['ST']), len(jtm['SF'])
REPRO = jtm['ST']['repro']
AFm = jtm['AF']; DATA = [AFm[f'data{i}'] for i in range(1, 6)]   # 2026-11-08：Additional files 依正文首次引用順序重編
def rng(ns):
    ns = sorted(ns); out = []; i = 0
    while i < len(ns):
        j = i
        while j + 1 < len(ns) and ns[j + 1] == ns[j] + 1: j += 1
        out.append(f'{ns[i]}-{ns[j]}' if j - i >= 2 else ', '.join(str(x) for x in ns[i:j + 1])); i = j + 1
    s = ', '.join(out).split(', ')
    return s[0] if len(s) == 1 else ', '.join(s[:-1]) + ' and ' + s[-1]
DATA_RNG = rng(DATA)
TITLE = 'Only 2 of 51 published immune gene signatures for bladder cancer reproduced in every eligible independent cohort: a systematic re-evaluation'


def nums(s, m, pre):
    s = re.sub(r'\b(\d+)-(\d+)\b', lambda x: f'{pre}{m[x.group(1)]}-{pre}{m[x.group(2)]}' if x.group(1) in m and x.group(2) in m else x.group(0), s)
    return re.sub(r'(?<![S\d-])\b(\d+)\b', lambda x: f'{pre}{m[x.group(1)]}', s)


def mech(t):
    t = re.sub(r'Supplementary Tables 1-21', f'Additional file 1: Tables S1-S{NT}', t)
    t = re.sub(r'Supplementary Figs?\. 1-6', f'Additional file 1: Figs. S1-S{NF}', t)
    t = re.sub(r'Supplementary Tables? ((?:\d+(?:-\d+)?(?:, | and )?)+)', lambda x: 'Additional file 1: ' + ('Tables ' if re.search(r'[, -]|and', x.group(1).rstrip(', ')) else 'Table ') + nums(x.group(1), mapT, 'S'), t)
    t = re.sub(r'Supplementary Figs?\. ((?:\d+(?:-\d+)?(?:, | and )?)+)', lambda x: 'Additional file 1: Fig. ' + nums(x.group(1), mapF, 'S'), t)
    t = t.replace('Supplementary Data 1-5', f'Additional files {DATA_RNG}')
    t = re.sub(r'Supplementary Data (\d)', lambda x: f'Additional file {DATA[int(x.group(1)) - 1]}', t)
    t = t.replace('Supplementary Data', f'Additional files {DATA_RNG}')
    t = t.replace('Supplementary Information', 'Additional file 1')
    t = t.replace('section 1 and section 4', 'sections 1 and 5').replace('section 4', 'section 5')   # JTM 版 SI 插入第 3 節（成分計畫），AI 工具與 prompt 順延為第 5 節
    t = t.replace('Supplementary Methods', 'Additional file 1: Supplementary Methods')
    t = t.replace('Materials and Methods: Data Availability and Code Availability', 'Declarations: Availability of data and materials')
    t = t.replace('Materials and Methods: Data Availability', 'Declarations: Availability of data and materials')
    t = t.replace('Materials and Methods: Code Availability', 'Declarations: Availability of data and materials')
    t = t.replace('Code Availability, same section', 'same section')
    t = t.replace('Materials and Methods', 'Methods').replace('Statistical Analysis', 'Statistical analysis')
    t = t.replace('Limitations of AI-assisted steps', 'Extent of human oversight in AI-assisted steps')
    t = t.replace(f'protocol with deviation log in the Additional file 1 and Additional files {DATA_RNG}, archived at Zenodo on publication under reserved DOI', 'deviation log in Additional file 1: Table S1; protocol available to editors and reviewers on request and archived at Zenodo on publication under reserved DOI')
    t = t.replace('Note that the protocol document itself', 'The protocol document itself')
    t = t.replace('(all estimates for every signature, cohort and scoring version)', '(all estimates for 60 signatures in the five prognostic cohorts under both scoring versions)')
    t = t.replace(', confidence intervals and registration status are not', ' and confidence intervals are not')
    t = t.replace('; optional one sentence stating it was not evaluated', '')
    t = t.replace('; it could be noted explicitly that this does not constitute recalibration', '')
    t = t.replace(' (optional, see PRISMA 13d)', '')
    t = t.replace('Still not described:', 'Not described:').replace('Still missing:', 'Not given:')
    t = t.replace('(now with its rationale in', '(with its rationale in').replace('Remaining gap: the primary', 'The primary')
    t = t.replace('this statement is now in Additional file 1: Supplementary Methods rather than the main Methods', 'this statement is in Additional file 1: Supplementary Methods')
    t = t.replace('are now all stated', 'are stated')
    t = t.replace('; not stated in the manuscript, but not required.', '; not stated in the manuscript.')
    t = t.replace('(not stated, but not relevant to the syntheses)', '(not stated)')
    t = t.replace('dates, reasons and commits', 'dates and reasons')
    t = t.replace(f'The full gene lists, coefficients and coefficient sources of all signatures with extractable gene information (63 of 64) are provided as Additional file {DATA[4]}. ', '')
    t = t.replace('under an analysis plan finalized after a pilot run', 'under an unregistered analysis plan finalised after a pilot run')
    t = t.replace('Abstract, Experimental Design', 'Abstract, Methods').replace('Abstract, Purpose', 'Abstract, Background')
    t = t.replace('(Experimental Design)', '(Methods)').replace('(Purpose)', '(Background)').replace('Experimental Design', 'Methods').replace('Purpose,', 'Background,')
    t = re.sub(r'\bIntroduction\b', 'Background', t)
    t = t.replace('Table 1 (all 129 main combinations:', f'Table 1 (the four reproduced or partially reproduced signatures) and Additional file 1: Table S{REPRO} (all 129 main combinations:')
    t = t.replace('structured tables of all main combinations (Table 1)', f'structured tables of the reproduced or partially reproduced signatures (Table 1) and of all main combinations (Additional file 1: Table S{REPRO})')
    t = t.replace('Table 1 (n/events per signature-cohort combination)', f'Additional file 1: Table S{REPRO} (n/events per signature-cohort combination)')
    t = t.replace('Fig. 5; Table 1 (pooled HR', f'Fig. 5; Table 1 and Additional file 1: Table S{REPRO} (pooled HR')
    t = t.replace('Table 1 (per-cohort results)', f'Table 1 and Additional file 1: Table S{REPRO} (per-cohort results)')
    t = t.replace('Table 1; Table 2; Fig. 3', f'Table 1; Additional file 1: Table S{REPRO}; Table 2; Fig. 3')
    t = t.replace("'We asked whether they reproduce and add to clinical variables'", "'We asked whether they reproduce in independent cohorts, outperform random gene sets and add to clinical variables'")
    t = t.replace('Not in abstract; Acknowledgments', 'Not in abstract; Declarations: Funding').replace('Funding sources are given in the Acknowledgments', 'Funding sources are given in the Declarations')
    t = t.replace('56 references; Clinical Cancer Research recommends about 50', '66 references')
    t = t.replace(' The structured abstract was not expanded: it already uses the 250 words recommended for Clinical Cancer Research (not enforced at initial submission), so this item can only be met by replacing existing wording.', '')
    return t


ADVICE = re.compile(r'^(Add |Could be added|If the full|A short clause|Consider |consider |Still to add|These could|This could be|Optional:)|\b(consider adding|could be added|can be added|would meet this item|add them if|Note that reviewers cannot)\b')


def strip_advice(t):
    t = re.sub(r'; (add one sentence|consider stating)[^.]*\.', '.', t)
    parts = re.split(r'(?<=[.;])\s+(?=[A-Z])', t)
    return ' '.join(p for p in parts if not ADVICE.search(p)).replace('the Additional file 1', 'Additional file 1')


# 受 JTM 版章節、標題或摘要影響的列（欄位：location, comment, status；None 表示沿用）
O = {
 ('P', '1'): ('Title', f"The title ('{TITLE}') identifies the report as a systematic re-evaluation of published signatures but does not use the term 'systematic review'.", 'Partially reported'),
 ('P', '2'): ('Abstract (structured: Background, Methods, Results, Conclusions)', 'See rows A1-A12. The structured abstract gives the objective, the information source and search month, the numbers of signatures identified and scored, the cohorts by type, the statistical methods, the comparators, the main results with numbers and denominators, the unregistered status of the analysis plan and the interpretation. It does not give the risk-of-bias (reporting-quality) method, numbers of participants, confidence intervals or funding.', None),
 ('P', 'A1'): ('Title; Abstract, Methods (first sentence)', "The title identifies a 'systematic re-evaluation' and the abstract a 'systematic PubMed search'; neither uses the term 'systematic review'.", None),
 ('P', 'A4'): ('Abstract, Methods (first sentence)', 'PubMed and the search month (September 2026) are given; the exact date (19 September 2026) is in Methods: Literature search and selection.', 'Reported'),
 ('P', 'A12'): ('Abstract, Methods (second sentence)', "The abstract states that the analysis plan was unregistered and finalized after a pilot run ('Under an unregistered analysis plan finalised after a pilot run').", 'Reported'),
 ('P', '23d'): ('Discussion, paragraphs 5 (NMIBC progression as a question for dedicated study; the two reproduced signatures as hypotheses) and 6 (practical steps for future signature studies, TRIPOD+AI); Conclusions', 'Implications for research practice and for future validation are given; for clinical practice, the Conclusions state that the signatures do not currently support clinical risk stratification or treatment selection.', None),
 ('P', '26'): ('Declarations: Competing interests', 'The authors declare that they have no competing interests.', None),
 ('T', 'A4'): ('Abstract, Background and Methods (sentences 1-2)', "'The Cancer Genome Atlas' (development; Background) and cohorts 'its authors had not used' (Methods) are mentioned and described by type (two muscle-invasive, two mixed, one non-muscle-invasive and two ICI-treated cohorts); the data sources (GEO, ArrayExpress UROMOL, IMvigor210) and cohort names are not given.", None),
 ('P', '25'): ('Declarations: Funding', 'The Funding section lists the National Science and Technology Council, Taiwan, and Kaohsiung Medical University grants and states that the funders had no role in study design, data collection, analysis, interpretation, the decision to publish or manuscript preparation.', None),
 ('T', '1'): ('Title', f"The title ('{TITLE}') names the target population (bladder cancer), the signatures as immune gene signatures and the evaluation in independent cohorts, but does not name the outcome to be predicted (survival, progression or response to immunotherapy).", None),
 ('T', '18a'): ('Declarations: Funding', 'The Funding section lists the National Science and Technology Council, Taiwan, and Kaohsiung Medical University grants and states that the funders had no role in study design, data collection, analysis, interpretation, the decision to publish or manuscript preparation.', None),
 ('T', '25'): ('Discussion, paragraphs 1-2; Conclusions', 'Overall interpretation in the context of the objectives and previous re-evaluations is given; fairness is not discussed.', None),
 ('T', '27c'): ('Discussion, paragraphs 4-6; Conclusions', 'Independent evaluation of the two candidate signatures, dedicated studies of progression in NMIBC, reporting of coefficients, units and cut-offs, validation in cohorts not used for development against clinical, immune and random benchmarks, randomised or untreated comparators for predictive claims, and adherence to TRIPOD+AI are proposed.', None),
 ('T', 'A13'): ('Abstract, Methods (second sentence)', "The abstract states that the analysis plan was unregistered ('Under an unregistered analysis plan finalised after a pilot run').", 'Reported'),
}


def build(name, key, ccr_file):
    rows = list(csv.DictReader(open(os.path.join(SRC, ccr_file), encoding='utf-8-sig')))
    hdr = list(rows[0].keys())
    for r in rows:
        r['location_in_manuscript'] = mech(r['location_in_manuscript'])
        r['how_addressed_or_comment'] = strip_advice(mech(r['how_addressed_or_comment']))
        o = O.get((key, r['item'])) if not (r['section'].startswith('Abstract checklist') and not r['item'].startswith('A')) else None
        if o:
            r['location_in_manuscript'], r['how_addressed_or_comment'] = o[0], o[1]
            if o[2]: r['status'] = o[2]
    fn = f'{name}_checklist_JTM_20261108.csv'
    with open(os.path.join(SRC, fn), 'w', newline='', encoding='utf-8-sig') as f:
        w = csv.DictWriter(f, fieldnames=hdr); w.writeheader(); w.writerows(rows)
    return hdr, rows


pH, P_ = build('PRISMA2020', 'P', 'PRISMA2020_checklist_CCR_20261029.csv')
tH, T_ = build('TRIPOD_AI', 'T', 'TRIPOD_AI_checklist_CCR_20261029.csv')

doc = docx.Document(); st = doc.styles['Normal']; st.font.name = 'Arial'; st.font.size = Pt(9)
sec = doc.sections[0]; sec.orientation = WD_ORIENT.LANDSCAPE; sec.page_width, sec.page_height = sec.page_height, sec.page_width
for m in ('left_margin', 'right_margin', 'top_margin', 'bottom_margin'): setattr(sec, m, Cm(1.5))
doc.add_heading(f"Additional file {AFm['checklists']}: Reporting checklists", 0)


def add_table(title, hdr, rows, widths):
    doc.add_heading(title, 1)
    doc.add_paragraph(f'Manuscript: "{TITLE}" (Journal of Translational Medicine). Locations refer to the section headings of the main text (Abstract, Background, Methods with its subsections, Results, Discussion, Conclusions, Declarations), '
                      f'Additional file 1 (Supplementary Methods, Figs. S1-S{NF}, Tables S1-S{NT}) and Additional files {DATA_RNG}.')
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
tmp = os.path.join(tempfile.gettempdir(), 'checklists_jtm_tmp.docx'); doc.save(tmp)
shutil.copy(tmp, os.path.join(SRC, 'Reporting_checklists_PRISMA2020_TRIPOD-AI_JTM_20261108.docx'))
for name, rows in (('PRISMA', P_), ('TRIPOD', T_)):
    print(name, len(rows), dict(Counter(r['status'] for r in rows)))
    for r in rows:
        tx = r['location_in_manuscript'] + ' || ' + r['how_addressed_or_comment']
        if re.search(r'Clinical Cancer|AACR|250|Translational Relevance|Acknowledg|Supplementary (Table|Fig|Data)|\bpurpose\b|Running|Purpose|paragraphs? [^;]*\b8\b|recommends|\badd\b|\bAdd\b|\bconsider\b', tx):
            print('  CHECK', r['item'], '|', tx[:520])
