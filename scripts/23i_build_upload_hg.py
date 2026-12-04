# 23i_build_upload_hg.py — 整理 Human Genomics 投稿系統（Springer Nature／BMC）要上傳的檔案（2026-11-24）。
# 先跑：JOURNAL=hg python scripts/23_assemble_nc.py、python scripts/25g_build_hg_checklists.py、
#       python scripts/21_cover_letter.py 投稿_HumGenomics/declarations/Cover_letter_HumGenomics_v3_20261124.md 投稿_HumGenomics/declarations/Cover_letter_HumGenomics_v3_20261124.docx、
#       python scripts/23h_graphical_abstract_hg.py、export_pdf.ps1（主稿、補充資料、檢查表、cover letter 轉 PDF）。
# 本刊規定：補充檔命名 Additional file n、每檔 ≤ 20 MB、表格資料用 csv；圖每張另檔（向量 PDF）、單檔 ≤ 10 MB；Graphical abstract 必交（PNG 約 920 × 300）。
# Additional file 編號由 supp_numbering_HumGenomics_20261124.json 的 AF 決定（1 檢查表、2 補充資料、3–9 資料檔）。
# 輸出：投稿_HumGenomics/HG上傳_20261124/（不進 git）。
import json, os, shutil, hashlib
R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
P = os.path.join(R, '投稿_HumGenomics'); D = '20261124'
OUT = os.path.join(P, f'HG上傳_{D}')
if os.path.exists(OUT): shutil.rmtree(OUT)
os.makedirs(OUT)
AF = json.load(open(os.path.join(P, 'supplementary', f'supp_numbering_HumGenomics_{D}.json')))['AF']
src = {'checklists': f'supplementary/checklists/Reporting_checklists_PRISMA2020_TRIPOD-AI_HG_{D}.pdf', 'si': f'Supplementary_Information_HumGenomics_draft_{D}.pdf',
       'fattr': 'supplementary/data/Additional_file_fattr.csv', 'fici': 'supplementary/data/Additional_file_fici.csv'}
src.update({f'data{i}': f'supplementary/data/Supplementary_Data_{i}.csv' for i in range(1, 6)})
assert sorted(AF.values()) == list(range(1, 10)), AF
files = [(f'Manuscript_HumGenomics_draft_{D}.docx', 'Manuscript.docx'), (f'Manuscript_HumGenomics_draft_{D}.pdf', 'Manuscript_check.pdf'),
         (f'declarations/Cover_letter_HumGenomics_v3_{D}.pdf', 'Cover_letter.pdf'), (f'graphical_abstract/Graphical_abstract_HG_{D}.png', 'Graphical_abstract.png')]
files += [(src[k], f'Additional_file_{n}{os.path.splitext(src[k])[1]}') for k, n in sorted(AF.items(), key=lambda x: x[1])]
files += [(f'figures/Figure_{n}.pdf', f'Figure_{n}.pdf') for n in range(1, 6)]
for s, d in files:
    shutil.copy(os.path.join(P, s), os.path.join(OUT, d))
for f in sorted(os.listdir(OUT)):
    p = os.path.join(OUT, f); sz = os.path.getsize(p)
    lim = 10 if f.startswith('Figure') else 20
    assert sz / 1e6 <= lim, (f, sz)
    print(f'{f:28s} {sz / 1e6:6.2f} MB  {hashlib.md5(open(p, "rb").read()).hexdigest()[:8]}')
