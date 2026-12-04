# 23j_build_upload_do.py — 整理 Discover Oncology 投稿系統（Springer Nature Snapp）要上傳的檔案（2026-11-27；以 23i HG 版為底）。
# 先跑：JOURNAL=do python scripts/23_assemble_nc.py、python scripts/25h_build_do_checklists.py、
#       python scripts/21_cover_letter.py 投稿_DiscoverOnc/declarations/Cover_letter_DiscoverOnc_v1_20261127.md 投稿_DiscoverOnc/declarations/Cover_letter_DiscoverOnc_v1_20261127.docx、
#       export_pdf.ps1（主稿、補充資料、檢查表、cover letter 轉 PDF）；圖：FIG_STYLE=do 的 12b。
# 本刊規定：圖表放在正文（Word）；圖檔另傳為選項，命名 Fig1…，向量 EPS 或 TIFF（HG 的 Snapp 圖欄只收 JPEG／TIFF／EPS，故另轉 TIFF）；
#   補充檔以 Supplementary Information 刊出，檔名清楚編號（此處 Online_Resource_n）；Graphical abstract 不需要。
# Online Resource 編號由 supp_numbering_DiscoverOnc_20261127.json 的 AF 決定（1 檢查表、2 補充資料、3–9 資料檔）。
# 輸出：投稿_DiscoverOnc/DO上傳_20261127/（不進 git）。
import json, os, shutil, hashlib
from PIL import Image
R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
P = os.path.join(R, '投稿_DiscoverOnc'); D = '20261127'
OUT = os.path.join(P, f'DO上傳_{D}')
if os.path.exists(OUT): shutil.rmtree(OUT)
os.makedirs(OUT)
AF = json.load(open(os.path.join(P, 'supplementary', f'supp_numbering_DiscoverOnc_{D}.json')))['AF']
src = {'checklists': f'supplementary/checklists/Reporting_checklists_PRISMA2020_TRIPOD-AI_DO_{D}.pdf', 'si': f'Supplementary_Information_DiscoverOnc_draft_{D}.pdf',
       'fattr': 'supplementary/data/Additional_file_fattr.csv', 'fici': 'supplementary/data/Additional_file_fici.csv'}
src.update({f'data{i}': f'supplementary/data/Supplementary_Data_{i}.csv' for i in range(1, 6)})
assert sorted(AF.values()) == list(range(1, 10)), AF
files = [(f'Manuscript_DiscoverOnc_draft_{D}.docx', 'Manuscript.docx'), (f'Manuscript_DiscoverOnc_draft_{D}.pdf', 'Manuscript_check.pdf'),
         (f'declarations/Cover_letter_DiscoverOnc_v2_{D}.pdf', 'Cover_letter.pdf')]
files += [(src[k], f'Online_Resource_{n}{os.path.splitext(src[k])[1]}') for k, n in sorted(AF.items(), key=lambda x: x[1])]
for s, d in files:
    shutil.copy(os.path.join(P, s), os.path.join(OUT, d))
for n in range(1, 6):   # 正文內嵌的同一張 PNG 轉 TIFF（LZW）
    im = Image.open(os.path.join(P, 'figures', f'Figure_{n}.png'))
    im.convert('RGB').save(os.path.join(OUT, f'Fig{n}.tif'), compression='tiff_lzw', dpi=(300, 300))
for f in sorted(os.listdir(OUT)):
    p = os.path.join(OUT, f); sz = os.path.getsize(p)
    assert sz / 1e6 <= 20, (f, sz)
    print(f'{f:28s} {sz / 1e6:6.2f} MB  {hashlib.md5(open(p, "rb").read()).hexdigest()[:8]}')
