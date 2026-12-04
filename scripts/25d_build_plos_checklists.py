# 25d_build_plos_checklists.py — PRISMA 2020 與 TRIPOD+AI 檢查表 PLOS Computational Biology 版（S1 Checklist）。
# 2026-11-13：以 JTM 版 CSV（20261108）為底，機械改：補充表與補充圖編號（JTM → PLOS，依兩份 supp_numbering JSON）、
#   Additional file n → S1 Text／S1 Checklist／Sn Data、章節名（Background → Introduction；Methods → Materials and methods；
#   Conclusions → Discussion, final paragraph；Declarations → 投稿系統欄位）、Fig. → Fig、標題；
#   標題與摘要改寫影響到的列由 投稿_PLOSCB/supplementary/checklists/checklist_overrides_PLOSCB_20261113.json 覆寫（item → [location, comment, status]）。
# JTM 版與其輸出不動。
# 輸出：投稿_PLOSCB/supplementary/checklists/PRISMA2020_checklist_PLOSCB_20261113.csv、TRIPOD_AI_checklist_PLOSCB_20261113.csv、
#       Reporting_checklists_PRISMA2020_TRIPOD-AI_PLOSCB_20261113.docx
import csv, json, os, re, shutil, tempfile
from collections import Counter
import docx
from docx.shared import Pt, Cm
from docx.enum.section import WD_ORIENT

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
SRC = os.path.join(R, '投稿_PLOSCB', 'supplementary', 'checklists')
jtm = json.load(open(os.path.join(R, '投稿_JTM', 'supplementary', 'supp_numbering_JTM_20261111.json')))
pls = json.load(open(os.path.join(R, '投稿_PLOSCB', 'supplementary', 'supp_numbering_PLOSCB_20261113.json')))
mapT = {str(v): pls['ST'][k] for k, v in jtm['ST'].items()}
mapF = {str(v): pls['SF'][k] for k, v in jtm['SF'].items()}
NT, NF = len(pls['ST']), len(pls['SF'])
AFLAB = {str(n): pls['PLOS'][k] for k, n in jtm['AF'].items()}   # JTM Additional file 編號 → PLOS 名稱
OLD_TITLE = 'Only 2 of 51 published immune gene signatures for bladder cancer reproduced in every eligible independent cohort: a systematic re-evaluation'
TITLE = 'Benchmarking 60 published immune gene signatures for bladder cancer against random gene sets and clinical variables'
OVR = json.load(open(os.path.join(SRC, 'checklist_overrides_PLOSCB_20261113.json'), encoding='utf-8')) if os.path.exists(os.path.join(SRC, 'checklist_overrides_PLOSCB_20261113.json')) else {}


def remap_list(m, mp, pre):   # 'Tables S4 and S7' 這類片段內的每個編號改成新編號；範圍展開後重編（全範圍 S1-Sn 不變）
    s = m.group(0); n_all = len(mp)
    def rng_(x):
        a, b = int(x.group(1)), int(x.group(2))
        if a == 1 and b == n_all: return x.group(0)
        new = sorted(mp[str(i)] for i in range(a, b + 1))
        return 'S' + ', S'.join(str(i) for i in new) if new != list(range(new[0], new[-1] + 1)) else f'S{new[0]}-S{new[-1]}'
    s = re.sub(r'S(\d+)[-–]S(\d+)', lambda x: '@@' + rng_(x).replace('S', '§') + '@@', s)
    s = re.sub(r'S(\d+)', lambda x: 'S' + str(mp[x.group(1)]), s)
    return s.replace('§', 'S').replace('@@', '')


def af_many(s):   # 'Additional files 3 and 5-8' → PLOS 名稱清單
    ns = []
    for part in re.split(r', | and ', s):
        a, _, b = part.partition('-')
        ns += [str(i) for i in range(int(a), int(b or a) + 1)]
    labs = [AFLAB[n] for n in ns]
    return ', '.join(labs[:-1]) + ' and ' + labs[-1] if len(labs) > 1 else labs[0]


def mech(t, loc=False):
    t = t.replace(OLD_TITLE, TITLE)
    t = re.sub(r'Tables? S\d+(?:(?:, | and |-|–)S\d+)*', lambda m: remap_list(m, mapT, 'S'), t)
    t = re.sub(r'Figs?\. S\d+[A-C]?(?:(?:, | and |-|–)S\d+[A-C]?)*', lambda m: remap_list(m, mapF, 'S'), t)
    t = re.sub(r'Additional files ((?:\d+(?:-\d+)?(?:, | and )?)+)', lambda m: af_many(m.group(1).rstrip(', ')), t)
    t = re.sub(r'Additional file (\d+)', lambda m: AFLAB[m.group(1)], t)
    t = re.sub(r'\b(Figs?)\.(?= ?S?\d)', r'\1', t)
    t = t.replace('Declarations: Availability of data and materials', 'Data Availability Statement (submission system)')
    t = t.replace('Declarations: Funding', 'Financial disclosure (submission system)')
    t = t.replace('Declarations: Competing interests', 'Competing interests (submission system)')
    t = t.replace('Declarations', 'submission-system statements')
    if loc:
        t = re.sub(r'\bBackground\b', 'Introduction', t)
        t = re.sub(r'(?<!Supplementary )\bMethods\b', 'Materials and methods', t)
        t = re.sub(r'\bConclusions\b', 'Discussion (final paragraph)', t)
    t = t.replace('Journal of Translational Medicine', 'PLOS Computational Biology')
    return t


def build(name, key, jtm_file):
    rows = list(csv.DictReader(open(os.path.join(SRC, jtm_file), encoding='utf-8-sig')))
    hdr = list(rows[0].keys())
    for r in rows:
        r['location_in_manuscript'] = mech(r['location_in_manuscript'], loc=True)
        r['how_addressed_or_comment'] = mech(r['how_addressed_or_comment'])
        o = OVR.get(f"{key}:{r['item']}")
        if o and not (r['section'].startswith('Abstract checklist') and not r['item'].startswith('A')):
            r['location_in_manuscript'], r['how_addressed_or_comment'] = o[0], o[1]
            if o[2]: r['status'] = o[2]
    with open(os.path.join(SRC, f'{name}_checklist_PLOSCB_20261113.csv'), 'w', newline='', encoding='utf-8-sig') as f:
        w = csv.DictWriter(f, fieldnames=hdr); w.writeheader(); w.writerows(rows)
    return hdr, rows


pH, P_ = build('PRISMA2020', 'P', 'PRISMA2020_checklist_JTM_20261108.csv')
tH, T_ = build('TRIPOD_AI', 'T', 'TRIPOD_AI_checklist_JTM_20261108.csv')

doc = docx.Document(); st = doc.styles['Normal']; st.font.name = 'Arial'; st.font.size = Pt(9)
sec = doc.sections[0]; sec.orientation = WD_ORIENT.LANDSCAPE; sec.page_width, sec.page_height = sec.page_height, sec.page_width
for m in ('left_margin', 'right_margin', 'top_margin', 'bottom_margin'): setattr(sec, m, Cm(1.5))
doc.add_heading('S1 Checklist. Reporting checklists', 0)
DATA = ', '.join(sorted((v for v in pls['PLOS'].values() if v.endswith('Data')), key=lambda v: int(v[1:].split()[0])))


def add_table(title, hdr, rows, widths):
    doc.add_heading(title, 1)
    doc.add_paragraph(f'Manuscript: "{TITLE}" (PLOS Computational Biology). Locations refer to the section headings of the main text (Abstract, Author summary, Introduction, Results, Discussion, Materials and methods with its subsections), '
                      f'S1 Text (Supplementary Methods, Figs S1-S{NF}, Tables S1-S{NT}), {DATA} and the statements entered in the submission system.')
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
tmp = os.path.join(tempfile.gettempdir(), 'checklists_plos_tmp.docx'); doc.save(tmp)
shutil.copy(tmp, os.path.join(SRC, 'Reporting_checklists_PRISMA2020_TRIPOD-AI_PLOSCB_20261113.docx'))
print('overrides', len(OVR))
for name, rows in (('PRISMA', P_), ('TRIPOD', T_)):
    print(name, len(rows), dict(Counter(r['status'] for r in rows)))
    for r in rows:
        tx = r['location_in_manuscript'] + ' || ' + r['how_addressed_or_comment']
        if re.search(r'Additional file|Fig\. |Background|structured|Keywords|Conclusions|cannot be resolved|JTM|Translational', tx):
            print('  CHECK', r['item'], '|', tx[:300])
