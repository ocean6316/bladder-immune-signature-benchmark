# 14_export_ai_prompts.py — 依 CSBJ 出版倫理（Methods 須揭露完整 prompt 與 AI 工具版本），自 Claude Code 工作階段紀錄匯出所有派給 subagent 的任務 prompt。
# 來源：~/.claude/projects/C-----PDL1-manuscript/*.jsonl（主工作階段）；只取 Agent／Task 工具呼叫的輸入（description、prompt、指定模型）與時間戳記，
#   並以 subagents/agent-*.jsonl 的實際回應模型補上版本。只收與路線 C 有關者（prompt 提到「路線C」或 benchmark 的檔案路徑）。
# 另外列出主工作階段使用的模型與期間；互動式對話全文不在此匯出（量大，另行封存）。
# 用法：python scripts/14_export_ai_prompts.py
# 輸出：CSBJ投稿/supplementary/ai_prompts/subagent_prompts_20261003.jsonl、subagent_prompt_index_20261003.csv、session_models_20261003.csv
import json, glob, os, csv, collections

SRC = os.path.expanduser(r'~\.claude\projects\C-----PDL1-manuscript')
OUT = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919\CSBJ投稿\supplementary\ai_prompts'
os.makedirs(OUT, exist_ok=True)
KEY = ('路線C', 'benchmark_20260919', '論文報告品質評分')
EXCL = ('路線D', 'RCC', 'ccRCC', '腎細胞癌')   # 其他專案的任務不收

def models_in(path):
    c = collections.Counter()
    with open(path, encoding='utf-8', errors='ignore') as f:
        for line in f:
            try: o = json.loads(line)
            except Exception: continue
            m = (o.get('message') or {}).get('model')
            if m and m.startswith('claude'): c[m] += 1
    return c

recs, sess = [], []
for p in sorted(glob.glob(os.path.join(SRC, '*.jsonl'))):
    sid = os.path.basename(p)[:-6]; first = last = None
    with open(p, encoding='utf-8', errors='ignore') as f:
        for line in f:
            try: o = json.loads(line)
            except Exception: continue
            ts = o.get('timestamp')
            if ts: first = first or ts; last = ts
            msg = o.get('message') or {}
            if msg.get('role') != 'assistant' or not isinstance(msg.get('content'), list): continue
            for blk in msg['content']:
                if blk.get('type') == 'tool_use' and blk.get('name') in ('Agent', 'Task'):
                    inp = blk.get('input') or {}; pr = inp.get('prompt', '')
                    if not any(k in pr for k in KEY) or any(k in pr for k in EXCL): continue
                    recs.append(dict(session=sid, timestamp=ts, tool_use_id=blk.get('id'), description=inp.get('description', ''),
                                     requested_model=inp.get('model', '') or 'inherit', subagent_type=inp.get('subagent_type', '') or 'general-purpose',
                                     main_model=msg.get('model', ''), prompt=pr))
    mc = models_in(p)
    sub = collections.Counter()
    for q in glob.glob(os.path.join(SRC, sid, 'subagents', '*.jsonl')): sub += models_in(q)
    sess.append(dict(session=sid, first=first, last=last, main_models='; '.join(f'{k} ({v})' for k, v in mc.most_common()),
                     subagent_models='; '.join(f'{k} ({v})' for k, v in sub.most_common())))

recs.sort(key=lambda r: r['timestamp'] or '')
with open(os.path.join(OUT, 'subagent_prompts_20261003.jsonl'), 'w', encoding='utf-8') as f:
    for r in recs: f.write(json.dumps(r, ensure_ascii=False) + '\n')
with open(os.path.join(OUT, 'subagent_prompt_index_20261003.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.writer(f); w.writerow(['n', 'timestamp', 'session', 'description', 'requested_model', 'main_model', 'prompt_chars'])
    for i, r in enumerate(recs, 1): w.writerow([i, r['timestamp'], r['session'][:8], r['description'], r['requested_model'], r['main_model'], len(r['prompt'])])
with open(os.path.join(OUT, 'session_models_20261003.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=list(sess[0])); w.writeheader(); w.writerows(sess)
print('subagent prompts:', len(recs))
for r in recs: print(r['timestamp'][:16], r['requested_model'][:8], r['description'][:70])
for s in sess: print(s['session'][:8], s['first'][:10] if s['first'] else '', '|', s['main_models'], '|', s['subagent_models'])
