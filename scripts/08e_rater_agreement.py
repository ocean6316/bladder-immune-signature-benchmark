# 08e_rater_agreement.py — Step 8 評分者間一致性與待裁定清單（依 signatures/報告品質評分規範_v1_20260929.md）
# 評分者 1 = Sonnet（signature_index q1..q7）；評分者 2 = 使用者（12 篇）；評分者 3 = Codex（55 篇）。
# 輸出：results/step8_agreement_20260929.csv（每項：兩兩一致率、Cohen kappa、12 篇 Fleiss kappa；總分 q2–q7 的 Spearman 與完全一致率）
#       signatures/quality_adjudication_queue_20260929.csv（任一評分者不一致的 篇 × 項，供裁定）
import csv, os, itertools
import numpy as np
import pandas as pd
os.chdir(r"C:\專案\PDL1_manuscript\路線C_benchmark_20260919")
items = ["q1", "q2", "q3", "q4", "q5", "q6", "q7"]
key1 = {"q1": "q1_coef_public", "q2": "q2_expr_unit", "q3": "q3_cutoff_prespecified", "q4": "q4_external_validation", "q5": "q5_multivariable", "q6": "q6_code_public", "q7": "q7_ici_tested"}
def v(x):
    try: return int(float(x))
    except (ValueError, TypeError): return None
r1 = {r["pmid"]: {q: v(r[key1[q]]) for q in items} | {"signature_id": r["signature_id"]} for r in csv.DictReader(open("signatures/signature_index.csv", encoding="utf-8"))}
r2 = {r["pmid"]: {q: v(r[q]) for q in items} for r in csv.DictReader(open("signatures/quality_rating_user_responses_20261001.csv", encoding="utf-8"))}
r3 = {r["pmid"]: {q: v(r[q]) for q in items} for r in csv.DictReader(open("signatures/quality_rating_codex_20260929.csv", encoding="utf-8"))}
R = {"rater1_sonnet": r1, "rater2_user": r2, "rater3_codex": r3}

def cohen(a, b):
    n = len(a); po = np.mean([x == y for x, y in zip(a, b)]); pa, pb = np.mean(a), np.mean(b)
    pe = pa * pb + (1 - pa) * (1 - pb); return po, (po - pe) / (1 - pe) if pe < 1 else float("nan")
def fleiss(mat):   # mat: n_subjects × n_raters（0/1）
    m = np.array(mat); n, k = m.shape; ones = m.sum(1); P = (ones * (ones - 1) + (k - ones) * (k - ones - 1)) / (k * (k - 1))
    p1 = ones.sum() / (n * k); Pe = p1 ** 2 + (1 - p1) ** 2; Pb = P.mean(); return Pb, (Pb - Pe) / (1 - Pe) if Pe < 1 else float("nan")

out = []
for q in items + ["total_q2_q7"]:
    row = {"item": q}
    for (na, A), (nb, B) in itertools.combinations(R.items(), 2):
        common = sorted(set(A) & set(B))
        if q == "total_q2_q7":
            a = [sum(A[p][x] for x in items[1:]) for p in common]; b = [sum(B[p][x] for x in items[1:]) for p in common]
            row[f"{na}_vs_{nb}_n"] = len(common); row[f"{na}_vs_{nb}_exact"] = round(np.mean([x == y for x, y in zip(a, b)]), 3)
            row[f"{na}_vs_{nb}_spearman"] = round(pd.Series(a).rank().corr(pd.Series(b).rank()), 3); row[f"{na}_vs_{nb}_mean_absdiff"] = round(np.mean(np.abs(np.array(a) - np.array(b))), 2)
        else:
            a = [A[p][q] for p in common]; b = [B[p][q] for p in common]; po, k = cohen(a, b)
            row[f"{na}_vs_{nb}_n"] = len(common); row[f"{na}_vs_{nb}_agree"] = round(po, 3); row[f"{na}_vs_{nb}_kappa"] = round(k, 3)
    if q != "total_q2_q7":
        po, k = fleiss([[r1[p][q], r2[p][q], r3[p][q]] for p in sorted(r2)]); row["fleiss12_agree"] = round(po, 3); row["fleiss12_kappa"] = round(k, 3)
        row["user_yes_12"] = sum(r2[p][q] for p in r2); row["sonnet_yes_12"] = sum(r1[p][q] for p in r2); row["codex_yes_12"] = sum(r3[p][q] for p in r2)
    out.append(row)
cols = sorted({k for r in out for k in r}, key=lambda c: (c != "item", c))
with open("results/step8_agreement_20260929.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=cols); w.writeheader(); w.writerows(out)
for r in out: print(r)

# 待裁定清單：55 篇（評分者 3 範圍）中任一評分者不一致者
queue = []
for p in sorted(r3):
    for q in items:
        vals = {n: R[n][p][q] for n in R if p in R[n] and R[n][p][q] is not None}
        if len(set(vals.values())) > 1:
            queue.append({"pmid": p, "signature_id": r1[p]["signature_id"], "item": q, **{n: vals.get(n, "") for n in R}, "in_user_sample": p in r2})
with open("signatures/quality_adjudication_queue_20260929.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(queue[0].keys())); w.writeheader(); w.writerows(queue)
print("adjudication items:", len(queue), "| papers:", len({x["pmid"] for x in queue}), "| in user sample:", sum(x["in_user_sample"] for x in queue))
print("by item:", {q: sum(x["item"] == q for x in queue) for q in items})
