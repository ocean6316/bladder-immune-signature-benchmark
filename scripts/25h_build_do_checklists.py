# 25h_build_do_checklists.py — PRISMA 2020 與 TRIPOD+AI 檢查表 Discover Oncology 版（Online Resource 1，獨立 PDF）。
# 2026-11-27：以 HG 版 CSV（25g 輸出，已隨資料夾複製到 投稿_DiscoverOnc/supplementary/checklists/）為底，機械改：
#   Additional file(s) → Online Resource(s)；補充表依兩份 supp_numbering JSON 重編（DO 版圖說就地插入，S6／S7 對調）；
#   主圖與 12b 補充圖（qualfig、coregenes）面板改小寫；Background（正文一節）→ Introduction（摘要的 Background 段落標籤不動）；
#   Discussion 限制段 → Limitations 一節；圖說位置改為「每張圖第一次被引用的段落之後」；摘要字數改 247、上限 250；期刊名。
# 先跑：JOURNAL=do python scripts/23_assemble_nc.py（產生 supp_numbering_DiscoverOnc_20261127.json）。
# 輸出：投稿_DiscoverOnc/supplementary/checklists/PRISMA2020_checklist_DO_20261127.csv、TRIPOD_AI_checklist_DO_20261127.csv、
#       Reporting_checklists_PRISMA2020_TRIPOD-AI_DO_20261127.docx
import csv, json, os, re, shutil, tempfile, datetime
from collections import Counter
import docx
from docx.shared import Pt, Cm
from docx.enum.section import WD_ORIENT

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
P = os.path.join(R, '投稿_DiscoverOnc'); SRC = os.path.join(P, 'supplementary', 'checklists')
hg = json.load(open(os.path.join(P, 'supplementary', 'supp_numbering_HumGenomics_20261124.json')))
do = json.load(open(os.path.join(P, 'supplementary', 'supp_numbering_DiscoverOnc_20261127.json')))
assert hg['SF'] == do['SF'] and hg['AF'] == do['AF'], 'only Table S numbering is expected to differ'
mapT = {str(v): str(do['ST'][k]) for k, v in hg['ST'].items()}   # HG 表號 → DO 表號
LOWF = {str(do['SF'][k]) for k in ('qualfig', 'coregenes', 'prisma')}   # 12b 產生、面板已改小寫的補充圖
NT, NF = len(do['ST']), len(do['SF'])
SI_AF, CL_AF = do['AF']['si'], do['AF']['checklists']
TITLE = 'Benchmarking 60 published immune gene signatures for bladder cancer against random gene sets and clinical variables'
ABS_WORDS = 247

FIXED = [   # (舊, 新, 至少命中次數)；全部欄位都套
    ('262 words, limit 350', f'{ABS_WORDS} words, limit 250', 2),
    ('Figure titles and legends section (Figs. 1-5)', 'figure legends placed after the paragraph that first cites each figure (Figs. 1-5)', 1),
    ('Figure titles and legends section;', 'placed after the paragraph that first cites each figure;', 1),
    ('Discussion, paragraph 7 (limitations)', 'Limitations', 2),
    ('Discussion, limitations paragraph', 'Limitations', 1),
    ('Discussion, paragraph 7', 'Limitations', 3),
    ('; paragraph 7 (undisclosed cohort use, missing full text and coefficients)', '; Limitations (undisclosed cohort use, missing full text and coefficients)', 1),
    ('Background, last paragraph', 'Introduction, last paragraph', 2),
    ('Background, paragraphs', 'Introduction, paragraphs', 3),
    ('Human Genomics', 'Discover Oncology', 0),
]
HITS = Counter()


def tables(m):   # 'Table S7'、'Tables S7 and S11' → DO 表號
    return re.sub(r'S(\d+)', lambda x: 'S' + mapT[x.group(1)], m.group(0))


def mech(t):
    for a, b, _ in FIXED:
        if a in t: HITS[a] += t.count(a); t = t.replace(a, b)
    t = re.sub(r'Tables? S\d+(?:(?:, | and |-|–)S\d+)*', tables, t)
    t = re.sub(r'(Figs?\. \d)([A-C])', lambda m: m.group(1) + m.group(2).lower(), t)
    t = re.sub(r'(Figs?\. S(\d+))([A-C])', lambda m: m.group(1) + (m.group(3).lower() if m.group(2) in LOWF else m.group(3)), t)
    t = t.replace('Additional files', 'Online Resources').replace('Additional file', 'Online Resource')
    return t


def build(name):
    rows = list(csv.DictReader(open(os.path.join(SRC, f'{name}_checklist_HG_20261124.csv'), encoding='utf-8-sig')))
    hdr = list(rows[0].keys())
    for r in rows:
        for c in ('location_in_manuscript', 'how_addressed_or_comment'): r[c] = mech(r[c])
    with open(os.path.join(SRC, f'{name}_checklist_DO_20261127.csv'), 'w', newline='', encoding='utf-8-sig') as f:
        w = csv.DictWriter(f, fieldnames=hdr); w.writeheader(); w.writerows(rows)
    return hdr, rows


pH, P_ = build('PRISMA2020')
tH, T_ = build('TRIPOD_AI')
for a, b, n in FIXED: assert HITS[a] >= n, (a, HITS[a], n)
aus = sorted(csv.DictReader(open(os.path.join(R, 'CSBJ投稿', 'declarations', 'authors_20261004.csv'), encoding='utf-8')), key=lambda r: int(r['order']))

doc = docx.Document(); st = doc.styles['Normal']; st.font.name = 'Arial'; st.font.size = Pt(9)
sec = doc.sections[0]; sec.orientation = WD_ORIENT.LANDSCAPE; sec.page_width, sec.page_height = sec.page_height, sec.page_width
for m in ('left_margin', 'right_margin', 'top_margin', 'bottom_margin'): setattr(sec, m, Cm(1.5))
doc.add_heading(f'Online Resource {CL_AF}: Reporting checklists', 0)


def add_table(title, hdr, rows, widths):
    doc.add_heading(title, 1)
    doc.add_paragraph(f'Manuscript: "{TITLE}" (Discover Oncology). Locations refer to the section headings of the main text (Abstract, Introduction, Methods with its subsections, Results, Discussion, Limitations, Conclusions and Declarations), '
                      f'Online Resource {SI_AF} (Supplementary Methods, Figs. S1-S{NF}, Tables S1-S{NT}) and the data files (Online Resources 3-9).')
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
cp = doc.core_properties; now = datetime.datetime.now()
cp.author = aus[0]['name']; cp.last_modified_by = aus[0]['name']; cp.comments = ''; cp.revision = 1; cp.created = now; cp.modified = now
tmp = os.path.join(tempfile.gettempdir(), 'checklists_do_tmp.docx'); doc.save(tmp)
shutil.copy(tmp, os.path.join(SRC, 'Reporting_checklists_PRISMA2020_TRIPOD-AI_DO_20261127.docx'))
print('hits', dict(HITS), '| SI = Online Resource', SI_AF, '| checklists = Online Resource', CL_AF, '| table remap', {k: v for k, v in mapT.items() if k != v})
for name, rows in (('PRISMA', P_), ('TRIPOD', T_)):
    print(name, len(rows), dict(Counter(r['status'] for r in rows)))
    for r in rows:
        tx = r['location_in_manuscript'] + ' || ' + r['how_addressed_or_comment']
        if re.search(r'Additional file|Background,? (?:section|paragraph)|Figure titles|Human Genomics|limitations paragraph|paragraph 7|Limitations, paragraph', tx):
            print('  CHECK', f'{name[0]}:{r["item"]}', '|', tx[:240])
