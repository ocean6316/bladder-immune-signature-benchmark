"""Supplementary Data 5 的中文 note/coef_source 逐項英譯（NC 技術檢查要求補充資料全英文，2026-10-15）。
用法：python -I data5_en.py <輸入 csv> <輸出 csv>"""
import sys, csv, re

T = [
 "Formula embedded in the Results text (disp-formula/MathML; not an image, not read from a figure)",
 "The main text gives an exact risk score formula (MathML, not an image): Risk score = exp(RBP7*0.0044 + PDGFRA*0.0021 + AHNAK*0.0054 + OAS1*(-0.0021) + RAC3*0.0043 + EDNRA*0.0142 + SH3BP2*(-0.0019)); median cutoff = 0.24. These are the exact values from the paper, not values read from a figure or estimates. The earlier extraction record wrongly stated that the formula image was missing; in fact the markdown conversion (fulltext_md) had dropped the disp-formula content of the XML, and the full formula is visible in the original XML file (literature/fulltext/32117435.xml). Fig 3A/B are only the LASSO coefficient path and CV curve plots, not the source of the formula.",
 "The formula in the main text uses the full name 'prepronociceptin'; the symbol PNOC is given in the Figure 7 legend",
 "The formula in the main text reads 'major histocompatibility class (MHC) I polypeptide-related sequence B (MICB)'",
 "The formula in the main text uses the full name 'proepiregulin'; the symbol EREG is given in the Figure 7 legend",
 "The formula in the main text reads 'early growth response protein 1 (EGR1)'",
 "The formula in the main text also gives a version with more decimal places (0.144493498); this row uses the precision of Table 1",
 "The formula in the main text also gives a version with more decimal places (-0.387235675); this row uses the precision of Table 1",
 "The formula in the main text also gives a version with more decimal places (-0.103863619); this row uses the precision of Table 1",
 "The formula in the main text also gives a version with more decimal places (-0.291034924); this row uses the precision of Table 1",
 "The paper shows the coefficient only as \"< 0.001\" without a sign; direction cannot be determined",
 "Figure 4C (legend and Results text) states that DCHS1 expression is higher in the high-risk-score group, which contradicts the coefficient direction here (protective); as in the original paper, not corrected",
 "Figure 8A (read from the figure; re-read at high resolution via tileshop; estimated by pixel measurement)",
 "Coefficient read from Fig 8A (LASSO coefficient bar plot, coloured 'Regulate: Up/Down'); because the original resolution was too low, an image at about 8 times the resolution (6013x5610) was obtained by deep zoom in PMC tileshop and pixel positions were re-measured, converted linearly against the x-axis (coef) tick marks (-0.6/-0.4/-0.2/0.0/0.2), and estimated to the second decimal place",
 "Gene set score model (ssGSEA); coefficient not applicable, so NA is entered",
 "The main text gives an exact risk score formula (MathML, not an image): RS = -(0.2823*CABP4) -(0.2536*ZNF432) -(0.4745*BLOC1S3) -(0.1731*CXCL11) -(0.2813*ANO9) -(0.2149*OAS1) +(0.1846*FBN2) +(0.2785*CEMIP). These are the exact values from the paper, not values read from a figure or estimates. The MathML in the original XML misprints ANO9 as \"AN09\" (the letter O written as the digit 0); corrected to ANO9 according to the paper's gene list. The earlier extraction record wrongly stated that the coefficients were given only in the Figure 3A image; in fact the markdown conversion (fulltext_md) had dropped the disp-formula content of the XML, and the full formula is visible in the original XML file (literature/fulltext/35299749.xml).",
 "The paper's text calls it Cathepsin G; Table 2 uses CTSG",
 "The paper's text calls it NF-κB1; Table 2 uses NFKB1",
 "The paper writes PD-1; Table 2 uses PDCD1; the current HGNC symbol is PDCD1",
 "Figure 2C (read from the figure; re-read at high resolution via tileshop; estimated by pixel measurement)",
 "Coefficient read from Figure 2C (LASSO/multivariate Cox coefficient bar plot); because the original resolution was too low, an image at about 2 times the resolution was obtained by deep zoom in PMC tileshop and pixel positions were re-measured and converted against the x-axis tick marks (LASSO Coeficient, order of 1e-4); estimated value (not a numerical value given in the text or a table); because the magnitude is small (~1e-4), the estimate is given to 3 significant figures rather than to the second decimal place",
 "Figure 3D/E (TCGA and IMvigor210 KM survival curves; only the direction can be determined)",
 "The formula is an equal-weight IPS = scale(sum(expr, genes with HR>1) - sum(expr, genes with HR<1)); neither the main text nor the supplementary material gives values or an explicit statement of which genes belong to the HR>1 or HR<1 group. The per-gene KM curves in Fig 3D (TCGA) and 3E (IMvigor210) (survival in high- vs low-expression groups) were read instead: all 5 genes (CD3G/CD8A/CTLA4/FAM3B/GNLY) consistently showed \"higher survival in the high-expression group\" in both TCGA and IMvigor210, so all 5 genes were assigned to the Y group of the IPS formula (HR<1, negative sign, protective); only the direction can be determined, no individual numerical coefficient can be given, coefficient=NR",
 "Figure 2B (read from the figure, gene names only; re-read at high resolution via tileshop)",
 "The final 14-gene signature (StepCox[backward]+RSF, the combination with the best C-index among 101 machine-learning combinations) appears only in Fig 2B (Random Forest variable relative importance bar plot) and is not listed in text or tables in the main text or supplementary material; the originally downloaded image was not legible, so an image at about 2 times the resolution was obtained by deep zoom in PMC tileshop and the gene names were re-read. RSF (random survival forest) is a non-linear tree ensemble model without per-gene linear coefficients or directions, so coefficient and direction are both NR and only gene names can be provided",
 "LASSO Cox coefficient from risk-score formula in Results (main text)",
 "LASSO Cox coefficient from risk-score formula in Results (main text); original text gives identical coefficient -0.2885 for both HOXB3 and HOXB5, possibly a typographical duplication error in the source paper - transcribed verbatim",
 "Figure 6H (read from the figure; re-read at high resolution via tileshop; estimated by pixel measurement)",
 "One of the 9 genes in the multivariable Cox model; coefficient read from the Fig 6H bar plot (re-read at high resolution, pixel positions converted to values on the Coef axis), estimated to the second decimal place",
 "One of the 9 genes in the multivariable Cox model; one of 4 genes missed in the original extraction; coefficient read from the Fig 6H bar plot (re-read at high resolution, pixel positions converted to values on the Coef axis), estimated to the second decimal place",
 "This is a GSVA gene-set score, not a single gene; gene_symbol left as NR; it is actually an MSigDB C7/HALLMARK gene set name",
]

CJK = re.compile(r'[　-〿一-鿿＀-￯]')
src, dst = sys.argv[1], sys.argv[2]
rows = list(csv.DictReader(open(src, encoding='utf-8-sig')))
seen = []
for r in rows:
    for k in ('coef_source', 'note'):
        v = r[k]
        if v and CJK.search(v) and v not in seen: seen.append(v)
assert len(seen) == len(T), (len(seen), len(T))
m = dict(zip(seen, T))
n = 0
for r in rows:
    for k in r:
        if r[k] in m: r[k] = m[r[k]]; n += 1
        assert not CJK.search(r[k] or ''), (k, r[k])
with open(dst, 'w', encoding='utf-8', newline='') as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
print('cells translated', n, 'rows', len(rows))
