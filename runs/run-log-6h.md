# Night Shift — 6-hour unattended run log (verbatim from the driver log)

Source: `/home/dev/night-shift/state/driver-20261222-0133.log` on live-1
(also verified by the independent finish-check
`~/workspace/goals/make-fun-bounty-hunts/hidden_files/night-shift/finish-check-20261222-1545.md`).
Run: 2026-12-22 01:33:16Z → 07:33:16Z (09:33:16 → 15:33:16 CST), 21600 s, 12 rounds, 30-min cadence.
Machine: live-1 (1 vCPU / 4 GB). Tirion 0.5.0.983, Omega 1.8.2, Gemini free tier (gemini-3.5-flash-lite), $0.

```
2026-12-22T01:33:16Z driver start (repo /home/dev/night-shift, total 21600s, round cadence 1800s)
2026-12-22T01:33:16Z round 1 attempt 1: launching omega
2026-12-22T01:44:34Z round 1 attempt 1: completed clean
2026-12-22T02:03:16Z round 2 attempt 1: launching omega
2026-12-22T02:04:32Z round 2 attempt 1: completed clean
2026-12-22T02:33:16Z round 3 attempt 1: launching omega
2026-12-22T02:34:34Z round 3 attempt 1: completed clean
2026-12-22T03:03:16Z round 4 attempt 1: launching omega
2026-12-22T03:05:17Z round 4 attempt 1: completed clean
2026-12-22T03:33:16Z round 5 attempt 1: launching omega
2026-12-22T03:33:48Z round 5 attempt 1: completed clean
2026-12-22T04:03:16Z round 6 attempt 1: launching omega
2026-12-22T04:03:48Z round 6 attempt 1: completed clean
2026-12-22T04:33:16Z round 7 attempt 1: launching omega
2026-12-22T04:34:02Z round 7 attempt 1: completed clean
2026-12-22T05:03:16Z round 8 attempt 1: launching omega
2026-12-22T05:03:49Z round 8 attempt 1: completed clean
2026-12-22T05:33:16Z round 9 attempt 1: launching omega
2026-12-22T05:35:17Z round 9 attempt 1: completed clean
2026-12-22T06:03:16Z round 10 attempt 1: launching omega
2026-12-22T06:03:48Z round 10 attempt 1: died on 429/quota - backing off 60s
2026-12-22T06:04:48Z round 10 attempt 2: launching omega
2026-12-22T06:05:19Z round 10 attempt 2: completed clean
2026-12-22T06:33:16Z round 11 attempt 1: launching omega
2026-12-22T06:35:17Z round 11 attempt 1: completed clean
2026-12-22T07:03:16Z round 12 attempt 1: launching omega
2026-12-22T07:03:33Z round 12 attempt 1: completed clean
2026-12-22T07:33:16Z driver done (6h complete, 12 rounds)
```

## Honest count: 11 of 12 rounds truly completed

Round 12's driver line says "completed clean" (17 s), but its own log
`state/nightly-20261222-0703.log` holds only a failure line — no completion
record, no checkpoint, no watcher entry:

```
omega-agents: failed (Model provider google:gemini-3.5-flash-lite stream ended before a finish_reason or [DONE] (chat.completions): the answer is incomplete.)
omega-agents: session a9e41a33-0a51-4eb4-889d-5ffa8f8f31f3 persisted (revision 5, 6 messages, 0 restored, idle)
```

The checkpoint file stopped at round 11 (last write 06:34:39Z). The other 11
rounds each have `omega-agents: completed` in their logs (round 10 on attempt 2
after a 429 self-recovery). Round 12 failed on a stream truncation, not on a
rate limit, and was not retried because the driver had hit its 6-hour limit.

## Rate limits during the run: 2, both self-recovered, 0 rounds lost

1. 01:34–01:35Z: transient limit inside the minimatch 11.0.21 delegate,
   self-recovered in 14 s, delegate exit 0.
2. Round 10 attempt 1 (06:03:48Z): died on 429, 60 s backoff, attempt 2
   completed clean (06:05:19Z).

## Delegates (Tirion)

2/2 exit 0, both in round 1 via the bridge: minimatch 11.0.20 (01:34:32Z) and
minimatch 11.0.21 (01:35:15Z). Result: upgrade commit `c9cd479` on local-only
branch `night-watch/minimatch-11.0.21` (live-1 local, unpushed — the live-1
clone has no remote configured). Later rounds made no new delegates: the other
12 outdated packages were all major-version jumps, held for human review per
the rules. The test scan after the run already found minimatch 11.0.22 — the
watch is live.

## Checkpoint (end of run)

```json
{"step": 6, "done": ["scan", "triage", "delegate", "gate", "report", "checkpoint"], "next": "done"}
```

## Pull-the-plug test (2026-12-23, isolated copy — NOT the original run)

- Resume verified: a round in the copy resumed from its delegate checkpoint
  and completed delegate → gate → report in 30 s (09:41:36 CST).
- Live kill test attempted, NOT passed: round 2's omega died on Gemini 429
  (15 req/min free tier) 19 s before the scheduled kill; the restart then
  died on 429 three times and stopped. The kill itself landed during the
  60 s backoff, not mid-loop. Restart is proven at checkpoint level only.
- Original repo untouched throughout (checkpoint md5 unchanged).
