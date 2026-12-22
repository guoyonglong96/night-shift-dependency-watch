#!/bin/bash
# Raw scan dump. The LAUNCHER calls this before the agent starts (the agent
# has no shell tool and cannot run it — 2026-12-22 fix): it writes the raw
# machine-readable output of npm outdated and npm audit straight to state/,
# so findings are ground truth, not recall. The agent verifies the raw files
# exist and are dated today, then builds findings only from them.
#
# 2026-12-20 dry-run lesson: Omega + gemini-2.5-flash wrote a findings file
# with fabricated entries (@forge/bundler, jose — not in the tree), a wrong
# latest version (@forge/api 8.7.0, real 8.6.1) and audit counts of 0
# (real: moderate 3, total 3), while claiming the scan was complete.
# Rule from then on: findings are built ONLY from these raw files.
#
# Usage: bash scripts/scan.sh <target-dir>   (run from the repo root)
set -u
TARGET="${1:?target dir required}"
STAMP="$(date +%Y%m%d)"
cd "$TARGET" || exit 1
npm outdated --all --json > ../state/outdated-raw-$STAMP.json 2>/dev/null
npm audit --json > ../state/audit-raw-$STAMP.json 2>/dev/null
echo "wrote state/outdated-raw-$STAMP.json state/audit-raw-$STAMP.json"
python3 -c "
import json
o=json.load(open('../state/outdated-raw-$STAMP.json'))
a=json.load(open('../state/audit-raw-$STAMP.json'))
print('outdated packages:', len(o))
print('audit vulns:', a.get('metadata',{}).get('vulnerabilities',{}))
"
