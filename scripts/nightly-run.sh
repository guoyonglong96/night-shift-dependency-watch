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
export GEMINI_API_KEY=$(cat ~/.config/gemini-api-key-2)
export OMEGA_GOOGLE_MODEL=gemini-2.5-flash
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$REPO_DIR/state/nightly-$(date +%Y%m%d-%H%M).log"
TIMEOUT_MS="${1:-21600000}"
SESSION="nightwatch"

# NOTE (2026-12-20 dry run): create the tmux session FIRST, then start the
# watcher. Starting the watcher first races: its first has-session check runs
# before the session exists, it breaks immediately, and no approval is ever
# pressed. The v1 watcher also could not match wrapped multi-line prompts;
# scripts/omega-watcher.sh v2 fixes that (see its header).
# NOTE (2026-12-22 00:38 run): the first launch "completed" the whole loop in
# ~4 min by replaying the Dec-20 dry run from Omega's automatic memory
# (no fresh scan.sh, no Tirion call, no tests — findings copied from memory).
# --no-memory stops that recall, and the prompt below forces fresh execution.
# NOTE (2026-12-22 02:40 fix): `omega agents run` has NO shell and NO
# delegation (its --help says so). The agent cannot run scripts/scan.sh or
# invoke Tirion itself — attempt 2 proved it (43 messages re-reading files,
# no scan, no Tirion call). So the LAUNCHER runs the scan here (real raw
# files + log evidence), and scripts/tirion-bridge.sh is the run's hands for
# Tirion (file-based delegation, see omega-agent.md §3). --no-compact turns
# off the default local compaction summary model calls: a candidate source
# NOTE (2026-12-22 08:00 key2): this run uses a dedicated second Gemini key
# (~/.config/gemini-api-key-2) instead of the shared key. OMEGA_GOOGLE_MODEL
# overrides the built-in Google vendor default (gemini-3.5-flash-lite in
# VENDOR_PROFILES) for any secondary model resolution; the main model is
# already pinned by --model google:gemini-2.5-flash. Tirion re-authed to key2.
# of the unexplained flash-lite 429s (the run itself never calls flash-lite).
STAMP="$(date +%Y%m%d)"
echo "--- launcher scan $STAMP ---" >> "$LOG"
(cd "$REPO_DIR" && bash scripts/scan.sh target-context-receipt >> "$LOG" 2>&1) \
  || echo "WARNING: launcher scan failed" | tee -a "$LOG"
tmux kill-session -t "$SESSION" 2>/dev/null
tmux new-session -d -s "$SESSION" -x 140 -y 40 \
  "export GEMINI_API_KEY=\$(cat ~/.config/gemini-api-key-2); export TIRION_BUILD_BASE_MODEL=gemini-2.5-flash; export OMEGA_GOOGLE_MODEL=gemini-2.5-flash; export PATH=\"\$HOME/.npm-global/bin:\$HOME/.local/bin:\$PATH\"; cd '$REPO_DIR' && omega agents run 'Read omega-agent.md and run one full nightly loop against target-context-receipt/, checkpointing to state/checkpoint.json after every step. Work fast and do not plan at length. The launcher already ran scripts/scan.sh for today: verify state/outdated-raw-$STAMP.json and state/audit-raw-$STAMP.json exist and are dated $STAMP, then build findings only from those files; if they are missing or stale, report the scan as failed and stop the loop — never use older raw files and never report a scan you did not verify. You have no shell tool and cannot invoke Tirion directly: to delegate an upgrade, write state/delegate-<package>-<version>.json {\"package\":...,\"version\":...,\"branch\":\"night-watch/<package>-<version>\"} and then wait for state/tirion-result-<package>-<version>.json to appear (re-read it until it exists); never report a Tirion outcome without that result file. Do NOT reuse any result from a previous run or from memory: never report a step done without its evidence in the log.' --model google:gemini-2.5-flash --workspace '$REPO_DIR' --no-memory --no-compact --approval prompt --timeout-ms $TIMEOUT_MS 2>&1 | tee '$LOG'; echo UNATTENDED_DONE_MARKER; sleep 600"
sleep 2
nohup bash "$REPO_DIR/scripts/omega-watcher.sh" "$SESSION" 21600 \
  > "$REPO_DIR/state/watcher-$(date +%Y%m%d-%H%M).log" 2>&1 &
# Kill any stale bridge from an earlier attempt (safe pattern: pgrep +
# exclude self, never pkill -f), then start this run's bridge.
for P in $(pgrep -f "tirion-bridge.sh" 2>/dev/null); do
  [ "$P" != "$$" ] && [ "$P" != "$PPID" ] && kill "$P" 2>/dev/null
done
nohup bash "$REPO_DIR/scripts/tirion-bridge.sh" 21600 \
  > "$REPO_DIR/state/bridge-$(date +%Y%m%d-%H%M).log" 2>&1 &

echo "Night watch started in tmux session '$SESSION' (timeout ${TIMEOUT_MS}ms)"
echo "Log: $LOG"
echo "Watch: tmux attach -t $SESSION"
