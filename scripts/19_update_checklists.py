# 19_update_checklists.py — 依使用者後續提供的聲明資料（經費、IRB、利益衝突等），逐列更新 PRISMA 2020 與 TRIPOD+AI 檢查表。
# CSV 與 Word 版（Reporting_checklists_PRISMA2020_TRIPOD-AI_20261004.docx）同步改寫；以 (檢查表, item) 定位，location 與 comment、status 整格取代。
# 新的聲明到齊時，在 UPDATES 加列後重跑。
# 用法：python scripts/19_update_checklists.py
import csv, os, shutil, tempfile
import docx

D = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919\CSBJ投稿\supplementary\checklists'
FILES = {'PRISMA': 'PRISMA2020_checklist_20261004.csv', 'TRIPOD': 'TRIPOD_AI_checklist_20261004.csv'}
DOCX = 'Reporting_checklists_PRISMA2020_TRIPOD-AI_20261004.docx'
FUND = 'Funding statement lists the National Science and Technology Council, Taiwan, and Kaohsiung Medical University grants and states that the funders had no role in study design, data collection, analysis, interpretation, the decision to publish or manuscript preparation.'

# (檢查表, item, section 前綴（item 編號重複時用以區分）, location, comment, status)
UPDATES = [
    ('PRISMA', '25', 'Other information', 'Declarations: Funding', FUND, 'Reported'),
    ('PRISMA', 'A11', 'Abstract', 'Not in abstract; Declarations: Funding',
     'Funding sources are given in the Funding declaration. The abstract does not state them because CSBJ requires a plain-language abstract of at most 250 words.', 'Not reported'),
    ('TRIPOD', '18a', 'Open science', 'Declarations: Funding', FUND, 'Reported'),
    # 2026-10-04 使用者：利益衝突「無」；倫理沿用 CIMB 稿的法規免審寫法
    ('PRISMA', '26', 'Other information', 'Declarations: Competing interests', 'The authors declare that they have no competing interests.', 'Reported'),
    ('TRIPOD', '18b', 'Open science', 'Declarations: Competing interests', 'The authors declare that they have no competing interests.', 'Reported'),
    ('TRIPOD', '17', 'Ethical approval', 'Methods: Experimental design',
     'Only public, de-identified data were used; the original studies obtained consent and ethics approval. This secondary analysis was exempt from institutional review board review under Article 5, Paragraph 1 of the Human Subjects Research Act of Taiwan and the Ministry of Health and Welfare announcement Wei-Shu-Yi-Zi No. 1010265075 (5 July 2012).', 'Reported'),
]

def match(row, item, sec): return row['item'] == item and row['section'].startswith(sec)

for key, fn in FILES.items():
    p = os.path.join(D, fn)
    rows = list(csv.DictReader(open(p, encoding='utf-8-sig'))); hdr = list(rows[0].keys())
    for k, item, sec, loc, com, st in UPDATES:
        if k != key: continue
        hit = [r for r in rows if match(r, item, sec)]; assert len(hit) == 1, (k, item, len(hit))
        hit[0].update(location_in_manuscript=loc, how_addressed_or_comment=com, status=st)
    with open(p, 'w', encoding='utf-8-sig', newline='') as f:
        w = csv.DictWriter(f, hdr, quoting=csv.QUOTE_ALL); w.writeheader(); w.writerows(rows)

doc = docx.Document(os.path.join(D, DOCX))
for t, key in zip(doc.tables, ['PRISMA', 'TRIPOD']):
    hdr = [c.text for c in t.rows[0].cells]
    for k, item, sec, loc, com, st in UPDATES:
        if k != key: continue
        hit = [r for r in t.rows[1:] if r.cells[hdr.index('item')].text == item and r.cells[hdr.index('section')].text.startswith(sec)]
        assert len(hit) == 1, (k, item, len(hit))
        for col, val in [('location_in_manuscript', loc), ('how_addressed_or_comment', com), ('status', st)]:
            cell = hit[0].cells[hdr.index(col)]; para = cell.paragraphs[0]
            runs = para.runs
            if runs:
                runs[0].text = val
                for r in runs[1:]: r.text = ''
            else: para.add_run(val)
            for extra in cell.paragraphs[1:]: extra._p.getparent().remove(extra._p)
tmp = os.path.join(tempfile.gettempdir(), 'checklists_tmp.docx'); doc.save(tmp); shutil.copy(tmp, os.path.join(D, DOCX))
for key, fn in FILES.items():
    rows = list(csv.DictReader(open(os.path.join(D, fn), encoding='utf-8-sig')))
    main = [r for r in rows if not r['section'].startswith('Abstract')]
    from collections import Counter
    print(key, 'main', dict(Counter(r['status'] for r in main)))
