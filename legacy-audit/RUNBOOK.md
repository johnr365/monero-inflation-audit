# RUNBOOK.md - how the unattended research loop is operated

> This is the **original Claude Code operating path**; it remains valid for
> continuing the original Opus/Sonnet run. **Non-Claude operators should start from
> [`../PORTING.md`](../PORTING.md) instead** — it restates this loop in
> runtime-neutral terms (Claude→Codex substitution table, verify/expand modes).
> Do not run the Claude-only mechanics below (`/loop`, session cron,
> `Agent`/`model:"sonnet"`, `CronList`/`CronDelete`) under a non-Claude runtime.

Operator-facing (human + future model). The loop's per-cycle behaviour lives in
`loop-prompt.txt`; this file is the surrounding operating model and caveats. Captured
2026-06-06 so it survives a context `/clear`.

**Per-cycle resume state lives in `STATE.md`** (the capsule: STATE.md + `tail -n 120 LOG.md` +
`audit/invariant-map.md`); methodology in `PLAN.md` (cold reference). This RUNBOOK is launch
mechanics + caveats only - it deliberately no longer duplicates the queue / phase / cursor.

## Current setup

- **Driver:** a session-only cron firing the prompt in `loop-prompt.txt` every 15 minutes.
  Re-created each launch; job IDs are ephemeral (do not rely on them).
- **Model:** main loop on Opus 4.8 (1M); mechanical recon delegated to Sonnet subagents.
- **Pinned monero commit:** `101e607139dd26e1b58006ac1d4b9c86b8c7c418` (`v0.18.0.0-1809`), detached HEAD in `monero/`.

## Launch / relaunch

1. `pbcopy < loop-prompt.txt` (or open it and copy), then paste into Claude Code and submit.
2. The `/loop <interval> …` skill (the interval token is set in `loop-prompt.txt`, currently `20m`) creates
   the cron and runs the first cycle immediately (which rebuilds state from STATE.md and continues). Any
   interval <60m, so it does NOT prompt for cloud-vs-session.

## Critical caveats (read before clearing or closing)

- **Session-only cron = fragile.** It lives in the Claude session's memory. **Exiting Claude kills it**,
  and a `/clear` very likely kills it too. After either, you MUST relaunch (step above) or the loop stops.
- **Keep the session alive overnight.** No exit. That's the price of session-only.
- **Duplicate-cron check after `/clear`.** If a prior in-memory job somehow survived the clear, relaunching
  makes a second one (double firing). After relaunch, if unsure, ask Claude to `CronList` and `CronDelete`
  any duplicate.
- **Cloud `/schedule` is NOT usable here.** This work reads/writes the local Dropbox workspace and the local
  `monero/` clone; a cloud agent can't reach them. Stay session-local.
- **The loop never asks.** AskUserQuestion/ExitPlanMode are banned in the prompt; anything needing a human is
  written to `BLOCKERS.md` and skipped. **Review `BLOCKERS.md` FIRST each morning**, before `LOG.md`.

## Morning review checklist

1. `BLOCKERS.md` - anything needing you?
2. `STATE.md` - current CURSOR / QUEUE / OPEN BLOCKERS (the live capsule).
3. `LOG.md` - skim cycle entries since checkpoint; note closes / new hypotheses / repriorities.
4. `git log --oneline` - one commit per cycle expected.
5. Confirm the loop is still firing (recent commits); relaunch if the session/cron died.
