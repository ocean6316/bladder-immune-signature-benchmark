#!/usr/bin/env bash
# 08c_codex_quality_run.sh — Step 8 評分者 3：Codex CLI（read-only、工作目錄為研究資料夾以外的輸入資料夾、每批一個新 session）
# 用法：bash 08c_codex_quality_run.sh <batch_dir>   （batch_dir 由 08b_codex_quality_prep.py 產生）
# 輸出：<batch_dir>/out/batch_XX.json（Codex 最後回覆）、batch_XX_events.jsonl（事件紀錄，供稽核是否讀取其他檔案）
set -u
D="$1"; P="C:/專案/PDL1_manuscript/路線C_benchmark_20260919"
CODEX="$(command -v codex 2>/dev/null || true)"
[ -z "$CODEX" ] && CODEX="$(ls -t "$LOCALAPPDATA/OpenAI/Codex/bin/"*/codex.exe 2>/dev/null | head -1)"
mkdir -p "$D/out"; cd "$D"
for f in batch_*.md; do
  b="${f%.md}"
  if [ -s "out/$b.json" ]; then echo "$b exists, skip"; continue; fi
  echo "$(date +%H:%M:%S) start $b"
  cat "$f" | "$CODEX" exec -C "$D" -s read-only --skip-git-repo-check --json -o "$D/out/$b.json" "$(cat "$P/scripts/08c_codex_quality_prompt.md")" > "out/${b}_events.jsonl" 2> "out/${b}_err.log"
  echo "$(date +%H:%M:%S) done $b exit $?"
done
