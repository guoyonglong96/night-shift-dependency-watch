#!/bin/bash
# Auto-approver for Omega unattended runs (v2).
# Polls a tmux pane; whenever a live "Approve ...? [y/N]" prompt is waiting,
# sends a scripted "y". Prompts are strictly serial, so nothing is missed or
# double-pressed.
#
# v2 fix (2026-12-20 dry run): the v1 regex 'Approve .*\[y/N\]$' required
# "Approve" and "[y/N]" on the SAME line. Long file contents wrap across
# lines, so the prompt never matched and the run sat waiting. v2 matches the
# two conditions independently (pane contains "Approve" AND some line ends
# with "[y/N]"), and only presses when the pane content changed since the
# last press, so a lingering prompt can't be double-approved.
# v3 fix (2026-12-22 02:15): the token itself can split across the wrap
# boundary ("[y" at end of one line, "/N]" at the start of the next), so no
# line ends with "[y/N]" and v2 never fires. Accept the split form too.
# v3.1 fix (2026-12-22 02:40): v3 double-presses: after "y" is sent, the
# answered prompt still shows the split token ("[y" line + "/N] y" line), so
# the pane still matches and the watcher presses y again and again (3x in
# 4s on attempt 2). A live prompt is the LAST non-empty line(s) of the pane:
# an answered prompt has "y"/"N" after the token and no longer matches.
# Usage: bash omega-watcher.sh <tmux-session> [max-seconds, default 21600 = 6h]
SESSION="$1"
MAX_SECS="${2:-21600}"
END=$((SECONDS + MAX_SECS))
LAST_HASH=""
while [ $SECONDS -lt $END ]; do
  tmux has-session -t "$SESSION" 2>/dev/null || break
  PANE=$(tmux capture-pane -t "$SESSION" -p 2>/dev/null)
  HASH=$(printf '%s' "$PANE" | md5sum | cut -d' ' -f1)
  PROMPT_WAITING=0
  if echo "$PANE" | grep -q "Approve "; then
    LAST2=$(printf '%s' "$PANE" | grep -v '^[[:space:]]*$' | tail -2)
    LAST=$(printf '%s' "$LAST2" | tail -1)
    PREV=$(printf '%s' "$LAST2" | head -1)
    if echo "$LAST" | grep -qE '\[y/N\][[:space:]]*$'; then PROMPT_WAITING=1; fi
    if echo "$PREV" | grep -qE '\[y[[:space:]]*$' && echo "$LAST" | grep -qE '^/N\][[:space:]]*$'; then PROMPT_WAITING=1; fi
  fi
  if [ "$PROMPT_WAITING" = 1 ]; then
    if [ "$HASH" != "$LAST_HASH" ]; then
      tmux send-keys -t "$SESSION" y Enter
      echo "$(date -u +%H:%M:%S) sent y"
      LAST_HASH="$HASH"
    fi
  fi
  if echo "$PANE" | grep -q "omega-agents: completed"; then
    echo "$(date -u +%H:%M:%S) run completed, watcher exiting"
    break
  fi
  sleep 2
done
echo "watcher done"
