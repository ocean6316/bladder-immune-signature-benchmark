# 23e：路線 F（成分計畫）併入 JTM 版的補充表、補充圖與 Additional files（2026-11-08）
# 只讀路線 F 的結果檔，不改路線 F 任何檔；輸出到 投稿_JTM/supplementary/routeF/，由 23_assemble_nc.py（JOURNAL=jtm）讀入。
#   TableS_fcomp.csv（24 個可評估 signature 的成分與模型）、TableS_fcomp_note.txt（7 個依計畫 §2.4 排除的基因對型與 20 個不可評估者）
# 2026-11-08b：路線 F 偏離 D-2（tag routeF_amend_2_20261108）排除基因對型後重算，來源一律改用 20261108b 版；20261104／06／07／08（無 b）版含基因對型，不可再用。
#   TableS_fsens.csv（敏感度版本）、TableS_fpos.csv（IMvigor210 陽性對照）
#   FigS_fnull.png（N5／N4 虛擬面板的對立數分布）
#   AdditionalFile_gene_attribution.csv、AdditionalFile_component_ICI.csv
# 用法：python scripts/23e_routeF_supplement.py
import csv, math, os, statistics, collections
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
F = os.path.join(os.path.dirname(R), '路線F_成分抵銷_20261103')
OUT = os.path.join(R, '投稿_JTM', 'supplementary', 'routeF'); os.makedirs(OUT, exist_ok=True)
def rd(*p): return list(csv.DictReader(open(os.path.join(F, *p), encoding='utf-8-sig')))
def wr(name, header, rows):
    with open(os.path.join(OUT, name), 'w', encoding='utf-8', newline='') as fh:
        w = csv.writer(fh); w.writerow(header); w.writerows(rows)
def f2(v, d=2):
    try: return f'{float(v):.{d}f}'
    except (TypeError, ValueError): return '–'
def fp(v):
    try: x = float(v)
    except (TypeError, ValueError): return '–'
    return '<0.001' if x < 0.001 else f'{x:.3f}'
def hr(h, lo, hi): return f'{f2(h)} ({f2(lo)}–{f2(hi)})'
def name(sid): a, y, pm = sid.rsplit('_', 2) if sid.count('_') >= 2 else (sid, '', ''); return f'{a} {y}', pm
COMP = {'lymphoid': 'Lymphoid', 'myeloid': 'Myeloid', 'stromal': 'Stromal', 'endothelial': 'Endothelial',
        'tumor_epithelial': 'Tumour epithelial', 'proliferation': 'Proliferation', 'residual': 'Residual'}
YN = {'TRUE': 'Yes', 'FALSE': 'No'}

# ---- {ST:fcomp}
summ = rd('results', 'step4_summary_bladder_20261108b.csv')
mods = rd('results', 'step4_models_bladder_20261108b.csv')
# 2026-11-08：路線 F 補登 Yi_2022（ssGSEA，非線性計分）為 §2.4 排除（D-2 補充），排除表改讀合併名單（7 基因對型＋1 基因集）
excl = [r for r in rd('data', 'reference', 'routeF_excluded_nonadditive_20261108b.csv') if r['cancer'] == 'bladder']; EX = {r['signature_id'] for r in excl}
GP = sorted(r['signature_id'] for r in excl if r['score_type'] == 'gene_pair'); GS = sorted(r['signature_id'] for r in excl if r['score_type'] == 'gene_set')
assert len(EX) == 8 and len(GP) == 7 and GS == ['Yi_2022_35223828']
attr = [r for r in rd('data', 'processed', 'gene_attribution_bladder_20261103m.csv') if r['signature_id'] not in EX]   # 歸屬檔仍含基因對型，寫出前剔除
# 歸屬檔的 component 欄是 v1 規則；成分一律依凍結計畫 v4 3.3（lib_routeF.R 的 rf_comp_v2）重算：具名類別 ≥ 2 基因，其餘併殘餘
NAMED = {'lymphoid', 'myeloid', 'stromal', 'endothelial', 'proliferation', 'tumor_epithelial'}
cnt0 = collections.Counter((r['signature_id'], r['attribution']) for r in attr if r['attribution'] in NAMED)
for r in attr:
    a = r['attribution']; r['component'] = a if a in NAMED and cnt0[(r['signature_id'], a)] >= 2 else 'residual'
ngene = collections.Counter((r['signature_id'], r['component']) for r in attr)
rows = []
for s in sorted(summ, key=lambda r: (r['layer'], r['signature_id'])):
    sid = s['signature_id']; nm, pm = name(sid); comps = s['comps'].split(';')
    m2 = {r['term']: r for r in mods if r['signature_id'] == sid and r['model'] == 'M2'}
    assert set(comps) == {c for (i, c) in ngene if i == sid} == set(m2), sid   # 重算的成分與 04 的成分、M2 的項一致
    rows.append([nm, pm, s['layer'], '; '.join(f"{COMP[c]} ({ngene[(sid, c)]})" for c in comps),
                 f"{s['k']} ({s['cohorts'].replace(';', ', ')})", f"{s['n']} / {s['events']}",
                 hr(s['m0_hr_sd'], s['m0_hr_lo'], s['m0_hr_hi']),
                 '; '.join(f"{COMP[c]} {hr(m2[c]['hr_sd'], m2[c]['hr_lo'], m2[c]['hr_hi'])}" for c in comps),
                 fp(s['lrt_p']), f2(s['pooled_c'], 3), YN[s['opposing']], YN[s['partial_opposing']]])
wr('TableS_fcomp.csv', ['Signature', 'PMID', 'Group', 'Components (genes)', 'Cohorts, k', 'n / events', 'Full-score model: HR per SD (95% CI)',
                        'Joint model: HR per SD (95% CI) of each component', 'LRT p (joint vs full-score)', 'Pooled Uno C', 'Opposing components', 'Partial opposition'], rows)
sl = [r['signature_id'] for r in rd('data', 'reference', 'signature_list_F_20261103.csv') if r['cancer'] == 'bladder']
lay = {r['signature_id']: r for r in rd('results', 'step1_layers_bladder_20261103.csv') if r['tag'] == '20261103m'}
est = {r['signature_id'] for r in summ}
assert not (est & EX) and EX <= set(sl)
na = sorted(i for i in sl if i not in EX and lay[i]['layer'] == 'none')
ne = sorted(i for i in sl if i not in EX and lay[i]['layer'] != 'none' and i not in est)
assert len(sl) == 51 and len(est) == 24 and len(na) + len(ne) == 19
with open(os.path.join(OUT, 'TableS_fcomp_note.txt'), 'w', encoding='utf-8') as fh:
    lst0 = lambda ids: ', '.join(f'{name(i)[0]} ({name(i)[1]})' for i in ids)
    fh.write(f"Excluded before decomposition ({len(EX)} of 51), because their scores are not additive combinations of gene values (protocol section 2.4; this rule was applied by amendment, see Supplementary Methods): "
             f"{len(GP)} gene-pair signatures, whose scores are sums of pairwise comparisons ({lst0(GP)}), and {len(GS)} signature scored by single-sample gene set enrichment analysis (ssGSEA; {lst0(GS)}). ")
    lst = lambda ids: ', '.join(f'{name(i)[0]} ({name(i)[1]})' for i in ids)
    parts_ = [f"fewer than two components or no named component ({len(na)}: {lst(na)})"]
    if ne: parts_.append(f"joint model not estimable because pooled events were fewer than 10 per model term ({len(ne)}: {lst(ne)})")
    fh.write(f"Not evaluable ({len(na) + len(ne)} of the remaining {len(sl) - len(EX)}): " + '; '.join(parts_) + '.')

# ---- {ST:fsens}
LAB = {'main': 'Main analysis', '6.1': 'Centring-only gene scaling', '6.2': 'At least three genes per named component',
       '6.3': 'Marker-set attribution (MCP-counter and meta-PCNA)', '6.4': 'Attribution threshold 40% share and log2 fold change 0.5 (pools rebuilt)',
       '6.5': 'Attribution threshold 60% share and log2 fold change 1.5 (pools rebuilt)', '6.6': 'Confirmatory single-nucleus attribution (pools re-attributed)',
       '6.7': 'Proliferation genes not prioritised', '6.8': 'Scores residualised on a meta-PCNA proliferation index',
       '6.10': 'Nominal components merged into the residual component', '6.11': 'No stage adjustment',
       '6.12': 'MIBC cohorts only (GSE31684, GSE48075)', '6.13': 'Opposite directions only, without significance (partial opposition)',
       '6.14': 'Collinearity criterion not applied', '6.15': "Harrell's C instead of Uno C (overall-signal stratification only)",
       '6.16': '97.5th percentile of the panel counts', '6.17': 'Signatures whose named components all have same-sign coefficients',
       '6.18': 'All group A signatures (not only those with valid components)'}
HYP = {'F-H1a;F-H1b': 'Both nulls', 'F-H1b': 'Matched null', 'descriptive': 'Descriptive', 'stratification': 'Descriptive', 'F-H1b layer A (descriptive)': 'Descriptive'}
def fq(x): return str(int(float(x))) if float(x).is_integer() else f2(x)   # 百分位非整數時取兩位（6.16 的第 97.5 百分位為內插值）
vs = rd('results', 'step9_versions_bladder_20261108b.csv'); rows = []
for v in vs:
    pc = 'p975' if v['version'] == '6.16' else 'p95'   # 6.16 以第 97.5 百分位判定
    hyp = HYP[v['hypotheses']]
    def call(nul):
        if hyp == 'Descriptive' or (hyp == 'Matched null' and nul == 'N5'): return '–'
        return {'FALSE': 'Not supported', 'TRUE': 'Supported'}[v[f'{nul}_supported']]
    rows.append([v['version'].replace('main', '–'), LAB[v['version']], hyp, 'Main analysis' if v['version'] == 'main' else YN[v['in_robust_denominator']],
                 f"{v['n_denominator']} ({v['n_layer_A']} / {v['n_layer_B']})" if v['n_layer_A'] else v['n_denominator'], v['observed'],   # 20261108b 的重算版本沒有分組計數
                 ' / '.join(fq(v[f'N5_{k}']) for k in ('p50', pc, 'max')), ' / '.join(fq(v[f'N4_{k}']) for k in ('p50', pc, 'max')), call('N5'), call('N4')])
nrob = collections.Counter(h for v in vs if v['in_robust_denominator'] == 'TRUE' for h in v['hypotheses'].split(';'))
assert nrob['F-H1a'] == 13 and nrob['F-H1b'] == 14
wr('TableS_fsens.csv', ['Version', 'Change from the main analysis', 'Judged against', 'In robustness denominator', 'Evaluable signatures (group A / B)',
                        'Observed signatures with opposing components', 'Unmatched null: median / 95th / max', 'Cell-source-matched null: median / 95th / max',
                        'Unmatched null', 'Cell-source-matched null'], rows)

# ---- {ST:fpos}
CTRL = {'IJMS2026_CD16_IL15_IL15RA': 'CD16/IL-15/IL-15RA composite: NK and macrophage components', 'Mariathasan2018_panFTBRS_vs_tGE8': 'pan-F-TBRS and tGE8'}
def var(v):
    if v.startswith('primary'): return 'Primary'
    if v.startswith('ECOG'): return 'ECOG performance status adjusted'
    if v.startswith('components as mean gene z'): return 'Components as mean gene z-scores'
    if v.startswith('platinum'): return 'Platinum-pretreated cohort only'
    raise KeyError(v)
rows = []
def hr3(h, lo, hi): return f'{f2(h, 3)} ({f2(lo, 3)}–{f2(hi, 3)})'   # 陽性對照用三位小數（pan-F-TBRS 區間下限剛過 1）
hr = hr3
for r in rd('results', 'step8a_summary_bladder_20261106.csv'):
    ci, cj = [{'panF_TBRS': 'pan-F-TBRS'}.get(c, c) for c in r['comps'].split(';')]
    rows.append([CTRL[r['control']], var(r['variant']), 'All three' if r['judged_items'] == '1,3,4' else 'Pair and collinearity only',
                 f"{r['n']} / {r['events']}", f"{ci} {f2(r['m1_hr_i'])}; {cj} {f2(r['m1_hr_j'])}",
                 f"{ci} {hr(r['m2_hr_i'], r['m2_lo_i'], r['m2_hi_i'])}; {cj} {hr(r['m2_hr_j'], r['m2_lo_j'], r['m2_hi_j'])}",
                 fp(r['lrt_p']), f2(r['r_within']), f2(r['vif_max']), 'Met' if r['verdict'].startswith('opposing') else 'Not met',
                 {'b_masking': 'Masking', 'a_summation': 'Summation'}.get(r['subtype'], '–')])
wr('TableS_fpos.csv', ['Control pair', 'Variant', 'Criteria assessed', 'n / deaths', 'Separate models: HR per SD of each component', 'Joint model: HR per SD (95% CI)',
                       'LRT p (joint vs full-score)', 'Within-pair r', 'Maximum VIF', 'Criteria', 'Subtype'], rows)

# ---- {SF:fnull}
pan = [r for r in rd('results', 'step3_panels_bladder_20261108b.csv') if r['stratum'] == 'all']
plt.rcParams['font.family'] = 'Arial'
fig, axes = plt.subplots(1, 2, figsize=(7.2, 3.0), sharey=True)
for ax, (nul, lab) in zip(axes, [('N5', 'A  Unmatched null'), ('N4', 'B  Cell-source-matched null')]):
    v = sorted(int(r['opposing']) for r in pan if r['null'] == nul); assert len(v) == 1000
    p95 = v[math.ceil(0.95 * len(v)) - 1]
    cnt = collections.Counter(v); xs = list(range(0, max(v) + 1))
    ax.bar(xs, [cnt[x] for x in xs], width=0.7, color='#8fa9c8', edgecolor='none')
    ax.axvline(0, color='#c0392b', lw=1.6); ax.axvline(p95 + 0.5, color='black', lw=1, ls='--')
    ax.text(0.08, 960, 'Observed = 0', color='#c0392b', fontsize=8, va='top')
    ax.text(p95 + 0.58, 600, f'95th percentile = {p95}', fontsize=8)
    ax.set_title(lab, loc='left', fontsize=9); ax.set_xticks(xs); ax.set_xlabel('Signatures with opposing components per virtual panel', fontsize=8)
    ax.set_ylim(0, 1000); ax.spines[['top', 'right']].set_visible(False); ax.tick_params(labelsize=8)
axes[0].set_ylabel('Virtual panels (of 1,000)', fontsize=8)
fig.tight_layout(); fig.savefig(os.path.join(OUT, 'FigS_fnull.png'), dpi=300); plt.close(fig)

# ---- Additional files
with open(os.path.join(OUT, 'AdditionalFile_gene_attribution.csv'), 'w', encoding='utf-8', newline='') as fh:   # component 欄為 v4 規則
    assert {r['cancer'] for r in attr} == {'bladder'}
    w = csv.DictWriter(fh, [k for k in attr[0] if k != 'cancer'], extrasaction='ignore'); w.writeheader(); w.writerows(attr)   # 只有膀胱，cancer 欄不輸出
# models：各成分（M1、M2）與整體分數（M0）的 HR
parts = [('models', 'step8_models_bladder_20261108b.csv'), ('summary', 'step8_summary_bladder_20261108b.csv'), ('response', 'step8_response_bladder_20261108b.csv'), ('counts', 'step8_counts_bladder_20261108b.csv')]
data = [(p, rd('results', f)) for p, f in parts]
cols = ['table', 'status']; [cols.append(k) for _, rs in data for k in rs[0] if k not in cols]
with open(os.path.join(OUT, 'AdditionalFile_component_ICI.csv'), 'w', encoding='utf-8', newline='') as fh:
    w = csv.DictWriter(fh, cols); w.writeheader()
    for p, rs in data:
        for r in rs: w.writerow({'table': p, 'status': 'hypothesis-generating; not judged', **r})
print('fcomp', len(summ), '| not evaluable', len(na), len(ne), '| fsens', len(vs), '| attribution', len(attr), '| ICI', sum(len(rs) for _, rs in data))
