#!/bin/bash
# Tirion bridge for Omega unattended runs (v1, 2026-12-22).
#
# WHY: `omega agents run` has no shell and no delegation (its --help says so:
# "Shell, delegation, run recovery, Studio and cloud connectors are not
# available"), so the Omega agent cannot run scripts/scan.sh and cannot
# invoke Tirion itself. Attempt 2 (2026-12-22 02:09) proved it: 43 messages
# of re-reading files, no scan, no Tirion call. The bridge is the run's
# hands: it polls state/delegate-*.json, runs the pinned Tirion command for
# each request, and writes state/tirion-result-*.json for Omega to read.
# Omega only ever learns a Tirion outcome from a result file, never from
# memory. The launcher (nightly-run.sh) runs scan.sh itself before Omega
# starts, for the same reason.
#
# Protocol (see omega-agent.md §3):
#   Omega writes: state/delegate-<package>-<version>.json
#     {"package": "...", "version": "...",
#      "branch": "night-watch/<package>-<version>",
#      "task": "<optional override prompt for Tirion; default is the upgrade>"}
#   Bridge writes: state/tirion-result-<package>-<version>.json
#     {"package","version","branch","tirion_exit","completed_at_utc","output_tail"}
#   Full Tirion transcript: state/tirion-<package>-<version>.log
#   This script's log: state/bridge-<timestamp>.log (stdout of this script)
#
# Usage: bash tirion-bridge.sh [max-seconds, default 21600 = 6h]
set -u
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$HOME/.npm-global/bin:$HOME/.local/bin:$PATH"
export TIRION_BUILD_BASE_MODEL=gemini-2.5-flash
MAX_SECS="${1:-21600}"
END=$((SECONDS + MAX_SECS))
log(){ echo "$(date -u +%H:%M:%S) $*"; }
log "bridge start (repo $REPO_DIR, max ${MAX_SECS}s)"
while [ $SECONDS -lt $END ]; do
  for REQ in "$REPO_DIR"/state/delegate-*.json; do
    [ -e "$REQ" ] || continue
    BASE=$(basename "$REQ" .json)
    SAFE=$(printf '%s' "$BASE" | tr -cd 'A-Za-z0-9._-')
    if [ "$SAFE" != "$BASE" ]; then
      log "skip unsafe request name: $BASE"
      continue
    fi
    RES="$REPO_DIR/state/${BASE/delegate-/tirion-result-}.json"
    [ -e "$RES" ] && continue
    TMP="$RES.tmp"
    [ -e "$TMP" ] && continue
    touch "$TMP"
    FIELDS=$(python3 - "$REQ" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
pkg = d.get("package", "")
ver = d.get("version", "")
branch = d.get("branch", "night-watch/%s-%s" % (pkg, ver))
task = d.get("task") or (
    "In target-context-receipt, upgrade %s to %s in a branch named %s, "
    "run the full test suite, and report pass/fail with the failing test names."
    % (pkg, ver, branch)
)
print(pkg)
print(ver)
print(branch)
print(task)
PY
)
    PKG=$(printf '%s' "$FIELDS" | sed -n 1p)
    VER=$(printf '%s' "$FIELDS" | sed -n 2p)
    BRANCH=$(printf '%s' "$FIELDS" | sed -n 3p)
    TASK=$(printf '%s' "$FIELDS" | tail -n +4)
    if [ -z "$PKG" ] || [ -z "$VER" ]; then
      log "skip $BASE: missing package/version"
      rm -f "$TMP"
      continue
    fi
    TLOG="$REPO_DIR/state/tirion-$SAFE.log"
    log "delegating $PKG $VER (branch $BRANCH)"
    ( cd "$REPO_DIR" && timeout 1800 tirion --prompt "$TASK" \
        --build-provider-profile google --build-base-model gemini-2.5-flash \
        --allow-network > "$TLOG" 2>&1 )
    EXIT=$?
    python3 - "$RES" "$PKG" "$VER" "$BRANCH" "$EXIT" "$TLOG" <<'PY'
import json, sys, datetime
res, pkg, ver, branch, exitc, tlog = sys.argv[1:7]
try:
    tail = open(tlog, errors="replace").read()[-4000:]
except OSError:
    tail = ""
json.dump({"package": pkg, "version": ver, "branch": branch,
           "tirion_exit": int(exitc),
           "completed_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
           "output_tail": tail}, open(res, "w"), indent=1)
PY
    rm -f "$TMP"
    log "done $PKG $VER (tirion exit $EXIT, result $RES)"
  done
  sleep 10
done
log "bridge done (timeout)"
