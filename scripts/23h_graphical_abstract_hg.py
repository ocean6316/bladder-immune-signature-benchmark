# 23h_graphical_abstract_hg.py — Human Genomics 投稿時必交的 Graphical abstract（橫式約 920 × 300 像素；JPEG、PNG 或 SVG）。
# 數字全部取自 HG 版摘要（投稿_HumGenomics/manuscript/01_HG_Title_Abstract_Background_v3_20261124.md），不新增結果。
# 輸出：投稿_HumGenomics/graphical_abstract/Graphical_abstract_HG_20261124.png（920 × 300）、_2x.png（1840 × 600，備用）、.svg
import os
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
OUT = os.path.join(R, '投稿_HumGenomics', 'graphical_abstract'); os.makedirs(OUT, exist_ok=True)
plt.rcParams['font.family'] = 'Arial'
plt.rcParams['svg.fonttype'] = 'none'
DARK, GREY, BLUE, NAVY, AMBER = '#222222', '#F1F1F1', '#DCE8F5', '#1F4E79', '#FFF4D6'

fig = plt.figure(figsize=(9.2, 3.0), dpi=100)
ax = fig.add_axes([0, 0, 1, 1]); ax.set_xlim(0, 92); ax.set_ylim(0, 30); ax.axis('off')

def box(x, y, w, h, fc, ec='#666666', lw=0.8):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle='round,pad=0.25,rounding_size=0.9', fc=fc, ec=ec, lw=lw))

# 左：做了什麼
box(1, 7.3, 31, 21.2, GREY)
ax.text(16.5, 26.3, '60 published immune gene signatures\nfor bladder cancer', ha='center', va='center', fontsize=9.5, weight='bold', color=DARK, linespacing=1.1)
steps = ['Re-scored with their published genes\nand coefficients, without refitting',
         'Tested only in independent cohorts\nmatching each claimed population',
         'Compared with random gene sets,\nclinical variables and T-effector']
for i, s in enumerate(steps):
    y = 20.6 - i * 5.0
    ax.add_patch(plt.Circle((3.6, y), 1.25, fc=NAVY, ec='none'))
    ax.text(3.6, y, str(i + 1), ha='center', va='center', fontsize=8, weight='bold', color='white')
    ax.text(5.8, y, s, ha='left', va='center', fontsize=7.6, color=DARK, linespacing=1.1)
ax.annotate('', xy=(35.2, 17.9), xytext=(32.6, 17.9), arrowprops=dict(arrowstyle='-|>', color='#444444', lw=1.3))

# 右：三個結果
tiles = [('2 / 51', 'reproduced in every\neligible cohort', '0.15 expected by chance'),
         ('0.53–0.55', 'median C-index in\nmuscle-invasive cohorts', 'clinical variables 0.63'),
         ('0', 'outperformed T-effector\nfor immunotherapy response', 'two treated cohorts')]
for i, (big, cap, sub) in enumerate(tiles):
    x = 36 + i * 18.7
    box(x, 7.3, 17.2, 21.2, BLUE, ec='#7A9CC6')
    ax.text(x + 8.6, 22.3, big, ha='center', va='center', fontsize=17 if len(big) < 8 else 14, weight='bold', color=NAVY)
    ax.text(x + 8.6, 15.4, cap, ha='center', va='center', fontsize=7.8, color=DARK, linespacing=1.1)
    ax.text(x + 8.6, 10.2, sub, ha='center', va='center', fontsize=7.2, style='italic', color='#444444')

# 下：結論
box(1, 0.8, 90, 4.6, AMBER, ec='#B8860B', lw=0.9)
ax.text(46, 3.1, 'Few published immune signatures reproduce in independent patients; new signatures should be tested '
        'without refitting against random and clinical benchmarks', ha='center', va='center', fontsize=7.8, weight='bold', color=DARK)

fig.savefig(os.path.join(OUT, 'Graphical_abstract_HG_20261124.png'), dpi=100)
fig.savefig(os.path.join(OUT, 'Graphical_abstract_HG_20261124_2x.png'), dpi=200)
fig.savefig(os.path.join(OUT, 'Graphical_abstract_HG_20261124.svg'))
from PIL import Image
print(Image.open(os.path.join(OUT, 'Graphical_abstract_HG_20261124.png')).size, Image.open(os.path.join(OUT, 'Graphical_abstract_HG_20261124_2x.png')).size)
