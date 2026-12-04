# 21_cover_letter.py — 由 cover letter md 產生 Word 版，作者清單與署名由 CSBJ投稿/declarations/authors、affiliations CSV 填入（CSBJ 與 Nature 版共用同一份作者表）。
# md 中的 {{AUTHORS}}（每位作者一行：姓名、單位、e-mail）與 {{SIGN}}（通訊作者署名）由本腳本代入；其餘文字照抄。
# 用法：python scripts/21_cover_letter.py [md 路徑] [docx 輸出路徑]
#   預設：CSBJ投稿/declarations/Cover_letter_draft_20261004.md → 同名 .docx
#   Nature 版：python scripts/21_cover_letter.py NatCommun投稿/declarations/Cover_letter_NC_v1_20261005.md NatCommun投稿/declarations/Cover_letter_NC_v1_20261005.docx
import csv, os, shutil, sys, tempfile
import docx
from docx.shared import Pt

D = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919\CSBJ投稿\declarations'
MD = sys.argv[1] if len(sys.argv) > 1 else os.path.join(D, 'Cover_letter_draft_20261004.md')
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(D, 'Cover_letter_draft_20261004.docx')
aff = {r['key']: r['text'] for r in csv.DictReader(open(os.path.join(D, 'affiliations_20261004.csv'), encoding='utf-8'))}
aus = sorted(csv.DictReader(open(os.path.join(D, 'authors_20261004.csv'), encoding='utf-8')), key=lambda r: int(r['order']))
authors = [f"{a['order']}. {a['name']}{' (corresponding author)' if a['corresponding'] == '1' else ''} — " + '; '.join(aff[k] for k in a['affiliations'].split(';')) + f" — {a['email']}" for a in aus]
sign = [f"{a['name']}, {aff[a['affiliations'].split(';')[0]]}, {a['email']}" for a in aus if a['corresponding'] == '1']

doc = docx.Document(); st = doc.styles['Normal']; st.font.name = 'Times New Roman'; st.font.size = Pt(11)
LABELS = ('Related manuscript.', 'Use of AI-assisted tools.', 'Data and code.', 'Authors.')
for line in open(MD, encoding='utf-8').read().split('\n'):
    if line.strip() == '{{AUTHORS}}':
        for t in authors: doc.add_paragraph(t)
    elif line.strip() == '{{SIGN}}':
        for t in sign: doc.add_paragraph(t)
    elif line.strip():
        p = doc.add_paragraph(); r = p.add_run(line); r.bold = line.strip() in LABELS
import datetime   # 2026-11-24（改善方案 A6）：Word 屬性改為第一作者，拿掉 python-docx 預設的作者與註解
cp = doc.core_properties; now = datetime.datetime.now()
cp.author = aus[0]['name']; cp.last_modified_by = aus[0]['name']; cp.comments = ''; cp.revision = 1; cp.created = now; cp.modified = now
tmp = os.path.join(tempfile.gettempdir(), 'cover_tmp.docx'); doc.save(tmp)
shutil.copy(tmp, OUT)
print('written', os.path.basename(OUT), ';', len(authors), 'authors;', len(sign), 'corresponding')
