#!/bin/bash
# Nightly unattended run launcher (live-1).
# Starts the Omega night-watch agent in a tmux session with the auto-approver
# watching it. Survives SSH disconnects; the run logs to state/nightly-*.log.
# The 6-hour overnight run: pass --timeout-ms 21600000 (Omega's default is
# 4h and would cut the run short).
#
# Usage: bash scripts/nightly-run.sh [timeout-ms, default 21600000]
set -u
export PATH="$HOME/.npm-global/bin:$HOME/.local/bin:$PATH"
export GEMINI_API_KEY=$(cat ~/.config/gemini-api-key)
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$REPO_DIR/state/nightly-$(date +%Y%m%d-%H%M).log"
TIMEOUT_MS="${1:-21600000}"
SESSION="nightwatch"

# NOTE (2026-12-20 dry run): create the tmux session FIRST, then start the
# watcher. Starting the watcher first races: its first has-session check runs
# before the session exists, it breaks immediately, and no approval is ever
# pressed. The v1 watcher also could not match wrapped multi-line prompts;
# scripts/omega-watcher.sh v2 fixes that (see its header).
tmux kill-session -t "$SESSION" 2>/dev/null
tmux new-session -d -s "$SESSION" -x 140 -y 40 \
  "export GEMINI_API_KEY=\$(cat ~/.config/gemini-api-key); export PATH=\"\$HOME/.npm-global/bin:\$HOME/.local/bin:\$PATH\"; cd '$REPO_DIR' && omega agents run 'Read omega-agent.md and run one full nightly loop against target-context-receipt/, checkpointing to state/checkpoint.json after every step.' --model google:gemini-2.5-flash --workspace '$REPO_DIR' --approval prompt --timeout-ms $TIMEOUT_MS 2>&1 | tee '$LOG'; echo UNATTENDED_DONE_MARKER; sleep 600"
sleep 2
nohup bash "$REPO_DIR/scripts/omega-watcher.sh" "$SESSION" 21600 \
  > "$REPO_DIR/state/watcher-$(date +%Y%m%d-%H%M).log" 2>&1 &

echo "Night watch started in tmux session '$SESSION' (timeout ${TIMEOUT_MS}ms)"
echo "Log: $LOG"
echo "Watch: tmux attach -t $SESSION"
