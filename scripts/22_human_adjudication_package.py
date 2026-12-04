# 22_human_adjudication_package.py — 為報告品質評分的 35 項不一致產生人工裁定包（改投 Nature Communications 前，使用者 2026-10-04 決定改由人裁定）。
# 原裁定（2026-10-03）由 Claude 完成；本包給主裁定者（第二作者張君愷，未看過原裁定；2026-10-05 使用者決定取代原規劃的 Martin）與第一作者（第二裁定者，曾為評分者 2 且看過原裁定）各自獨立填寫。
# 表中只列三位評分者的分數、盲性證據摘錄的位置與原文、全文檔位置；不列 Claude 的裁定（final、rule、decision_note）與證據摘錄者的建議分數（evidence_proposed）。
# 用法：python scripts/22_human_adjudication_package.py
# 輸出：NatCommun投稿/人工裁定_20261004/（說明、兩份空白裁定表、全文資料夾）
import csv, glob, os, re, shutil
import openpyxl
from openpyxl.styles import Alignment, Font, PatternFill

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
OUT = os.path.join(R, 'NatCommun投稿', '人工裁定_20261004')
os.makedirs(os.path.join(OUT, 'fulltext'), exist_ok=True)

rules = open(os.path.join(R, 'signatures', '報告品質評分規範_v1_20260929.md'), encoding='utf-8').read()
DEF = {}
for m in re.finditer(r'### (q\d) (.+?)\n(.*?)(?=\n### |\n## )', rules, re.S):
    DEF[m.group(1)] = m.group(2).strip() + '\n' + m.group(3).strip()

idx = {r['pmid']: r for r in csv.DictReader(open(os.path.join(R, 'signatures', 'signature_index.csv'), encoding='utf-8'))}
rec = list(csv.DictReader(open(os.path.join(R, 'signatures', 'quality_adjudication_record_20261003.csv'), encoding='utf-8')))
rec.sort(key=lambda r: (r['pmid'], r['item']))

# 全文：md（PMC 轉檔）、pdf、補充資料資料夾；複製到包內，供兩位裁定者使用（僅限作者內部，不外流）
ft = {}
for pmid in sorted({r['pmid'] for r in rec}):
    files = glob.glob(os.path.join(R, 'literature', 'fulltext_md', pmid + '*.md')) + glob.glob(os.path.join(R, 'literature', 'fulltext_pdf', pmid + '*.pdf'))
    names = []
    for f in files:
        shutil.copy(f, os.path.join(OUT, 'fulltext', os.path.basename(f))); names.append(os.path.basename(f))
    sd = os.path.join(R, 'literature', 'fulltext_supp', pmid)
    if os.path.isdir(sd):
        dst = os.path.join(OUT, 'fulltext', pmid + '_supp')
        if os.path.isdir(dst): shutil.rmtree(dst)
        shutil.copytree(sd, dst, ignore=lambda d, fs: [x for x in fs if os.path.getsize(os.path.join(d, x)) > 10e6])
        names.append(pmid + '_supp/')
    ft[pmid] = '; '.join(names) or '無本地全文（請以 DOI 取得）'

HDR = ['編號', 'PMID', '第一作者與年份', 'DOI', '項目', '判定規則（評分規範第三節）', '評分者1（Sonnet）', '評分者2（第一作者，限 12 篇樣本）', '評分者3（Codex）',
       '證據位置（盲性摘錄）', '證據原文（盲性摘錄，僅供參考，請以原文為準）', '全文檔', '您的裁定（0 或 1）', '依據位置', '備註']
def sheet(path, who):
    wb = openpyxl.Workbook(); ws = wb.active; ws.title = '裁定'
    ws.append(HDR)
    for c in ws[1]: c.font = Font(bold=True); c.fill = PatternFill('solid', fgColor='DDEBF7'); c.alignment = Alignment(wrap_text=True, vertical='top')
    for i, r in enumerate(rec, 1):
        ix = idx.get(r['pmid'], {})
        ws.append([i, r['pmid'], f"{ix.get('first_author', '')} {ix.get('year', '')}", ix.get('doi', ''), r['item'], DEF.get(r['item'], ''),
                   r['rater1_sonnet'], r['rater2_user'] if r['in_user_sample'] == 'True' else '（非樣本）', r['rater3_codex'],
                   r['evidence_location'], r['evidence_quotes'], ft[r['pmid']], '', '', ''])
    widths = [5, 10, 16, 22, 5, 50, 8, 10, 8, 28, 60, 22, 10, 20, 24]
    for col, w in zip('ABCDEFGHIJKLMNO', widths): ws.column_dimensions[col].width = w
    for row in ws.iter_rows(min_row=2):
        for c in row: c.alignment = Alignment(wrap_text=True, vertical='top')
        row[12].fill = PatternFill('solid', fgColor='FFF2CC')
    ws.freeze_panes = 'C2'
    info = wb.create_sheet('說明')
    for line in [f'裁定者：{who}', '請只依論文本身（正文、表、圖、補充資料）與判定規則決定 0 或 1；有疑問時依規則填 0 並在備註說明。',
                 '請勿與另一位裁定者討論，也不要參考任何其他裁定結果；兩人都填完後再一起比對。', '證據摘錄由一個看不到任何評分的 AI 從原文擷取，可能不完整，請回原文確認。',
                 '全文檔僅供本研究作者內部使用，請勿外流。']:
        info.append([line])
    info.column_dimensions['A'].width = 120
    wb.save(path)
sheet(os.path.join(OUT, '裁定表_張君愷_主裁定者.xlsx'), '張君愷（主裁定者）')
sheet(os.path.join(OUT, '裁定表_張浩瀚_第二裁定者.xlsx'), '張浩瀚（第二裁定者）')
print('items', len(rec), '| papers', len(ft), '| no local fulltext', [p for p, v in ft.items() if v.startswith('無')])

# 給主裁定者的壓縮檔（只含說明、他的裁定表與全文；不含第一作者的裁定表）
import zipfile
zp = os.path.join(R, 'NatCommun投稿', '給張君愷_評分裁定_20261005.zip')
with zipfile.ZipFile(zp, 'w', zipfile.ZIP_DEFLATED) as z:
    z.write(os.path.join(OUT, '00_裁定說明_20261004.md'), '給張君愷_評分裁定/00_裁定說明.md')
    z.write(os.path.join(OUT, '裁定表_張君愷_主裁定者.xlsx'), '給張君愷_評分裁定/裁定表_張君愷_主裁定者.xlsx')
    for root, dirs, files in os.walk(os.path.join(OUT, 'fulltext')):
        for fn in files:
            p = os.path.join(root, fn); z.write(p, os.path.join('給張君愷_評分裁定', os.path.relpath(p, OUT)))
print('zip', os.path.basename(zp), round(os.path.getsize(zp) / 1e6, 1), 'MB')
