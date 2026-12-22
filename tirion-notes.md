# Tirion build notes

Tirion is the primary build tool for this project: it built the squad
(README, agent definition, scripts) and it performs every dependency upgrade
the Omega orchestrator requests.

## Environment (live-1, verified 2026-12-20)

- Tirion `0.5.0.983` at `~/.local/bin/tirion`
- Omega `1.8.2` at `~/.npm-global/bin/omega` (Node v24.22.1)
- Model for both tools: Gemini free tier, `gemini-2.5-flash`
  (2026-12-22 fix: `gemini-3.5-flash-lite` is banned on this run — its 15/min
  free-tier quota dies on the delegation burst and kills the run with a 429)

## Tirion setup (already done on live-1, recorded here so it is reproducible)

```bash
# Install (once):
curl -fsSL https://raw.githubusercontent.com/tirioncode/tirion/main/install.sh | sh

# Store the Gemini key in Tirion's protected credential store (from stdin,
# never on the command line):
tirion auth set google < ~/.config/gemini-api-key-2  # re-authed 2026-12-22 08:00, key2

# Verify:
tirion auth status   # google + ok
tirion doctor        # all checks green
```

Two gotchas, both verified the hard way:

1. Setting `GOOGLE_API_KEY` alone does **not** work — Tirion reports
   `error: no provider is configured`. The key must be stored with
   `tirion auth set google`.
2. The default provider profile is `openai`. Every call must add
   `--build-provider-profile google --build-base-model gemini-2.5-flash
   --allow-network`, or Tirion again reports no provider configured.
   Never use `gemini-3.5-flash-lite`: an unpinned call falls back to it and its
   15/min quota kills the run with a 429 (2026-12-22, 11 failed starts).

One environment fix (live-1, permanent): `~/.local/share` was mode 775 and
Tirion's file-mutation lease refused to work (`could not acquire the file
mutation lease`). Fixed with `chmod 755 ~/.local/share`. If this machine is
ever re-provisioned and the lease error comes back, check that directory first.

## How Tirion is invoked

```bash
# Direct (one-shot build task):
tirion --prompt "<task>" \
  --build-provider-profile google --build-base-model gemini-2.5-flash --allow-network

# As Omega's worker (Omega calls it like a command; see omega-agent.md §3):
# Omega hands Tirion: upgrade <pkg> to <ver> in branch night-watch/<pkg>-<ver>,
# run the test suite, report pass/fail.
```

## What Tirion built (build log, 2026-12-20)

- `README.md`, `omega-agent.md`, `scripts/*`, `.gitignore` — this repository.
- Dry-run upgrade (see `docs/dry-run-20261220.md`): scanned
  `context-receipt`, upgraded the chosen candidate in a branch, ran
  `node --test`, recorded the gate outcome.
