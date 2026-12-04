# 23g_build_upload_molonc.py — 整理 Molecular Oncology 投稿系統（ScholarOne）要上傳的檔案（2026-11-21）。
# 先跑：JOURNAL=molonc python scripts/23_assemble_nc.py、python scripts/25f_build_molonc_checklists.py、
#       python scripts/21_cover_letter.py 投稿_MolOnc/declarations/Cover_letter_MolOnc_v1_20261121.md 投稿_MolOnc/declarations/Cover_letter_MolOnc_v1_20261121.docx、
#       export_pdf.ps1（主稿、補充資料、檢查表、cover letter 轉 PDF）。
# Appendix S1 = 補充資料 PDF ＋ 檢查表 PDF（PyMuPDF 合併）；Data S1–S7 的對應由 supp_numbering_MolOnc_20261121.json 的 CBM 欄決定；
# 主圖用 results/figures 的向量 PDF（期刊接受 TIFF、EPS、PDF；線條圖建議 PDF）。
# 輸出：投稿_MolOnc/MolOnc上傳_20261121/（不進 git）。
import json, os, re, shutil, hashlib
import pymupdf as fitz
R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
P = os.path.join(R, '投稿_MolOnc'); D = '20261121'
OUT = os.path.join(P, f'MolOnc上傳_{D}'); os.makedirs(OUT, exist_ok=True)
lab = json.load(open(os.path.join(P, 'supplementary', f'supp_numbering_MolOnc_{D}.json')))['CBM']
data_src = {f'data{i}': f'Supplementary_Data_{i}.csv' for i in range(1, 6)}
data_src.update({'fattr': 'Additional_file_fattr.csv', 'fici': 'Additional_file_fici.csv'})
files = [(f'Manuscript_MolOnc_draft_{D}.docx', 'Manuscript.docx'), (f'Manuscript_MolOnc_draft_{D}.pdf', 'Manuscript.pdf'),
         (f'declarations/Cover_letter_MolOnc_v1_{D}.pdf', 'Cover_letter.pdf')]
files += [(f'supplementary/data/{data_src[k]}', v.replace(' ', '_') + '.csv') for k, v in lab.items() if v.startswith('Data S')]
for src, dst in files:
    shutil.copy(os.path.join(P, src), os.path.join(OUT, dst))
app = fitz.open(os.path.join(P, f'Supplementary_Information_MolOnc_draft_{D}.pdf'))
n_si = app.page_count
app.insert_pdf(fitz.open(os.path.join(P, 'supplementary', 'checklists', f'Reporting_checklists_PRISMA2020_TRIPOD-AI_MolOnc_{D}.pdf')))
app.save(os.path.join(OUT, 'Appendix_S1.pdf'), garbage=3, deflate=True, use_objstms=1)   # 物件串流壓縮：11.6 → 7.2 MB（上傳工具單次限 10 MB）
print('Appendix S1 pages', n_si, '+ checklists', app.page_count - n_si)
FIG = os.path.join(R, 'results', 'figures')
for n in range(1, 8):
    f = next(x for x in os.listdir(FIG) if re.match(rf'Figure{n}_.*_20261003\.pdf$', x))
    shutil.copy(os.path.join(FIG, f), os.path.join(OUT, f'Fig{n}.pdf'))
for f in sorted(os.listdir(OUT)):
    p = os.path.join(OUT, f); sz = os.path.getsize(p)
    print(f'{f:22s} {sz / 1e6:6.2f} MB  {hashlib.md5(open(p, "rb").read()).hexdigest()[:8]}')
