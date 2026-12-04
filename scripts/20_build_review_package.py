# 20_build_review_package.py — 組成給 Martin（Chia-Hsin Liu，生資背景共同作者）的程式審查與評分裁定包（2026-10-05 起改為 Nature Communications 版）。
# 內容：00 說明、01 研究大綱與流程總覽（md 與 docx，含研究設計圖）；A 程式審查（技術審核文件 v2、回饋表、5 篇抽查表、乾淨程式快照 zip、凍結計畫）；
#       C 目前 Nature 版稿件與 SI。評分裁定 2026-10-05 起改由另一位研究同仁負責，不在本包。最後打包成同層的 zip 供上傳雲端。
# 程式快照取自 15_build_public_repo.py 的輸出（不含論文全文、補充資料、摘要與 rds）；請先重跑 15、22、23 再跑本腳本。
# 抽查 5 篇：主分析唯二「重現」的 Chen_2024_39160525、Zhou_2024_38848880，加上完整係數層其餘 signature 以 seed 2026 隨機抽 3 篇。
# 用法：python scripts/20_build_review_package.py
# 輸出：給Martin_程式審查_20261005/（00、01 為手寫 md，本腳本只轉 docx；B/fulltext 與 zip、C 為衍生檔不進 git）
import csv, glob, os, random, re, shutil, zipfile
import docx
from docx.shared import Pt, Cm
from docx.enum.section import WD_ORIENT

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
PUB = r'C:\專案\PDL1_manuscript\路線C_public_repo'
OUT = os.path.join(R, '給Martin_程式審查_20261005')
A = os.path.join(OUT, 'A_程式審查'); C = os.path.join(OUT, 'C_稿件_NatureCommunications')
for d_ in (OUT, A, C): os.makedirs(d_, exist_ok=True)

# ---- 1. 審查回饋表（與技術審核文件第 7 節同一清單）
ITEMS = [
 ('前處理', '00_prepare_data_from_routeB.R:47, :91, :116, :133；upstream_routeB/vst_excerpt_from_routeB_02_build_signature.R；00c_prepare_new_cohorts.R:15–36, :84', 'TCGA counts 還原與 VST、array 的 log2 判斷、探針合併（取平均表現最高者）、臨床與 endpoint 對應是否正確'),
 ('統一計分', '01_score_signatures.R:23, :26–67', '世代內 z-score 乘原文係數作為跨平台套用方式是否可接受；缺失基因 ≤ 20% 不計入的規則；基因對與基因集計分'),
 ('Uno C 實作', 'lib_step2.R:23–24；02_step2_performance.R:37', 'concordance(timewt = "n/G2", reverse = TRUE) 是否正確對應 Uno C 與方向；未設截斷時間 τ 在截尾嚴重世代是否不穩定；bootstrap 百分位 CI'),
 ('校正 HR 與 EPV 規則', 'lib_step2.R:8–21, :25–33', '各世代共變項定義、EPV < 10 降為單一變項的實作'),
 ('N2 隨機空分布', '03_random_null.R:65, :73–87, :121–140, :160', '隨機基因 + 自身係數排列、遮蔽數目對等、同組隨機基因 ID 跨世代共用，是否構成公平對照'),
 ('偶然通過率校準', '03_random_null.R:219', '把完整三條件重現規則套到每組隨機組的做法'),
 ('重現判定', '04_reproducibility.R:3, :52–54, :83；02_step2_performance.R:99', '三條件合取、signature 層級彙整、合格世代（獨立性旗標加範圍一致）邏輯、BH'),
 ('stratified Cox', '04b_pooled.R:41, :60', '世代特定共變項係數、score 效應共用的模型設定；pooled 空分布重建'),
 ('logit(Uno C) 統合', '04b_pooled.R:121–130', 'SE 由 bootstrap 百分位 CI 反推、REML + Hartung-Knapp、k = 2 改固定效應'),
 ('ICI 分析', '05_ici.R:23, :35–39, :44, :77', 'DeLong 與配對 DeLong、方向事先固定、T-effector 定義'),
 ('增量價值', '06_increment.R:31–42, :88', 'ΔC 為樣本內估計未做樂觀校正；主要臨床基線看過第一次輸出後改定（已揭露）是否仍可接受'),
 ('抽取正確性抽查', 'A3_signature抽查表.csv', '至少 2 篇對照原文表格或公式核對基因、係數與正負號'),
 ('其他', '', '任何老師覺得有問題或需要補充的地方'),
]
with open(os.path.join(A, 'A2_程式審查回饋表.csv'), 'w', encoding='utf-8-sig', newline='') as f:
    w = csv.writer(f); w.writerow(['編號', '項目', '程式位置', '請檢查', '結果（沒問題／有問題／建議修改／未看）', '說明'])
    for i, (a, b, c) in enumerate(ITEMS, 1): w.writerow([i, a, b, c, '', ''])

# ---- 2. 5 篇抽查表
idx = {r['signature_id']: r for r in csv.DictReader(open(os.path.join(R, 'signatures', 'signature_index.csv'), encoding='utf-8'))}
scope = {r['signature_id']: r for r in csv.DictReader(open(os.path.join(R, 'results', 'signature_scope_20260929.csv'), encoding='utf-8'))}
fixed = ['Chen_2024_39160525', 'Zhou_2024_38848880']
pool = sorted(s for s, r in scope.items() if r['tier'] == 'complete' and s not in fixed + ['Jiang_2020_32884943'])
random.seed(2026); pick = fixed + random.sample(pool, 3)
with open(os.path.join(A, 'A3_signature抽查表.csv'), 'w', encoding='utf-8-sig', newline='') as f:
    w = csv.writer(f)
    w.writerow(['signature_id', '抽出原因', 'PMID', 'DOI', '期刊', '計分型別', '原文係數出處', '原文寫法', '基因（基因對的第一個）', '基因對的第二個', '我們抽取的係數', '方向', '核對結果（一致／不一致）', '備註'])
    for s in pick:
        r = idx[s]; why = '主分析重現' if s in fixed else '隨機抽出（seed 2026）'
        for g in csv.DictReader(open(glob.glob(os.path.join(R, 'signatures', f"{r['pmid']}_*.csv"))[0], encoding='utf-8')):
            w.writerow([s, why, r['pmid'], r['doi'], r['journal'], r['score_type'], g['coef_source'], g['gene_symbol_reported'],
                        g['gene_symbol'], g['gene_symbol_2'], g['coefficient'], g['direction'], '', ''])
print('spot-check:', pick)

# ---- 3. md → docx（標題、段落、清單、表格、程式碼區塊）
def md2docx(src, dst):
    d = docx.Document(); st = d.styles['Normal']; st.font.name = 'Calibri'; st.font.size = Pt(10.5)
    st.element.rPr.rFonts.set('{http://schemas.openxmlformats.org/wordprocessingml/2006/main}eastAsia', '微軟正黑體')
    sec = d.sections[0]; sec.orientation = WD_ORIENT.LANDSCAPE; sec.page_width, sec.page_height = sec.page_height, sec.page_width
    for m in ('left_margin', 'right_margin', 'top_margin', 'bottom_margin'): setattr(sec, m, Cm(1.8))
    def runs(p, text):
        for part in re.split(r'(`[^`]+`|\*\*[^*]+\*\*)', text):
            if not part: continue
            if part.startswith('`'): r = p.add_run(part[1:-1]); r.font.name = 'Consolas'
            elif part.startswith('**'): p.add_run(part[2:-2]).bold = True
            else: p.add_run(part)
    lines = open(src, encoding='utf-8').read().split('\n'); i = 0
    while i < len(lines):
        l = lines[i]
        if l.startswith('```'):
            j = i + 1; code = []
            while not lines[j].startswith('```'): code.append(lines[j]); j += 1
            p = d.add_paragraph(); r = p.add_run('\n'.join(code)); r.font.name = 'Consolas'; r.font.size = Pt(8.5); i = j + 1; continue
        if l.startswith('|'):
            rows = []
            while i < len(lines) and lines[i].startswith('|'):
                cells = [c.strip() for c in lines[i].strip().strip('|').split('|')]
                if not set(''.join(cells)) <= set('-: '): rows.append(cells)
                i += 1
            t = d.add_table(rows=len(rows), cols=len(rows[0])); t.style = 'Table Grid'
            for ri, row in enumerate(rows):
                for ci, v in enumerate(row[:len(rows[0])]):
                    p = t.cell(ri, ci).paragraphs[0]; runs(p, v)
                    for rr in p.runs: rr.font.size = Pt(9); rr.bold = rr.bold or ri == 0
            continue
        if l.startswith('（Word 版此處附研究設計圖'):
            d.add_paragraph().add_run().add_picture(os.path.join(R, 'results', 'figures', 'Figure1_study_design_20261003.png'), width=Cm(15)); i += 1; continue
        m = re.match(r'^(#+) (.*)', l)
        if m: d.add_heading(m.group(2), level=min(len(m.group(1)) - 1, 3) if len(m.group(1)) > 1 else 0)
        elif l.startswith('- '): runs(d.add_paragraph(style='List Bullet'), l[2:])
        elif re.match(r'^\d+\. ', l): runs(d.add_paragraph(style='List Number'), re.sub(r'^\d+\. ', '', l))
        elif l.strip() and l.strip() != '---': runs(d.add_paragraph(), l)
        i += 1
    tmp = os.path.join(os.environ.get('TEMP', '.'), 'rv_tmp.docx'); d.save(tmp); shutil.copy(tmp, dst)

md2docx(os.path.join(OUT, '00_請先看_說明_20261005.md'), os.path.join(OUT, '00_請先看_說明_20261005.docx'))
md2docx(os.path.join(OUT, '01_研究大綱與流程總覽_20261005.md'), os.path.join(OUT, '01_研究大綱與流程總覽_20261005.docx'))
md2docx(os.path.join(OUT, '02_設計參考_其他癌別類似研究_20261005.md'), os.path.join(OUT, '02_設計參考_其他癌別類似研究_20261005.docx'))
shutil.copy(os.path.join(R, 'PIPELINE_技術審核版_v2_20261004.md'), os.path.join(A, 'A1_技術審核文件_v2.md'))
md2docx(os.path.join(R, 'PIPELINE_技術審核版_v2_20261004.md'), os.path.join(A, 'A1_技術審核文件_v2.docx'))

# ---- 4. 圖、計畫、評分裁定、稿件
shutil.copy(os.path.join(R, 'results', 'figures', 'Figure1_study_design_20261003.png'), os.path.join(OUT, 'Figure1_study_design.png'))
shutil.copy(os.path.join(R, '研究設計與分析方法_v2_20260929.md'), os.path.join(A, 'A5_研究設計與分析方法_v2.md'))
# 評分裁定改由另一位研究同仁負責（使用者 2026-10-05），不放入本包
for f in ['Manuscript_NC_draft_20261004.docx', 'Supplementary_Information_NC_draft_20261004.docx']:
    shutil.copy(os.path.join(R, 'NatCommun投稿', f), os.path.join(C, f))

# ---- 5. 程式快照 zip（不含 .git）
zp = os.path.join(A, 'A4_code_and_data_snapshot.zip')
with zipfile.ZipFile(zp, 'w', zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk(PUB):
        dirs[:] = [x for x in dirs if x != '.git']
        for fn in files:
            p = os.path.join(root, fn); z.write(p, os.path.join('bladder-immune-signature-benchmark', os.path.relpath(p, PUB)))
print('zip MB', round(os.path.getsize(zp) / 1e6, 1))
for root, dirs, files in os.walk(OUT):
    if 'fulltext' in root: continue
    for fn in sorted(files): print(' ', os.path.relpath(os.path.join(root, fn), OUT))

# ---- 6. 整包壓縮（上傳雲端用；放在資料夾同層，不進 git）
bundle = OUT + '.zip'
with zipfile.ZipFile(bundle, 'w', zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk(OUT):
        for fn in files:
            p = os.path.join(root, fn); z.write(p, os.path.join(os.path.basename(OUT), os.path.relpath(p, OUT)))
print('bundle', os.path.basename(bundle), round(os.path.getsize(bundle) / 1e6, 1), 'MB')
