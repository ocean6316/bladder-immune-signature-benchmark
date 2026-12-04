# 14b_build_ai_supplement.py — 組成 Supplementary Methods S1（AI 使用與完整 prompt），回應 CSBJ 出版倫理「Methods 須揭露完整 prompt 與 AI 工具版本」。
# 內容：A. 任務、工具與版本、人工角色、查核方式總表；B. 互動式工作階段說明與各工作階段模型；C. 逐字 prompt：抽取 agent 範本與抽取規範、
#   評分規範與 Codex 評分 prompt、全部 subagent 任務 prompt（14_export_ai_prompts.py 匯出，依時間排序）。prompt 保留原文語言（中文或英文）。
# 用法：python scripts/14b_build_ai_supplement.py（先跑 14_export_ai_prompts.py）
# 輸出：CSBJ投稿/supplementary/Supplementary_Methods_S1_AI_use_20261003.md
import json, csv, os

R = r'C:\專案\PDL1_manuscript\路線C_benchmark_20260919'
P = os.path.join(R, 'CSBJ投稿', 'supplementary')
recs = [json.loads(l) for l in open(os.path.join(P, 'ai_prompts', 'subagent_prompts_20261003.jsonl'), encoding='utf-8')]
sess = list(csv.DictReader(open(os.path.join(P, 'ai_prompts', 'session_models_20261003.csv'), encoding='utf-8')))
rd = lambda f: open(os.path.join(R, f), encoding='utf-8').read().strip()

out = []
w = out.append
w('# Supplementary Methods S1. Use of AI-assisted tools and full prompts\n')
w('This supplement accompanies the section Use of AI-assisted tools and follows the journal policy that the AI tools, their versions and the full prompts used in producing the work be disclosed.')
w('Prompts are reproduced verbatim in their original language (Chinese or English); file paths refer to the project repository.\n')
w('## A. Tasks, tools, human roles and verification\n')
w('| Task | Tool and version | Dates (2026) | Human role | Verification |')
w('|---|---|---|---|---|')
rows = [
 ('Development of the detailed protocol', 'Claude Opus 5.5 and Claude Fable 5.1 (Anthropic), interactive sessions', '20–29 Sep', 'First author defined the study question, scope and analytical priorities and approved the study decisions', 'Version-controlled protocol and deviation log'),
 ('Title and abstract screening', 'Claude Opus 5 and 5.5, Claude Fable 5.1, interactive sessions; criteria in Supplementary Methods (search and selection)', '19–20 Sep', 'First author decided on the class of conditional records', 'Scripted first-round rules; screening decisions recorded per record'),
 ('Full-text data extraction, figure reading, reporting-quality rater 1', 'Claude Sonnet 5 subagents (prompt C1)', '20–22 Sep', 'First author supplied PDFs not openly available', 'Validation script; PyMuPDF sign check (13 PDFs); fidelity analysis; second extraction'),
 ('Implementation and execution of the analysis code; step reports', 'Claude Opus 5.5, interactive session', '29 Sep–3 Oct', 'Directed by the first author, who reviewed each step report and decided on study choices', 'Fully reproducible scripts (seed 2026); internal reviews; [FILL after review: review of the pipeline and code by a co-author with bioinformatics expertise (C.-H.L.)]'),
 ('Parsing of reported validation metrics (Step 7)', 'Claude Sonnet 5.5 subagent (prompt in C3)', '29 Sep', '—', 'Spot check of 10 of 140 rows by an independent review'),
 ('Reporting-quality rater 3', 'Codex CLI 0.158.0-alpha.2.1 (OpenAI), model gpt-5.6-sol, reasoning effort high, read-only sandbox, input folder outside the project (prompt C2)', '29 Sep–1 Oct', '—', 'Event logs audited: no file access beyond the supplied text'),
 ('Evidence retrieval for rating disagreements (blinded to ratings)', 'Claude Sonnet 5.5 subagent (prompt in C3)', '3 Oct', '—', 'Evidence quotes stored with locations'),
 ('Adjudication of rating disagreements', 'Claude Opus 5.5 (aware of reproducibility results)', '3 Oct', 'Rater 2 discussed and accepted adjudications differing from rater 2', 'Sensitivity analyses with rater 1, rater 3 and rater 2 original scores'),
 ('Internal methodological reviews of the protocol, step reports, figures and manuscript', 'Claude Sonnet 5.5 and Opus 5.5 subagents (prompts in C3)', '29 Sep–3 Oct', 'First author reviewed the resulting revisions', 'Each review and its handling recorded'),
 ('Independent second extraction (instructed not to access the first extraction)', 'Claude Sonnet 5.5 subagents (prompts in C3)', '3 Oct', '—', 'Term-by-term comparison script'),
 ('Assistance in preparing the manuscript', 'Claude Opus 5.5, interactive session', '3 Oct onwards', 'Authors revised and approved the text [FILL]', 'Internal reviews against source results'),
]
for r in rows: w('| ' + ' | '.join(r) + ' |')
w('')
w('Human input (first author): study direction and scope; decisions on duplicate handling, conditional records and analysis choices proposed during the work; provision of full texts obtained through institutional access; rater 2 scores for 12 papers; review of the protocol, every step report and the manuscript.')
w('')
w('## B. Interactive sessions\n')
w('Protocol development, screening, coordination of extraction, analysis code and manuscript drafting were carried out in interactive Claude Code sessions in which the first author gave instructions and approved decisions step by step.')
w('These sessions comprise several thousand exchanges and cannot be reproduced in full here; the session logs are retained and are available from the corresponding author on request.')
w('Models recorded in the project sessions (number of model responses):\n')
w('| Session (start date) | Main session models | Subagent models |')
w('|---|---|---|')
for s in sess:
    w(f"| {s['session'][:8]} ({(s['first'] or '')[:10]}) | {s['main_models']} | {s['subagent_models']} |")
w('\nSessions c4e94109 (18 Sep) and 3bd40d0f (29 Sep onwards) concerned other projects in the same folder (re-analysis of a previous manuscript and a renal cancer study) and are listed for completeness only.\n')
w('## C. Verbatim prompts\n')
w('### C1. Data extraction (Claude Sonnet 5 subagents)\n')
w('Agent prompt template (`signatures/agent_prompt_template.md`; {PAPER_LIST} was replaced by the papers of each batch):\n')
w('```text\n' + rd('signatures/agent_prompt_template.md') + '\n```\n')
w('Extraction protocol read by each agent (`signatures/抽取規範_v1_20260920.md`):\n')
w('```text\n' + rd('signatures/抽取規範_v1_20260920.md') + '\n```\n')
w('### C2. Reporting-quality rating protocol and rater 3 prompt\n')
w('Rating protocol (`signatures/報告品質評分規範_v1_20260929.md`):\n')
w('```text\n' + rd('signatures/報告品質評分規範_v1_20260929.md') + '\n```\n')
w('Codex CLI prompt (`scripts/08c_codex_quality_prompt.md`), run as `codex exec -s read-only --json` with the paper texts on standard input (`scripts/08c_codex_quality_run.sh`):\n')
w('```text\n' + rd('scripts/08c_codex_quality_prompt.md') + '\n```\n')
w('### C3. All subagent task prompts\n')
w(f'{len(recs)} prompts issued to Claude subagents in the project, in chronological order (exported from the session logs by `scripts/14_export_ai_prompts.py`). "inherit" means the subagent used the main-session model.\n')
for i, r in enumerate(recs, 1):
    w(f"#### C3.{i}. {r['description']}\n")
    w(f"Timestamp (UTC): {r['timestamp']}; requested model: {r['requested_model']}; main-session model: {r['main_model']}.\n")
    w('```text\n' + r['prompt'].strip().replace('```', "'''") + '\n```\n')
open(os.path.join(P, 'Supplementary_Methods_S1_AI_use_20261003.md'), 'w', encoding='utf-8').write('\n'.join(out))
print('written; prompts:', len(recs), '; chars:', sum(len(x) for x in out))
