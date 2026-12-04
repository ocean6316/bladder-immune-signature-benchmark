# 路線 F 凍結前核對（只用旗標、歸屬層表與路線 C、D 已公開的整體分數判定；不讀任何存活資料）
# 用法：python scripts/02f_eligible_cohorts.py <layers tag, 如 20261103> <out_date>
# 對每個可套用（層 A 或層 B）signature 列出：合格保留世代（旗標 independent、範圍一致）、k、pooled 事件數（取自路線 C、D 設計文件的已公開數字）、
#   M2 成分數 K、EPV 檢查（pooled 事件 ≥ 10 × (K + 世代特定分期係數數 k)）、留一世代交叉各世代是否可估計（留下世代只配一對成分加分期：事件 ≥ 30）。
# 另重做「可套用者 × 既有重現判定」交叉表（計畫 v2 3.3 定義下的新集合）。
import sys, os
import pandas as pd
tag, out_date = sys.argv[1], sys.argv[2]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
base = os.path.join(root, "..")
# 已公開事件數（路線 C 設計 v2.1 第 280、333 行；companion project step4b 三世代 pooled 85 = 30 + 23 + 32）
EVENTS = {"bladder": {"GSE31684": 65, "GSE48075": 45, "GSE32894": 25, "GSE13507": 32},
          "kidney": {"RECA": 30, "EMTAB1980": 23, "CPTAC": 32}}
MIBC = ["GSE31684", "GSE48075"]; MIXED = ["GSE32894", "GSE13507"]
rows = []; cross = []
for cancer in ["bladder", "kidney"]:
    lay = pd.read_csv(os.path.join(root, "results", f"step1_layers_{cancer}_{tag}.csv"))
    lay = lay[lay.tag == f"{tag}m"]
    if cancer == "bladder":
        fl = pd.read_csv(os.path.join(base, "路線C_benchmark_20260919", "signatures", "cohort_overlap_flags_20260929.csv"), dtype=str)
        flags = fl.pivot(index="signature_id", columns="cohort", values="independence")
        scope = pd.read_csv(os.path.join(base, "路線C_benchmark_20260919", "results", "signature_scope_20260929.csv"), dtype=str).set_index("signature_id")
        calls = pd.read_csv(os.path.join(base, "路線C_benchmark_20260919", "results", "step4_signature_calls_20260929.csv"), dtype=str)
        if "variant" in calls.columns and (calls.variant == "zscore").any():
            calls = calls[calls.variant == "zscore"]
        status = calls.set_index("signature_id")["status"]
    else:
        flags = pd.read_csv(os.path.join(base, "companion_project", "signatures", "cohort_overlap_flags_20261011.csv"), dtype=str).set_index("signature_id")
        pooled = pd.read_csv(os.path.join(base, "companion_project", "results", "step4b_pooled_20261005_n53.csv"), dtype=str)
        if (pooled.variant == "zscore").any():
            pooled = pooled[pooled.variant == "zscore"]
        status = pooled.set_index("signature_id")["status"]
    for _, r in lay.iterrows():
        sid = r.signature_id
        if r.layer == "none":
            continue
        if cancer == "bladder":
            sc = scope.loc[sid, "scope_claim"] if sid in scope.index else "all_BLCA"
            cand = MIBC if sc == "MIBC" else MIBC + MIXED
        else:
            sc = "ccRCC"; cand = list(EVENTS["kidney"])
        ok = [c for c in cand if sid in flags.index and str(flags.loc[sid, c]) == "independent"]
        ev = sum(EVENTS[cancer][c] for c in ok)
        K = int(r.n_named) + (1 if r.n_residual >= 1 else 0)
        k = len(ok)
        need = 10 * (K + k)
        loco = {c: EVENTS[cancer][c] >= 30 for c in ok}
        # 留一世代每輪：訓練側 k-1 世代 pooled 事件 ≥ 10 × (K + k - 1) 且留下世代 ≥ 30（計畫 v4 4.5）
        rounds_ok = sum(1 for c in ok if EVENTS[cancer][c] >= 30 and (ev - EVENTS[cancer][c]) >= 10 * (K + k - 1)) if k >= 2 else 0
        # 6.9 腎不含 RECA-EU：剩餘世代 pooled 事件 ≥ 10 × (K + k')
        ok9 = [c for c in ok if c != 'RECA']; ev9 = sum(EVENTS[cancer][c] for c in ok9)
        noreca_estimable = int(cancer == 'kidney' and len(ok9) >= 1 and ev9 >= 10 * (K + len(ok9)))
        st = status.get(sid, "not_in_route_calls")
        rows.append(dict(cancer=cancer, signature_id=sid, layer=r.layer, scope_claim=sc, n_named=int(r.n_named), K_components=K,
                         eligible_cohorts=";".join(ok), k=k, pooled_events=ev, epv_required=need, pooled_m2_estimable=int(ev >= need and k >= 1),
                         mibc_only_events=sum(EVENTS[cancer][c] for c in ok if c in MIBC) if cancer == "bladder" else ev,
                         loco_estimable_cohorts=sum(loco.values()), loco_applicable=int(k >= 2 and sum(loco.values()) >= 2),
                         loco_rounds_estimable=rounds_ok, loco_applicable_v4=int(ev >= need and k >= 2 and rounds_ok >= 2),
                         noreca_events=ev9 if cancer == 'kidney' else None, noreca_estimable=noreca_estimable,
                         route_status=st))
    d = pd.DataFrame([x for x in rows if x["cancer"] == cancer])
    print(f"==== {cancer}: eligible {len(d)} | layer A {int((d.layer=='A').sum())} | B {int((d.layer=='B').sum())}")
    print("k distribution:", d.k.value_counts().sort_index().to_dict())
    print("pooled M2 estimable:", int(d.pooled_m2_estimable.sum()), "| by layer:", d.groupby("layer").pooled_m2_estimable.sum().to_dict())
    print("LOCO applicable (k>=2, >=2 cohorts with >=30 events):", int(d.loco_applicable.sum()), "| by layer:", d.groupby("layer").loco_applicable.sum().to_dict())
    print("LOCO applicable v4 (main pooled estimable, k>=2, >=2 rounds with training EPV and holdout>=30):", int(d.loco_applicable_v4.sum()), "| by layer:", d.groupby("layer").loco_applicable_v4.sum().to_dict())
    if cancer == "kidney": print("6.9 without RECA-EU estimable:", int(d.noreca_estimable.sum()), "| by layer:", d.groupby("layer").noreca_estimable.sum().to_dict())
    print("valid-subset candidates in denominator (layer A, estimable):", d[(d.layer=="A") & (d.pooled_m2_estimable==1)].signature_id.tolist())
    ct = pd.crosstab(d.layer, d.route_status, margins=True)
    print(ct)
    ct2 = ct.reset_index().melt(id_vars="layer", var_name="route_status", value_name="n"); ct2["cancer"] = cancer; cross.append(ct2)
    if cancer == "bladder":
        print("MIBC-only pooled events < 20*? (k_mibc):", d.assign(k_mibc=d.eligible_cohorts.apply(lambda s: sum(c in MIBC for c in s.split(';') if c))).k_mibc.value_counts().to_dict())
out = pd.DataFrame(rows)
f1 = os.path.join(root, "results", f"step1_eligible_cohorts_{out_date}.csv"); out.to_csv(f1, index=False, encoding="utf-8")
f2 = os.path.join(root, "results", f"step1_eligible_vs_reproduction_{out_date}.csv"); pd.concat(cross).to_csv(f2, index=False, encoding="utf-8")
print("寫出：", f1, f2)
