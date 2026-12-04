# 23d_build_upload_jtm.py — 把 JTM 投稿檔整理到 投稿_JTM/JTM上傳_<D>/，檔名與正文 Additional files 清單一致。
# 2026-11-11：技術檢查補件版 D = 20261111（正文、SI、編號 json 為新版；檢查表、cover letter 未變，沿用原檔）；另複製補件回覆 PDF。
# 要先跑：JOURNAL=jtm python scripts/23_assemble_nc.py、scripts/25c_build_jtm_checklists.py、scripts/21_cover_letter.py，並以 export_pdf.ps1 匯出 PDF。
import glob, json, os, shutil

J = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919\投稿_JTM'
D = '20261111'
U = os.path.join(J, f'JTM上傳_{D}'); os.makedirs(U, exist_ok=True)
for f in glob.glob(os.path.join(U, 'Additional file *')): os.remove(f)   # 編號改過，舊檔名先清掉
AF = json.load(open(os.path.join(J, 'supplementary', f'supp_numbering_JTM_{D}.json')))['AF']   # 23 寫入的 Additional file 編號（正文首次引用順序）
pairs = [(f'Manuscript_JTM_draft_{D}.docx', 'Manuscript.docx'), (f'Manuscript_JTM_draft_{D}.pdf', 'Manuscript.pdf'),
         (f'Supplementary_Information_JTM_draft_{D}.pdf', f"Additional file {AF['si']}.pdf"),
         (os.path.join('supplementary', 'checklists', 'Reporting_checklists_PRISMA2020_TRIPOD-AI_JTM_20261108.pdf'), f"Additional file {AF['checklists']}.pdf"),
         (os.path.join('declarations', 'Cover_letter_JTM_v2_20261109.pdf'), 'Cover_letter.pdf')]
for i in range(1, 6): pairs.append((os.path.join('supplementary', 'data', f'Supplementary_Data_{i}.csv'), f"Additional file {AF[f'data{i}']}.csv"))
for k in ('fattr', 'fici'): pairs.append((os.path.join('supplementary', 'data', f'Additional_file_{k}.csv'), f'Additional file {AF[k]}.csv'))   # 2026-11-08：成分計畫
pairs.append((os.path.join('declarations', 'Response_technical_check_20261111.pdf'), 'Response_to_technical_check.pdf'))
for n in range(1, 9): pairs.append((os.path.join('figures', f'Figure_{n}.png'), f'Figure_{n}.png'))
for a, b in pairs: shutil.copy(os.path.join(J, a), os.path.join(U, b))
for f in sorted(glob.glob(os.path.join(U, '*'))):
    mb = os.path.getsize(f) / 1e6
    limit = 10 if f.endswith('.png') else 20
    print(f'{os.path.basename(f):32s} {mb:7.2f} MB' + ('  OVER LIMIT' if mb > limit else ''))
