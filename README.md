# Night Shift: Dependency Night Watch

An AI agent squad that works while the team sleeps: every night it scans a real
repository for outdated and vulnerable dependencies, upgrades them, and opens a
pull request **only after tests pass and the SonarQube quality gate passes**.

Built for the [Night Shift hackathon](https://www.wemakedevs.org/hackathons/nightshift)
(WeMakeDevs × Sonar × Future AGI, 17–23 Dec 2026).

## How it works

```
Omega (orchestrator) ── scans target repo ──> findings (outdated / audit)
        │                                          │
        │ calls Tirion as its coding worker        ▼
        └──── Tirion upgrades deps in a branch ──> tests + SonarQube gate
                                                        │ pass → open PR
                                                        │ fail → block, log reason
```

- **Omega** (`@future-agi/omega`) is the night-watch orchestrator: it runs the
  nightly loop, keeps the checkpointed state in `state/`, and hands every code
  change to Tirion. Model: `google:gemini-3.5-flash-lite` (Gemini free tier).
- **Tirion** is the primary build tool — it built this squad and performs every
  dependency upgrade. Model: `gemini-3.5-flash-lite` via the Google provider
  profile. See `tirion-notes.md` for the exact build commands.
- **SonarQube Cloud** is the merge gate: no PR is opened unless the main-branch
  quality gate passes on the upgraded code.
- **Other tools used**: Node.js ≥ 22, npm (`outdated` / `audit`), git. No other
  AI coding tools.

## Target repository

`context-receipt` (the team's Codegeist Forge app, Node.js) — scanned in place.
Its only direct dependency is `@forge/api` (`^5.0.0`, lockfile 5.3.0, 12 packages
in the tree). The watch covers the whole tree (`npm outdated --all`, `npm audit`).

## Running it

```bash
# 1. Set the model key (Gemini free tier, never committed):
export GEMINI_API_KEY=$(cat ~/.config/gemini-api-key)

# 2. Start the unattended run (tmux + auto-approver, see scripts/):
bash scripts/nightly-run.sh

# 3. Watch the log:
tail -f state/nightly-*.log
```

The run is designed to survive being killed mid-flight (pull-the-plug test):
state is checkpointed to `state/checkpoint.json` after every completed step, and
a restart resumes from the last checkpoint instead of redoing finished work.
See `docs/pull-the-plug.md` for the test procedure and evidence.

## Run log

Each unattended run appends a timestamped log under `state/`:

- `state/nightly-YYYYMMDD-HHMM.log` — full transcript (scan → upgrade → tests
  → gate → PR), 6+ hours for the overnight run.
- `state/checkpoint.json` — last completed step, so a restart resumes cleanly.

## Cost

$0. Models run on the Gemini free tier; Tirion beta and Omega are free;
SonarQube Cloud is free for public projects. No paid API, no card on file.
