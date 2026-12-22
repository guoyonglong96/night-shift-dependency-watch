#!/bin/bash
# Retry wrapper for the 6h night watch (2026-12-22): Omega dies on Gemini 429
# within ~90s when the shared free-tier bucket is exhausted. Each relaunch is
# a fresh session; omega-agent.md says a restart reads state/checkpoint.json
# and resumes from `next`, so no completed step is redone.
# Max 3 attempts with 300s backoff; exits 0 once the run survives 150s.
# FIX v2: 429 check must grep the WHOLE newest log (tail -5 missed it: the
# 429 JSON sits at the top of the log, not the tail).
set -u
cd ~/night-shift
LOG=state/retry-20261222.log
echo "$(date -u +%H:%M:%S) retry wrapper start (v2)" | tee -a "$LOG"
for ATTEMPT in 1 2 3; do
  for P in $(pgrep -f "omega-watcher.sh nightwatch" 2>/dev/null); do
    [ "$P" != "$$" ] && kill "$P" 2>/dev/null
  done
  echo "$(date -u +%H:%M:%S) attempt $ATTEMPT: launching" | tee -a "$LOG"
  bash scripts/nightly-run.sh 21600000 >> "$LOG" 2>&1
  sleep 150
  if tmux capture-pane -t nightwatch -p 2>/dev/null | grep -q UNATTENDED_DONE_MARKER; then
    LATEST_LOG=$(ls -t state/nightly-*.log | head -1)
    if grep -q "429" "$LATEST_LOG" 2>/dev/null; then
      echo "$(date -u +%H:%M:%S) attempt $ATTEMPT: died on 429, backing off 300s" | tee -a "$LOG"
      sleep 300
      continue
    else
      echo "$(date -u +%H:%M:%S) attempt $ATTEMPT: died WITHOUT 429 - stop, needs human look" | tee -a "$LOG"
      exit 1
    fi
  else
    echo "$(date -u +%H:%M:%S) attempt $ATTEMPT: run alive after 150s" | tee -a "$LOG"
    exit 0
  fi
done
echo "$(date -u +%H:%M:%S) all 3 attempts died on 429" | tee -a "$LOG"
exit 2
