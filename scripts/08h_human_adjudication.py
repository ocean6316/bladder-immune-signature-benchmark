# 08h_human_adjudication.py — Step 8 人工裁定（改投 Nature Communications 起取代 08f 的 Claude 裁定；Claude 裁定保留作對照）
# 裁定者：張君愷（C.-K.C.，主）與張浩瀚（H.-H.C.，次），各自獨立填 NatCommun投稿/人工裁定_20261004/ 的裁定表（只填判定、不記依據位置）；
#   兩人比對見 scripts/24_adjudication_compare.py；不一致 10 項於 2026-10-08 討論，共識：編號 17、24 依張浩瀚，其餘依張君愷（使用者告知）。
# 輸出：
#   signatures/quality_adjudication_human_20261008.csv（35 項：三位評分者、兩位裁定者、共識、原 Claude 裁定）
#   signatures/quality_scores_final_20261008.csv（最終分數，共識；格式同 quality_scores_final_20261003.csv）
#   signatures/quality_scores_adjudicator_CK_20261008.csv、quality_scores_adjudicator_HH_20261008.csv（敏感度：各裁定者自己的判定）
#   results/step8_adjudication_agreement_20261008.csv（兩位裁定者、共識與原 Claude 裁定的兩兩一致率與 Cohen kappa，全部與分項目）
#   討論表 討論表_不一致題目_20261008.xlsx 的「共識裁定」欄
import csv, os
import openpyxl
os.chdir(r"C:\專案\PDL1_manuscript\路線C_benchmark_20260919")
A = "NatCommun投稿/人工裁定_20261004"
CONSENSUS_FROM_HH = {17, 24}   # 討論後依張浩瀚者（編號為裁定表編號）；其餘依張君愷
COL_DEC = 13

def sheet(path):
    ws = openpyxl.load_workbook(path)["裁定"]
    return {int(r[0]): (str(r[1]), r[4], int(r[COL_DEC - 1])) for r in ws.iter_rows(min_row=2, values_only=True) if r[0]}
ck = sheet(f"{A}/裁定表_張君愷_主裁定者.xlsx"); hh = sheet(f"{A}/裁定表_張浩瀚_第二裁定者.xlsx")
assert sorted(ck) == sorted(hh) == list(range(1, 36)) and all(ck[i][:2] == hh[i][:2] for i in ck)
cons = {i: (hh[i][2] if i in CONSENSUS_FROM_HH else ck[i][2]) for i in ck}
assert all(hh[i][2] != ck[i][2] for i in CONSENSUS_FROM_HH)

# 討論表填共識
wb = openpyxl.load_workbook(f"{A}/討論表_不一致題目_20261008.xlsx"); ws = wb["討論"]
for row in ws.iter_rows(min_row=2):
    i = int(row[0].value); row[10].value = cons[i]
    row[11].value = "討論後共識（與張浩瀚相同）" if i in CONSENSUS_FROM_HH else "討論後共識（與張君愷相同）"
wb.save(f"{A}/討論表_不一致題目_20261008.xlsx")

# 35 項紀錄
llm = {(r["pmid"], r["item"]): r for r in csv.DictReader(open("signatures/quality_adjudication_record_20261003.csv", encoding="utf-8"))}
rec = []
for i in sorted(ck):
    p, it, _ = ck[i]; r = llm[(p, it)]
    rec.append({"no": i, "pmid": p, "signature_id": r["signature_id"], "item": it, "rater1_sonnet": r["rater1_sonnet"], "rater2_user": r["rater2_user"],
                "rater3_codex": r["rater3_codex"], "adjudicator_CK": ck[i][2], "adjudicator_HH": hh[i][2], "agreed_independently": ck[i][2] == hh[i][2],
                "final_human": cons[i], "llm_adjudication_20261003": int(r["final"])})
assert {(x["pmid"], x["item"]) for x in rec} == set(llm)
with open("signatures/quality_adjudication_human_20261008.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rec[0])); w.writeheader(); w.writerows(rec)

# 分數檔：以原 Claude 裁定版為底，只替換 35 項
base = list(csv.DictReader(open("signatures/quality_scores_final_20261003.csv", encoding="utf-8")))
items = ["q1", "q2", "q3", "q4", "q5", "q6", "q7"]
def write_scores(col, path):
    dec = {(x["pmid"], x["item"]): x[col] for x in rec}; out = []
    for b in base:
        row = dict(b)
        for it in items:
            if (b["pmid"], it) in dec:
                assert b[it + "_adjudicated"] == "True"; row[it] = dec[(b["pmid"], it)]
        row["total_q2_q7"] = sum(int(row[it]) for it in items[1:]); out.append(row)
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(out[0])); w.writeheader(); w.writerows(out)
write_scores("final_human", "signatures/quality_scores_final_20261008.csv")
write_scores("adjudicator_CK", "signatures/quality_scores_adjudicator_CK_20261008.csv")
write_scores("adjudicator_HH", "signatures/quality_scores_adjudicator_HH_20261008.csv")

# 一致性
def cohen(a, b):
    n = len(a); po = sum(x == y for x, y in zip(a, b)) / n; pa, pb = sum(a) / n, sum(b) / n
    pe = pa * pb + (1 - pa) * (1 - pb); return po, ((po - pe) / (1 - pe) if pe < 1 else float("nan"))
pairs = [("adjudicator_CK", "adjudicator_HH"), ("final_human", "llm_adjudication_20261003"),
         ("adjudicator_CK", "llm_adjudication_20261003"), ("adjudicator_HH", "llm_adjudication_20261003")]
ag = []
for a, b in pairs:
    for it in ["all"] + sorted({x["item"] for x in rec}):
        xs = [x for x in rec if it == "all" or x["item"] == it]
        po, k = cohen([x[a] for x in xs], [x[b] for x in xs])
        ag.append({"pair": f"{a}_vs_{b}", "item": it, "n": len(xs), "n_agree": sum(x[a] == x[b] for x in xs), "agree": round(po, 3),
                   "kappa": round(k, 3) if k == k else "", f"yes_a": sum(x[a] for x in xs), "yes_b": sum(x[b] for x in xs)})
with open("results/step8_adjudication_agreement_20261008.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(ag[0])); w.writeheader(); w.writerows(ag)
for r in ag:
    if r["item"] == "all": print(r)
print("final_human 1/0:", sum(x["final_human"] for x in rec), len(rec) - sum(x["final_human"] for x in rec),
      "| changed vs LLM:", [(x["no"], x["pmid"], x["item"], x["llm_adjudication_20261003"], x["final_human"]) for x in rec if x["final_human"] != x["llm_adjudication_20261003"]])
