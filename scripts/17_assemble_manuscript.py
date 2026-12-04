# 17_assemble_manuscript.py — 以 CSBJ Word 範本組成投稿稿件（初投：圖表嵌入正文、圖說緊接圖下、行號、左右對齊）。
# 輸入：CSBJ投稿/manuscript/ 各節 md（01 標題摘要引言、02 Methods、03 Results、04 Discussion）、results/figures/Figure*_20261003.png 與圖說 md、
#       results/tables/Tables_main_20261003.docx（Table 1–4 的 flextable）、CSBJ投稿/references/refs_formatted_20261004.csv、
#       CSBJ投稿/declarations/Acknowledgments_AI_draft_20261003.md。
# 規則：
#   - 文獻：文中 [Key; Key] 依首次出現順序編號為 [n]；Results 中「Author Year (PMID)」「Author Year [PMID]」改為「Author Year [n]」；
#     Table 1 首次插入時，64 篇納入論文依表列順序取得編號（已引用者沿用），並在 Table 1 前加一欄 Ref.。
#   - 補充資料依首次引用順序重新編號（對照表 SUPP_MAP），文中一併替換。
#   - Methods：2.1 標題改「Experimental design」；AI 使用一節移到 Statistical analysis 之前，Statistical analysis 為最後一節（範本要求）。
# 用法：python scripts/17_assemble_manuscript.py
# 輸出：CSBJ投稿/Manuscript_CSBJ_draft_<date>.docx、CSBJ投稿/references/reference_order_<date>.csv
import re, csv, copy, os
import docx
from docx.shared import Cm, Pt
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.section import WD_ORIENT, WD_SECTION
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
M = os.path.join(R, 'CSBJ投稿', 'manuscript')
date = '20261004'
SEC = ['01_Title_Abstract_Introduction_v3_20261005.md', '02_Methods_v7_20261004.md', '03_Results_v2_20261004.md', '04_Discussion_v3_20261005.md']
SUPP_MAP = {  # 舊編號 → 新編號（依首次引用順序；Table S1 偏離紀錄、Table S2 世代特徵由佔位產生）
    'Table S1': 'Table S3', 'Table S2': 'Table S4', 'Table S4b': 'Table S5', 'Table S4c': 'Table S6', 'Table S4j': 'Table S7', 'Table S4h': 'Table S8',
    'Table S4f': 'Table S9', 'Table S4d': 'Table S10', 'Table S4i': 'Table S11', 'Table S4e': 'Table S12', 'Table S6': 'Table S13', 'Table S5': 'Table S14',
    'Table S4a': 'Table S15', 'Table S3': 'Table S16', 'Table S4g': 'Table S17',
    'Fig. S4': 'Fig. S1', 'Fig. S5': 'Fig. S2', 'Fig. S3': 'Fig. S3', 'Fig. S2': 'Fig. S4', 'Fig. S1': 'Fig. S5'}
EXTRA_TEXT = {  # 佔位改寫（在 SUPP_MAP 之後套用）
    'Supplementary Table [FILL: deviation table]': 'Table S1',
    '[COHORT TABLE]': 'Table S2',
    'Supplementary Methods S1': 'Supplementary Methods (section 3)',
    '[FILL: exact string in Supplementary Methods]': '(Supplementary Methods, section 1)',
    '(package versions in Supplementary Methods [FILL])': '(package versions in Supplementary Methods, section 2)',
    'the Section 2.6 covariate set': 'the covariate set described under Prognostic performance and implementation fidelity',
    'Section 2.16': 'Use of AI-assisted tools', 'Section 2.10': 'Incremental value over clinical variables', 'Section 2.3': 'Data extraction and quality control',
    'Section 2.5': 'Uniform scoring', 'Section 2.6': 'Prognostic performance and implementation fidelity', 'Section 2.8': 'Reproduction criteria, chance calibration and pooled analysis',
    'Section 2.9': 'ICI cohorts',
}

refs = {r['key']: r for r in csv.DictReader(open(os.path.join(R, 'CSBJ投稿', 'references', f'refs_formatted_{date}.csv'), encoding='utf-8'))}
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
    text = re.sub(r'\b(Table S\d+[a-j]?|Fig\. S\d)\b', lambda m: SUPP_MAP.get(m.group(1), m.group(1)), text)   # 先改編號，再填佔位（佔位會產生新的 Table S1）
    for a, b in EXTRA_TEXT.items(): text = text.replace(a, b)
    text = SIG_RE.sub(lambda m: f'{m.group(1)} {m.group(2)} [{num(pmid2sid[m.group(3)])}]' if m.group(3) in pmid2sid else m.group(0), text)
    return KEY_RE.sub(lambda m: compress([num(k.strip()) for k in m.group(1).split(';')]), text)

def blocks(md):  # (kind, text)：h1 / h2 / h3 / p
    out, buf = [], []
    def flush():
        if buf: out.append(('p', ' '.join(buf))); buf.clear()
    for line in open(os.path.join(M, md), encoding='utf-8').read().split('\n'):
        s = line.strip()
        if s.startswith(('Draft v', 'References are given', 'Supplementary items carry', 'One sentence per line')): continue
        if not s: flush(); continue
        if s.startswith('# '): flush(); out.append(('h1', s[2:]))
        elif s.startswith('## '): flush(); out.append(('h2', s[3:]))
        elif s.startswith('### '): flush(); out.append(('h3', s[4:]))
        else: buf.append(s)
    flush(); return out

# ---- 文件 ----
doc = docx.Document(os.path.join(R, 'CSBJ投稿', 'template', 'ManuscriptTemplate_csbj.docx'))
body = doc.element.body
for el in list(body):
    if el.tag != qn('w:sectPr'): body.remove(el)
def P(text, style='Paragraph', bold=False, align=WD_ALIGN_PARAGRAPH.JUSTIFY, size=None):
    p = doc.add_paragraph(style=style); r = p.add_run(text); r.bold = bold
    if size: r.font.size = Pt(size)
    p.alignment = align; return p
def line_numbers(sec):
    sp = sec._sectPr; ln = OxmlElement('w:lnNumType'); ln.set(qn('w:countBy'), '1'); ln.set(qn('w:restart'), 'continuous')
    # 依 OOXML 順序放在 pgMar／paperSrc／pgBorders 之後、pgNumType／cols 之前，否則 Word 會判定檔案毀損
    after = [c for c in sp if c.tag in (qn('w:pgSz'), qn('w:pgMar'), qn('w:paperSrc'), qn('w:pgBorders'))]
    if after: after[-1].addnext(ln)
    else: sp.insert(0, ln)
line_numbers(doc.sections[0])

# 圖說
leg = {}
cur = None
for line in open(os.path.join(R, 'results', 'figures', 'Figure_legends_20261003.md'), encoding='utf-8').read().split('\n'):
    m = re.match(r'\*\*Figure (\d)\. (.+?)\*\*', line.strip())
    if m: cur = int(m.group(1)); leg[cur] = ['Fig. %d. %s' % (cur, m.group(2))]; continue
    if cur and line.strip() and not line.startswith('#'): leg[cur].append(line.strip())
figfiles = {int(re.match(r'Figure(\d)_', f).group(1)): f for f in os.listdir(os.path.join(R, 'results', 'figures')) if re.match(r'Figure\d_.*_20261003\.png$', f)}
tdoc = docx.Document(os.path.join(R, 'results', 'tables', 'Tables_main_20261003.docx'))
tables = {i + 1: t for i, t in enumerate(tdoc.tables)}
placed_fig, placed_tab = set(), set()

def add_table(n):
    t = copy.deepcopy(tables[n]._tbl)
    if n == 1:  # 加 Ref. 欄：依表列順序給 64 篇編號
        rows = t.findall(qn('w:tr'))
        sig_rows = list(csv.DictReader(open(os.path.join(R, 'results', 'tables', 'Table1_signatures_20261003.csv'), encoding='utf-8')))
        lab2sid = {re.sub(r'^(.+)_(\d{4})_(\d+)$', r'\1 \2 (\3)', r['signature_id']): r['signature_id'] for r in idx}
        for tr in rows:
            tcs = tr.findall(qn('w:tc'))
            if len(tcs) < 5: continue
            txt = ''.join(x.text or '' for x in tcs[0].iter(qn('w:t')))
            if txt in lab2sid:
                ref = '[%d]' % num(lab2sid[txt])
                for tnode in tcs[1].iter(qn('w:t')): tnode.text = ref; break
        # 第 2 欄原為 PMID，改標題為 Ref.
        for tr in rows:
            tcs = tr.findall(qn('w:tc'))
            if len(tcs) >= 5:
                ts = list(tcs[1].iter(qn('w:t')))
                if ts and ts[0].text == 'PMID': ts[0].text = 'Ref.'; break
    sec = doc.add_section(WD_SECTION.NEW_PAGE); sec.orientation = WD_ORIENT.LANDSCAPE
    sec.page_width, sec.page_height = doc.sections[0].page_height, doc.sections[0].page_width
    body.insert(len(body) - 1, t)
    sec2 = doc.add_section(WD_SECTION.NEW_PAGE); sec2.orientation = WD_ORIENT.PORTRAIT
    sec2.page_width, sec2.page_height = doc.sections[0].page_width, doc.sections[0].page_height

def after_para(text):
    for n in sorted(figfiles):
        if n not in placed_fig and re.search(r'Fig\. %d(?![0-9])' % n, text):
            placed_fig.add(n)
            doc.add_paragraph().add_run().add_picture(os.path.join(R, 'results', 'figures', figfiles[n]), width=Cm(16.5))
            lp = P(leg[n][0] + ' ', 'Legend'); lp.runs[0].bold = True; lp.add_run(cite(' '.join(leg[n][1:])))
    for n in range(1, 5):
        if n not in placed_tab and re.search(r'Table %d(?![0-9])' % n, text):
            placed_tab.add(n); add_table(n)

for md in SEC:
    for kind, text in blocks(md):
        if md.startswith('01'):
            if kind == 'h1' or text in ('Title',): continue
            if kind == 'h2' and text in ('Title', 'Abstract'):
                if text == 'Abstract': P('Abstract', 'Abstract Head', bold=True)
                continue
            if kind == 'p' and text.startswith('Full title'):
                t = text.split(':', 1)[1].split('(')[0].strip(); P(t, 'Head', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT)
                # 作者與單位（使用者 2026-10-04 定案；declarations/authors、affiliations CSV）：單位依首次出現編號，第一個為高醫臨醫所
                dd = os.path.join(R, 'CSBJ投稿', 'declarations')
                aff = {r['key']: r['text'] for r in csv.DictReader(open(os.path.join(dd, 'affiliations_20261004.csv'), encoding='utf-8'))}
                aus = sorted(csv.DictReader(open(os.path.join(dd, 'authors_20261004.csv'), encoding='utf-8')), key=lambda r: int(r['order']))
                anum = {}
                for a in aus:
                    for k in a['affiliations'].split(';'): anum.setdefault(k, len(anum) + 1)
                assert next(iter(anum)) == 'GICM'
                ap = P('', 'Authors', align=WD_ALIGN_PARAGRAPH.LEFT)
                for i, a in enumerate(aus):
                    ap.add_run(a['name'])
                    sup = ','.join(str(anum[k]) for k in sorted(a['affiliations'].split(';'), key=anum.get)) + ('*' if a['corresponding'] == '1' else '')
                    ap.add_run(sup).font.superscript = True
                    if i < len(aus) - 1: ap.add_run(', ')
                for k, n in anum.items():
                    p = P('', 'Paragraph', align=WD_ALIGN_PARAGRAPH.LEFT); p.add_run(str(n)).font.superscript = True; p.add_run(aff[k] + '.')
                p = P('', 'Paragraph', align=WD_ALIGN_PARAGRAPH.LEFT); p.add_run('*').font.superscript = True
                p.add_run('Address correspondence to: ' + '; '.join(f"{a['email']} ({a['initials']})" for a in aus if a['corresponding'] == '1'))
                continue
            if kind == 'p' and text.startswith('Short title'):
                P('Short title: ' + text.split(':', 1)[1].split('(')[0].strip(), 'Paragraph', align=WD_ALIGN_PARAGRAPH.LEFT); continue
            if kind == 'p' and re.match(r'^\(\d+ words\)$', text): continue
            if kind == 'h2' and text.startswith('1. Introduction'):
                P('MAIN TEXT', 'Paragraph', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT)
                P('Introduction', 'Subhead', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT); continue
            if kind == 'p':
                in_abs = not placed_tab and 'Introduction' not in [p.text for p in doc.paragraphs]
                P(cite(text), 'Abstract/Summary' if in_abs else 'Paragraph'); after_para(text if not in_abs else ''); continue
        if kind == 'h1':
            P({'2. Materials and methods': 'Materials and Methods', '3. Results': 'Results', '4. Discussion': 'Discussion'}.get(text, text), 'Subhead', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT); continue
        if kind == 'h2':
            t = re.sub(r'^\d+\.\d+\.\s*', '', text)
            t = {'Experimental and technical design': 'Experimental design', 'Statistics and software': 'Statistical analysis'}.get(t, t)
            P(t, 'Level 2 Head', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT); continue
        P(cite(text)); after_para(text)

# Methods：把 AI 使用一節移到 Statistical analysis 之前
paras = doc.paragraphs
def find(t): return next(i for i, p in enumerate(paras) if p.text == t)
ia, isa = find('Use of AI-assisted tools'), find('Statistical analysis')
ires = find('Results')
ai_block = [paras[i]._p for i in range(ia, ires)]
for el in ai_block: el.getparent().remove(el)
anchor = doc.paragraphs[find('Statistical analysis')]._p
for el in ai_block: anchor.addprevious(el)

# Acknowledgments 與聲明
P('Acknowledgments', 'Subhead', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT)
ai_txt = ' '.join(l.strip() for l in open(os.path.join(R, 'CSBJ投稿', 'declarations', 'Acknowledgments_AI_draft_20261003.md'), encoding='utf-8').read().split('\n')
                  if l.strip() and not l.startswith('#') and not l.startswith('[FILL'))
p = P('', 'Acknowledgement'); r = p.add_run('Acknowledgments: '); r.bold = True
p.add_run('General: ' + cite(ai_txt).replace('Section 2.16', 'Materials and Methods (Use of AI-assisted tools)').replace('Supplementary Methods S1', 'the Supplementary Methods (section 3)') + ' [FILL: other acknowledgments]')
for head, txt in [('Author contributions: ', open(os.path.join(R, 'CSBJ投稿', 'declarations', 'CRediT_20261004.md'), encoding='utf-8').read().strip()),
                  ('Funding: ', open(os.path.join(R, 'CSBJ投稿', 'declarations', 'Funding_20261004.md'), encoding='utf-8').read().strip()),   # 使用者 2026-10-04 提供
                  ('Competing interests: ', 'The authors declare that they have no competing interests.'),   # 使用者 2026-10-04
                  ('Data Availability: ', 'All expression and clinical data are publicly available: TCGA-BLCA (UCSC Xena GDC hub and TCGA-CDR), GEO accessions GSE13507, GSE31684, GSE32894, GSE48075, GSE176307 and GSE87304, ArrayExpress E-MTAB-4321 (UROMOL) and the IMvigor210CoreBiologies R package. Extracted signature data, independence flags, the protocol with its deviation log, all analysis code and result tables are available at https://github.com/ocean6316/bladder-immune-signature-benchmark (to be made public on publication) and archived at Zenodo (https://doi.org/10.5281/zenodo.23132808).')]:
    p = P('', 'Acknowledgement'); r = p.add_run(head); r.bold = True; p.add_run(txt)

# 參考文獻
P('References', 'Subhead', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT)
for i, k in enumerate(order, 1):
    P(f'[{i}] ' + refs[k]['text'], 'References and notes', align=WD_ALIGN_PARAGRAPH.LEFT)
uncited = [k for k in refs if k not in order]
# 補充資料清單
P('Supplementary Materials', 'SOMHead', bold=True, align=WD_ALIGN_PARAGRAPH.LEFT)
for t in ['Supplementary Methods: (1) search strategy and screening; (2) software and package versions; (3) AI-assisted tools, versions and full prompts.',
          'Figs. S1 to S5', 'Tables S1 to S17', 'Data files S1 to S4 (CSV): all performance estimates; reporting-quality scores; core-gene frequencies; concordance sensitivity analyses.']:
    P(t, 'Paragraph', align=WD_ALIGN_PARAGRAPH.LEFT)
out = os.path.join(R, 'CSBJ投稿', f'Manuscript_CSBJ_draft_{date}.docx')
import tempfile, shutil
tmp = os.path.join(tempfile.gettempdir(), 'ms_tmp.docx'); doc.save(tmp); shutil.copy(tmp, out)
with open(os.path.join(R, 'CSBJ投稿', 'references', f'reference_order_{date}.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.writer(f); w.writerow(['n', 'key', 'pmid']); [w.writerow([i, k, refs[k]['pmid']]) for i, k in enumerate(order, 1)]
print('refs cited', len(order), '| uncited', uncited, '| figs', sorted(placed_fig), '| tables', sorted(placed_tab))
