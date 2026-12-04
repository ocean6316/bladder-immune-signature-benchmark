# 13_second_extraction_compare.py — 設計 v2.1 第七節「60 個可評估 signature 的係數正負另做一次獨立第二抽取比對」
# 第二抽取：三個不看第一次抽取結果的 Sonnet subagent，只讀全文與補充資料（signatures/second_extraction/batch{1,2,3}_20261003.csv）。
# 比對：以 (pmid, 模型項) 對齊第一抽取的基因檔（signatures/<pmid>_*.csv）；加權線性以基因、基因對以 a|b（亦接受 b|a 並反轉符號）。
#   符號：第一抽取用 coefficient 的正負，無係數者用 direction（risk +、protective −）；第二抽取用 sign 欄，無則用 direction_stated。
#   一致性以「模型項」與「論文」兩層報告：論文層級任何一項符號不一致或項目缺漏即算不一致（設計第七節）。
# 用法：python scripts/13_second_extraction_compare.py
# 輸出：signatures/second_extraction/comparison_terms_20261003.csv、comparison_papers_20261003.csv；終端摘要
import csv, glob, os, re

ROOT = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
os.chdir(ROOT)
D = 'signatures/second_extraction'

def norm(t):
    t = (t or '').strip().upper().replace(' ', '')
    t = re.sub(r'[\u2010-\u2015\u2212]', '-', t)
    return t

def sign_of(coef, direction):
    c = (coef or '').strip().replace('\u2212', '-').replace('\u2013', '-')
    try:
        v = float(c)
        if v > 0: return '+'
        if v < 0: return '-'
    except ValueError:
        pass
    d = (direction or '').strip().lower()
    return {'risk': '+', 'protective': '-'}.get(d, 'NA')

work = list(csv.DictReader(open(f'{D}/worklist_20261003.csv', encoding='utf-8')))
second = []
for f in sorted(glob.glob(f'{D}/batch[123]_20261003.csv')):
    second += list(csv.DictReader(open(f, encoding='utf-8-sig')))

term_rows, paper_rows = [], []
for w in work:
    pm = w['pmid']
    f1 = glob.glob(f'signatures/{pm}_*.csv')
    first = list(csv.DictReader(open(f1[0], encoding='utf-8-sig'))) if f1 else []
    A = {}
    for r in first:
        g1 = norm(r.get('gene_symbol') or r.get('gene_symbol_reported')); g2 = norm(r.get('gene_symbol_2'))
        key = f'{g1}|{g2}' if g2 else g1
        if key: A[key] = sign_of(r.get('coefficient'), r.get('direction'))
    S = [r for r in second if r['pmid'].strip() == pm]
    notfound = any(norm(r['term']) == 'NOT_FOUND' for r in S)
    B = {}
    for r in S:
        t = norm(r['term'])
        if t == 'NOT_FOUND': continue
        s = (r.get('sign') or '').strip().replace('\u2212', '-')
        s = s if s in ('+', '-') else sign_of(r.get('coefficient'), r.get('direction_stated'))
        B[t] = (s, r.get('confidence', ''), r.get('location', ''))
    matched = agree = 0
    for k, sa in A.items():
        sb = None; how = ''
        if k in B: sb = B[k][0]; how = 'direct'
        elif '|' in k:
            a, b = k.split('|', 1)
            if f'{b}|{a}' in B:
                sb0 = B[f'{b}|{a}'][0]; sb = {'+': '-', '-': '+'}.get(sb0, sb0); how = 'reversed_pair'
        if sb is None:
            term_rows.append(dict(pmid=pm, signature_id=w['signature_id'], term=k, sign_first=sa, sign_second='', status='missing_in_second', match=''))
            continue
        matched += 1
        ok = (sa == sb) or (sa == 'NA' and sb == 'NA')
        agree += ok
        term_rows.append(dict(pmid=pm, signature_id=w['signature_id'], term=k, sign_first=sa, sign_second=sb, status='agree' if ok else 'disagree', match=how))
    extra = [k for k in B if k not in A and not ('|' in k and '|'.join(k.split('|', 1)[::-1]) in A)]
    for k in extra:
        term_rows.append(dict(pmid=pm, signature_id=w['signature_id'], term=k, sign_first='', sign_second=B[k][0], status='extra_in_second', match=''))
    paper_rows.append(dict(pmid=pm, signature_id=w['signature_id'], tier=w['tier'], score_type=w['score_type'], n_first=len(A), n_second=len(B),
                           n_matched=matched, n_sign_agree=agree, n_missing_in_second=len(A) - matched, n_extra_in_second=len(extra), not_found=notfound,
                           paper_consistent=(not notfound and matched == len(A) and agree == matched and not extra)))

with open(f'{D}/comparison_terms_20261003.csv', 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=list(term_rows[0])); w.writeheader(); w.writerows(term_rows)
with open(f'{D}/comparison_papers_20261003.csv', 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=list(paper_rows[0])); w.writeheader(); w.writerows(paper_rows)

nt = sum(p['n_first'] for p in paper_rows); nm = sum(p['n_matched'] for p in paper_rows); na = sum(p['n_sign_agree'] for p in paper_rows)
print(f'papers {len(paper_rows)}; terms first {nt}; matched {nm}; sign agree {na}/{nm} ({100*na/max(nm,1):.1f}%)')
print('papers fully consistent:', sum(p['paper_consistent'] for p in paper_rows), '/', len(paper_rows))
for p in paper_rows:
    if not p['paper_consistent']:
        print(' ', p['signature_id'], p['tier'], p['score_type'], f"first {p['n_first']} second {p['n_second']} matched {p['n_matched']} agree {p['n_sign_agree']} extra {p['n_extra_in_second']} notfound {p['not_found']}")
