# PR draft — chore(deps): upgrade @forge/api 5.3.0 → 8.6.1

Status: **DRAFT — not opened.** The target repo (`context-receipt`) is not on
GitHub yet and the agent repo (`night-shift-dependency-watch`) still needs to
be created in the browser, so there is nowhere to open this PR against. Branch
and diff are ready on live-1 (`~/night-shift/target-context-receipt`, branch
`night-watch/forge-api-8.6.1`, commit `3c35c30`).

## Proposed title

`chore(deps): upgrade @forge/api 5.3.0 → 8.6.1`

## Proposed body

### What

Upgrade the only direct dependency, `@forge/api`, from 5.3.0 to 8.6.1.

### Why

`npm audit` on the baseline reports 3 moderate vulnerabilities, all tracing to
one root cause — `minimatch` (via `@forge/egress` → `@forge/api`):

- `minimatch` — potential denial of service via globparts amplification
  (GHSA-g3hv-75wg-m249, moderate)
- `minimatch` — `minimatch.escape()` output matches more or less than the
  literal input (GHSA-c859-jr93-m5j4, moderate, CVSS 5.4)

The audit fix is `@forge/api` 8.6.1. No safe semver-compatible upgrade exists
anywhere in the tree — every outdated package is a major-version jump
(`npm outdated --all`: 9 packages, all `current == wanted < latest`).

### Compatibility check

- The repo's only Forge import is `import api, { route } from '@forge/api'`
  and its only call is `api.asUser().requestJira(path, options)`.
- Across 6.x–8.x the default export `api` and named export `route` keep the
  same usage contract. 8.0.0 removed the deprecated `storage` module (replace
  with `@forge/kvs`) — this repo does not use it.
- Full changelog check was done by Tirion during the dry run
  (see `../state/tirion-dry-run.md` on live-1).

### Test evidence

- `node --test` on the branch: **29/29 pass, 0 fail** (baseline was also 29/29).
- Diff: 2 files — `package.json` (1 line) and `package-lock.json`.

### SonarQube gate

**PENDING — not run.** The SonarQube Cloud project for this repo is not set
up yet (needs a browser login to sonarcloud.io with GitHub OAuth). Do not
merge until the quality gate passes on this branch.

### Review note

This is a **major-version bump**, so per the night-watch policy it needs a
human review before opening — Tirion's dry-run verdict was "safe, open the
PR", but the major-bump rule holds: a human confirms the changelog check
above before this goes out.

---

*Opened by the Dependency Night Watch agent squad (Omega + Tirion) — Night
Shift hackathon entry. Morning report: `state/morning-report-20261220.md`.*
