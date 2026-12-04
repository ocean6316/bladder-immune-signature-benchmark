# 08d_codex_quality_parse.py — 解析評分者 3（Codex）輸出、稽核盲性、與評分者 1（Sonnet）的初步一致性
# 用法：python 08d_codex_quality_parse.py <batch_dir>
# 輸出：signatures/quality_rating_codex_20260929.csv；logs/codex_quality_20260929/（原始回覆與事件紀錄副本）；
#       results/step8_agreement_rater1_rater3_20260929.csv（只含彙總一致性，不含逐篇分數對照，以免影響評分者 2 的盲性）
import csv, json, os, shutil, sys, glob
root = r"C:\專案\PDL1_manuscript\路線C_benchmark_20260919"; os.chdir(root)
D = sys.argv[1]; out = os.path.join(D, "out")
dst = "logs/codex_quality_20260929"; os.makedirs(dst, exist_ok=True)
rows, audit = [], []
for f in sorted(glob.glob(os.path.join(out, "batch_*.json"))):
    b = os.path.basename(f)[:-5]
    txt = open(f, encoding="utf-8").read().strip()
    if txt.startswith("```"): txt = txt.strip("`").split("\n", 1)[1]
    data = json.loads(txt)
    for d in data: d["batch"] = b; rows.append(d)
    n_cmd = 0
    for l in open(os.path.join(out, b + "_events.jsonl"), encoding="utf-8"):
        try: e = json.loads(l)
        except ValueError: continue
        if e.get("item", {}).get("type") in ("command_execution", "file_read", "web_search", "mcp_tool_call"): n_cmd += 1
    audit.append((b, len(data), n_cmd))
    for g in glob.glob(os.path.join(out, b + "*")): shutil.copy(g, dst)
items = ["q1", "q2", "q3", "q4", "q5", "q6", "q7"]
cols = ["pmid", "batch"] + [c for q in items for c in (q, q + "_evidence")] + ["reason"]
with open("signatures/quality_rating_codex_20260929.csv", "w", newline="", encoding="utf-8") as fh:
    w = csv.DictWriter(fh, fieldnames=cols, extrasaction="ignore"); w.writeheader(); w.writerows(rows)
print("audit (batch, n_papers, n_tool_or_command_events):", audit)
print("papers parsed:", len(rows), "| unique:", len({r["pmid"] for r in rows}))

# 與評分者 1 的一致性（55 篇），彙總
idx = {r["pmid"]: r for r in csv.DictReader(open("signatures/signature_index.csv", encoding="utf-8"))}
key = {"q1": "q1_coef_public", "q2": "q2_expr_unit", "q3": "q3_cutoff_prespecified", "q4": "q4_external_validation", "q5": "q5_multivariable", "q6": "q6_code_public", "q7": "q7_ici_tested"}
def v(x):
    try: return int(float(x))
    except (ValueError, TypeError): return None
def kappa(a, b):
    n = len(a); po = sum(x == y for x, y in zip(a, b)) / n
    pa = sum(a) / n; pb = sum(b) / n; pe = pa * pb + (1 - pa) * (1 - pb)
    return po, (po - pe) / (1 - pe) if pe < 1 else float("nan")
res = []
for q in items:
    pairs = [(v(idx[r["pmid"]][key[q]]), v(r[q])) for r in rows if r["pmid"] in idx]
    pairs = [p for p in pairs if None not in p]
    a, b = [p[0] for p in pairs], [p[1] for p in pairs]
    po, k = kappa(a, b)
    res.append({"item": q, "n": len(pairs), "agree": round(po, 3), "kappa": round(k, 3), "rater1_yes": sum(a), "rater3_yes": sum(b),
                "r1yes_r3no": sum(x == 1 and y == 0 for x, y in pairs), "r1no_r3yes": sum(x == 0 and y == 1 for x, y in pairs)})
with open("results/step8_agreement_rater1_rater3_20260929.csv", "w", newline="", encoding="utf-8") as fh:
    w = csv.DictWriter(fh, fieldnames=list(res[0].keys())); w.writeheader(); w.writerows(res)
for r in res: print(r)
