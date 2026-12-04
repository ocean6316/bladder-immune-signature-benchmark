# 23f_build_upload_plos.py — 整理 PLOS Computational Biology 投稿系統要上傳的檔案（2026-11-13）。
# 先跑：JOURNAL=ploscb python scripts/23_assemble_nc.py、python scripts/25d_build_plos_checklists.py、
#       export_pdf.ps1（主稿、S1 Text、檢查表、cover letter 轉 PDF）。
# 補充檔名依 PLOS 規定（S1 Text、S1 Checklist、S1–S7 Data）；Sn Data 的對應由 supp_numbering_PLOSCB_20261113.json 的 PLOS 欄決定。
# 輸出：投稿_PLOSCB/PLOSCB上傳_20261113/（不進 git）。
import json, os, shutil, hashlib
R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
P = os.path.join(R, '投稿_PLOSCB'); D = '20261113'
OUT = os.path.join(P, f'PLOSCB上傳_{D}'); os.makedirs(OUT, exist_ok=True)
lab = json.load(open(os.path.join(P, 'supplementary', f'supp_numbering_PLOSCB_{D}.json')))['PLOS']
data_src = {f'data{i}': f'Supplementary_Data_{i}.csv' for i in range(1, 6)}
data_src.update({'fattr': 'Additional_file_fattr.csv', 'fici': 'Additional_file_fici.csv'})
files = [(f'Manuscript_PLOSCB_draft_{D}.docx', 'Manuscript.docx'), (f'Manuscript_PLOSCB_draft_{D}.pdf', 'Manuscript.pdf'),
         (f'Supplementary_Information_PLOSCB_draft_{D}.pdf', 'S1_Text.pdf'),
         (f'supplementary/checklists/Reporting_checklists_PRISMA2020_TRIPOD-AI_PLOSCB_{D}.pdf', 'S1_Checklist.pdf'),
         (f'Cover_letter_PLOSCB_v2_{D}.pdf', 'Cover_letter.pdf')]
files += [(f'supplementary/data/{data_src[k]}', v.replace(' ', '_') + '.csv') for k, v in lab.items() if v.endswith('Data')]
files += [(f'figures/Fig{n}.png', f'Fig{n}.png') for n in range(1, 9)]
for src, dst in files:
    shutil.copy(os.path.join(P, src), os.path.join(OUT, dst))
for f in sorted(os.listdir(OUT)):
    p = os.path.join(OUT, f); sz = os.path.getsize(p)
    assert sz < 20 * 1024 * 1024, f
    print(f'{f:22s} {sz / 1e6:6.2f} MB  {hashlib.md5(open(p, "rb").read()).hexdigest()[:8]}')
