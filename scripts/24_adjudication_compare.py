"""人工裁定比對：張君愷（主）與張浩瀚（次）兩份裁定表。

1. 把張君愷回覆（使用者 2026-10-08 由 LINE 截圖轉貼，存為 張君愷_回覆_20261008.csv）寫進他的裁定表。
2. 算一致率與 Cohen's kappa（全部與分項目）。
3. 產出不一致題目的討論表（不含原 Claude 裁定，避免影響討論）。
執行順序：先 24 再 08h（重跑本腳本會重建討論表、清空 08h 寫入的共識欄）。
"""
import csv
import shutil
from collections import defaultdict
from pathlib import Path

import openpyxl
from openpyxl.styles import Alignment, Font, PatternFill

D = Path(__file__).resolve().parents[1] / 'NatCommun投稿' / '人工裁定_20261004'
K_XLSX = D / '裁定表_張君愷_主裁定者.xlsx'
H_XLSX = D / '裁定表_張浩瀚_第二裁定者.xlsx'
K_CSV = D / '張君愷_回覆_20261008.csv'
OUT_XLSX = D / '討論表_不一致題目_20261008.xlsx'
OUT_MD = D / '比對結果_20261008.md'
COL_DEC = 13  # 「您的裁定（0 或 1）」


def kappa(a, b):
    n = len(a)
    po = sum(x == y for x, y in zip(a, b)) / n
    pa, pb = sum(a) / n, sum(b) / n
    pe = pa * pb + (1 - pa) * (1 - pb)
    return po, (po - pe) / (1 - pe) if pe < 1 else float('nan')


k_dec = {int(r['編號']): int(r['裁定']) for r in csv.DictReader(open(K_CSV, encoding='utf-8'))}
assert sorted(k_dec) == list(range(1, 36)) and set(k_dec.values()) <= {0, 1}

# 1. 寫進張君愷的表（先備份一次）
bak = D / '裁定表_張君愷_主裁定者_空白原檔_20261004.xlsx'
if not bak.exists():
    shutil.copy2(K_XLSX, bak)
wb = openpyxl.load_workbook(K_XLSX)
ws = wb['裁定']
for row in ws.iter_rows(min_row=2):
    if row[0].value:
        row[COL_DEC - 1].value = k_dec[int(row[0].value)]
wb.save(K_XLSX)

# 2. 比對
h_ws = openpyxl.load_workbook(H_XLSX)['裁定']
rows = [r for r in h_ws.iter_rows(min_row=2, values_only=True) if r[0]]
h = [int(r[COL_DEC - 1]) for r in rows]
k = [k_dec[int(r[0])] for r in rows]
po, kap = kappa(h, k)
by_item = defaultdict(lambda: [[], []])
for r, x, y in zip(rows, h, k):
    by_item[r[4]][0].append(x)
    by_item[r[4]][1].append(y)
dis = [(r, x, y) for r, x, y in zip(rows, h, k) if x != y]

# 3. 討論表
wb2 = openpyxl.Workbook()
w = wb2.active
w.title = '討論'
hdr = ['編號', 'PMID', '第一作者與年份', '項目', '判定規則', '證據位置（盲性摘錄）', '證據原文（盲性摘錄，請以原文為準）',
       '全文檔', '張浩瀚', '張君愷', '共識裁定（0 或 1）', '討論備註']
w.append(hdr)
for r, x, y in dis:
    w.append([r[0], r[1], r[2], r[4], r[5], r[9], r[10], r[11], x, y, None, None])
widths = [6, 11, 16, 6, 60, 30, 70, 22, 8, 8, 12, 30]
for i, wd in enumerate(widths, 1):
    w.column_dimensions[openpyxl.utils.get_column_letter(i)].width = wd
for c in w[1]:
    c.font = Font(bold=True)
    c.fill = PatternFill('solid', fgColor='DDEBF7')
for row in w.iter_rows(min_row=2):
    for c in row:
        c.alignment = Alignment(wrap_text=True, vertical='top')
    row[10].fill = PatternFill('solid', fgColor='FFF2CC')
w.freeze_panes = 'B2'
n2 = wb2.create_sheet('說明')
for line in ['兩位裁定者判定不同的題目；請兩人一起看原文與判定規則，決定共識裁定。',
             '判定以規則字面為準；規則本身無法決定時，依「有疑問時填 0」。',
             '討論後仍無共識者，以主裁定者（張君愷）的判定為準，並在討論備註註明「無共識，依主裁定者」。',
             '本表不含原 Claude 裁定與其他裁定結果。']:
    n2.append([line])
wb2.save(OUT_XLSX)

# 摘要
lines = ['# 人工裁定比對結果（2026-10-08）', '',
         '張君愷（主裁定者）回覆由使用者 2026-10-08 以 LINE 截圖轉貼，原始紀錄 `張君愷_回覆_20261008.csv`，已寫入其裁定表。',
         '比對腳本 `scripts/24_adjudication_compare.py`；本摘要不含原 Claude 裁定。', '',
         f'- 題數 35；判 1 的題數：張浩瀚 {sum(h)}、張君愷 {sum(k)}。',
         f'- 一致 {sum(x == y for x, y in zip(h, k))} 題（{po:.1%}），Cohen\'s kappa {kap:.2f}。',
         f'- 不一致 {len(dis)} 題：張浩瀚 1／張君愷 0 有 {sum(x == 1 for _, x, _ in dis)} 題，張浩瀚 0／張君愷 1 有 {sum(x == 0 for _, x, _ in dis)} 題。',
         '', '| 項目 | 題數 | 一致 | 不一致 |', '|---|---|---|---|']
for it in sorted(by_item):
    a, b = by_item[it]
    m = sum(x == y for x, y in zip(a, b))
    lines.append(f'| {it} | {len(a)} | {m} | {len(a) - m} |')
lines += ['', '## 不一致題目', '', '| 編號 | PMID | 文章 | 項目 | 張浩瀚 | 張君愷 |', '|---|---|---|---|---|---|']
for r, x, y in dis:
    lines.append(f'| {r[0]} | {r[1]} | {r[2]} | {r[4]} | {x} | {y} |')
OUT_MD.write_text('\n'.join(lines) + '\n', encoding='utf-8')
print('\n'.join(lines))
