# 16_build_references.py — 參考文獻資料庫：以 PMID 向 PubMed（E-utilities esummary）取得書目資料，依 CSBJ 範本格式排版。
# 範本格式：[n] Author surnames and initials. Title. Journal. Year;volume(issue):pages. 作者 11 人以上列前 10 人加 et al.；附 DOI。
# 來源：CSBJ投稿/references/refs_master.csv（key、pmid、manual；非 PubMed 文獻以 manual 欄給全文）＋ 64 篇納入論文（signatures/signature_index.csv，key = signature_id）。
# 用法：python scripts/16_build_references.py
# 輸出：CSBJ投稿/references/refs_formatted_<date>.csv（key、pmid、doi、text、title_check）
import csv, json, os, time, urllib.request, urllib.parse

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
D = os.path.join(R, 'CSBJ投稿', 'references')
date = '20261004'
master = list(csv.DictReader(open(os.path.join(D, 'refs_master.csv'), encoding='utf-8')))
idx = list(csv.DictReader(open(os.path.join(R, 'signatures', 'signature_index.csv'), encoding='utf-8')))
for r in idx:
    master.append(dict(key=r['signature_id'], pmid=r['pmid'], manual=''))
pmids = sorted({m['pmid'] for m in master if m['pmid']})
summ = {}
for i in range(0, len(pmids), 100):
    q = urllib.parse.urlencode({'db': 'pubmed', 'id': ','.join(pmids[i:i + 100]), 'retmode': 'json', 'tool': 'routeC-benchmark', 'email': 'your.email@example.org'})
    with urllib.request.urlopen('https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esummary.fcgi?' + q, timeout=60) as f:
        js = json.load(f)['result']
    for p in pmids[i:i + 100]:
        summ[p] = js.get(p, {})
    time.sleep(0.4)

def fmt(s):
    au = [a['name'] for a in s.get('authors', []) if a.get('authtype', 'Author') == 'Author']
    a = ', '.join(au[:10]) + (', et al.' if len(au) > 10 else '.') if au else ''
    title = s.get('title', '').rstrip('.')
    j = s.get('source', '')
    y = s.get('pubdate', '')[:4]
    vol, iss, pg = s.get('volume', ''), s.get('issue', ''), s.get('pages', '')
    doi = next((x['value'] for x in s.get('articleids', []) if x.get('idtype') == 'doi'), '')
    loc = y + (';' + vol if vol else '') + (f'({iss})' if iss else '') + (':' + pg if pg else '')
    t = f'{a} {title}. {j}. {loc}.'
    if doi: t += f' doi:{doi}'
    return t, doi, title

out = []
for m in master:
    if m.get('manual'):
        out.append(dict(key=m['key'], pmid='', doi='', text=m['manual'], title_check='manual'))
    else:
        t, doi, title = fmt(summ.get(m['pmid'], {}))
        out.append(dict(key=m['key'], pmid=m['pmid'], doi=doi, text=t, title_check=title[:90]))
with open(os.path.join(D, f'refs_formatted_{date}.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=['key', 'pmid', 'doi', 'text', 'title_check']); w.writeheader(); w.writerows(out)
print('references:', len(out), '| missing metadata:', [o['key'] for o in out if not o['text'].strip() or o['text'].startswith(' .')])
for o in out[:45]: print(o['key'], '|', o['title_check'])
