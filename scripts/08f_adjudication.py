# 08f_adjudication.py — Step 8 裁定：依 signatures/報告品質裁定紀錄_v1_20261003.md 的原則，對 35 項不一致逐項裁定（證據由盲性 subagent 摘錄），產生 55 篇最終分數
import csv, os
os.chdir(r"C:\專案\PDL1_manuscript\路線C_benchmark_20260919")
EV = "signatures/adjudication_evidence/adjudication_evidence_blind_20261003.csv"   # 盲性 subagent 摘錄的證據（原始產生於 scratchpad，已複製進 repo）
ev = {(r["pmid"], r["item"]): r for r in csv.DictReader(open(EV, encoding="utf-8"))}
# 裁定：(決定, 適用原則, 說明)
D = {
 ("32117435","q1"): (1,"","正文公式列出全部 7 基因數值係數"),
 ("32763782","q2"): (0,"A2","只有 GEO 驗證世代寫明表現值型態，TCGA 訓練資料未寫"),
 ("33048468","q2"): (0,"A0","v2 改判：TCGA 只寫 raw counts、計分所用值未說明，依規範字面（差異分析用 counts 而未說明計分值）記 0"),
 ("33323544","q3"): (0,"B1","切點 1.6 由 X-tile 在 TCGA 依結局找出，再套用 GEO"),
 ("33391264","q3"): (0,"B1","切點 -0.037 由 X-tile 在 TCGA 找出，再套用 GEO"),
 ("33465047","q3"): (0,"B2","全文未說明高低風險如何分組"),
 ("33747201","q3"): (1,"B3","中位數或平均值分組（兩者皆事先定義）"),
 ("33937319","q3"): (0,"B1","切點 -0.760 由訓練集時間相依 ROC 最佳化後套用驗證世代"),
 ("34112144","q2"): (0,"A0","v2 改判：只寫 count 格式並用 edgeR，公式只寫 expression value，依規範字面記 0"),
 ("34112144","q3"): (0,"","方法寫 Youden 最佳切點、結果寫中位數，說法矛盾"),
 ("34266411","q1"): (1,"C1","30 個基因對皆有數值係數（最後一對印為 < 0.001）"),
 ("34512722","q3"): (0,"","外部驗證寫 optimal cutoff point"),
 ("34899849","q6"): (1,"","補充 Table5.DOCX 含完整 Perl 與 R 程式（含 cv.glmnet）"),
 ("35023971","q7"): (0,"E2","ICI 世代測試的是另一個 PCA AI-score，本研究評估的 6 基因模型未在 ICI 世代測試"),
 ("35223828","q1"): (0,"C2","未加權基因集 ssGSEA 分數，只列基因、無係數（依字面為 0；q1 不進相關分析）"),
 ("35223828","q5"): (1,"","IMvigor210 多變項 Cox 納入 MHC-II score 與 TMB、IC 等臨床變項"),
 ("35251120","q1"): (1,"C3","Table 2 列出最終多變項模型每個基因的 HR（= exp(β)），規則只排除單變項 HR"),
 ("35251120","q6"): (0,"D1","補充 zip 只有臨床資料合併與 TMB 計算的 Perl 程式，未涵蓋 signature 建模或計分"),
 ("35299749","q1"): (1,"","Results 公式（XML disp-formula）列出 8 基因數值係數"),
 ("35725413","q2"): (0,"","全文未寫表現值型態或轉換"),
 ("35725413","q3"): (1,"B3","v2 改判：Limitations 明寫每個世代以中位數為切點（Methods 亦寫驗證世代用中位數），屬事先定義"),
 ("35725413","q5"): (1,"","Fig 3A/D/F 為 IRPS 與臨床病理變項共同的 Cox 迴歸，並稱獨立預後因子"),
 ("35958586","q5"): (0,"","唯一的多變項 Cox 是基因篩選步驟，未納入臨床變項"),
 ("36030212","q2"): (0,"A2","只有合併 GEO 驗證集寫明 normalized matrix，TCGA 訓練資料未寫"),
 ("36421685","q1"): (1,"","補充 Table S2（PDF）列出全部 9 基因數值係數（主分析者親自核對）"),
 ("36685901","q1"): (0,"","係數只見於 Figure 2C 長條圖，未印數字（本研究抽取時即為圖上讀值）"),
 ("36902678","q5"): (1,"F1","v2 改判：Results 3.5 寫 After combining with clinical information, IRGPI was significantly related to OS（Figure 5A、Table S11），與 35725413 判 1 的標準一致"),
 ("36973645","q2"): (0,"","全文未寫表現值型態或轉換"),
 ("37301098","q2"): (1,"","計分基因在訓練與驗證集皆 z-score 標準化"),
 ("37578544","q5"): (1,"","Fig 6B 多變項 Cox 含 risk score 與年齡、分期等"),
 ("37965307","q3"): (1,"","依訓練組 risk score 中位數分組，未使用最佳切點工具"),
 ("38848880","q2"): (0,"A2","資料段同時下載 count 與 FPKM，未說明計分用哪一種"),
 ("39160525","q5"): (0,"","未見 risk score 與臨床變項的多變項 Cox"),
 ("39816541","q2"): (0,"","未寫計分所用表現值型態；normalized expression 僅指 CIBERSORT 輸入"),
 ("40057601","q7"): (0,"E1","Fig 8H 的 immunotherapy cohort 未命名、資料段未列任何 ICI 世代，圖說方向與正文矛盾，無法確認為真實 ICI 世代"),
}
q = list(csv.DictReader(open("signatures/quality_adjudication_queue_20260929.csv", encoding="utf-8")))
assert {(r["pmid"], r["item"]) for r in q} == set(D), "queue/decision mismatch"
rec = []
for r in q:
    k = (r["pmid"], r["item"]); d, rule, why = D[k]; e = ev[k]
    disc = "使用者 2026-10-03 討論後同意裁定" if (r["in_user_sample"] == "True" and r["rater2_user"] != "" and int(r["rater2_user"]) != d) else ""
    rec.append({**r, "final": d, "rule": rule, "decision_note": why, "user_discussion": disc, "evidence_location": e["location"], "evidence_quotes": e["quotes"], "evidence_proposed": e["proposed"], "evidence_borderline": e["borderline"]})
# v2（2026-10-03，依獨立審查）：取消 A1（2 項改 0）、35725413 q3 改 1、36902678 q5 改 1；原則統一後重新產生
with open("signatures/quality_adjudication_record_20261003.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rec[0].keys())); w.writeheader(); w.writerows(rec)
# 最終分數：55 篇
items = ["q1","q2","q3","q4","q5","q6","q7"]
r3 = {r["pmid"]: r for r in csv.DictReader(open("signatures/quality_rating_codex_20260929.csv", encoding="utf-8"))}
idx = {r["pmid"]: r for r in csv.DictReader(open("signatures/signature_index.csv", encoding="utf-8"))}
out = []
for p in sorted(r3):
    row = {"pmid": p, "signature_id": idx[p]["signature_id"]}
    for it in items: row[it] = D[(p, it)][0] if (p, it) in D else int(r3[p][it]); row[it + "_adjudicated"] = (p, it) in D
    row["total_q2_q7"] = sum(row[it] for it in items[1:]); out.append(row)
with open("signatures/quality_scores_final_20261003.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(out[0].keys())); w.writeheader(); w.writerows(out)
# 裁定結果對各評分者的一致
for n in ["rater1_sonnet", "rater2_user", "rater3_codex"]:
    xs = [x for x in rec if x[n] != ""]
    print(n, "adjudicated items rated:", len(xs), "| final agrees:", sum(int(x[n]) == x["final"] for x in xs))
print("evidence proposal agrees with final:", sum(int(x["evidence_proposed"]) == x["final"] for x in rec), "/", len(rec))
print("final 1/0:", sum(x["final"] for x in rec), len(rec) - sum(x["final"] for x in rec))
