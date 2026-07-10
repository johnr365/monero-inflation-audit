# Review feedback — `second-stage-plan.tmp.md` (round 3 residuals)

Prior rounds are folded in and resolved: wrapper-owned `runner-state.env` + independent 24h/144-fire
cap-STOP, STOP lifecycle + 3-strike auto-STOP, retirement of the pre-seal forbidden-file block,
abort-fire carve-out from the one-result-note rule, and `timeout -k 30 540`. The JSONL backlog +
`backlog.schema.json` + `validate-backlog.sh` are a real upgrade. The 215-item backlog is
intentional and kept. What remains is fine-grained, in priority order.

## 1. Batch time budget equals the hard kill — no room for bookkeeping (the one that matters)

`Time budget` defaults to `<= 540s` (line 82) and the wrapper kills at `timeout -k 30 540`
(line 33). A batch that uses its full logical budget races the SIGTERM at the same 540s mark — but it
still has to write its result note **and** update `backlog.jsonl`, `summary.md`, and `NEXT.md` after
the analysis finishes. If SIGTERM/SIGKILL lands mid-finalization you get a half-written result note
and a stuck `in_progress` item (the 30-min reset eventually recovers it, but the fire is wasted).

Fix: make the batch work budget strictly smaller than the wrapper cap — e.g. default `<= 450s` of
analysis, reserving ~90s for finalization before the 540s SIGTERM.

## 2. No atomicity requirement for `backlog.jsonl` mutations under SIGKILL

The `-k 30` SIGKILL can land while a batch or steward is rewriting status lines in `backlog.jsonl`,
corrupting the single source of truth. `validate-backlog.sh` catches it on the next steward run, but
selection is broken until then.

Fix: require atomic writes (write temp + `rename`) for any `backlog.jsonl` / `NEXT.md` mutation, and
have the wrapper run `validate-backlog.sh` on the post-fire state and STOP on corruption rather than
waiting for the next steward.

## 3. New operational state files aren't gitignored

`.gitignore` currently ignores only `cron-logs/` and `.cycle.lock`. The plan adds `STOP`,
`STOP.reason.md`, and `runner-state.env` — pure per-run ephemera that will otherwise dirty the
working tree and risk being committed (which would make a `STOP` "sticky" across checkouts).

Fix: add `STOP`, `STOP.reason.md`, and `runner-state.env` to `.gitignore`. Keep `backlog.jsonl`,
`failures.md`, and `summary.md` tracked — those are legitimate content.

## 4. "Fire count" isn't defined precisely, and 144-fires ≈ 24h makes the dual cap near-redundant

Line 30 counts "fire count" but doesn't say whether a wrapper-aborted or flock-skipped invocation
increments it. At a 10-min cadence with a ~9.5-min hard cap, 144 fires and 24 hours coincide, so
"whichever first" only diverges if aborted fires are counted (they would burn the count faster than
wall-clock).

Fix: count only actual Codex launches, so the 144 cap tracks work done rather than invocations. Also
state explicitly that on cap-reached the wrapper creates `STOP` **and exits without launching Codex**
this fire (line 31 implies but does not say it).

## 5. Consecutive-failure counter reset rule is unstated

The 3-strike auto-STOP (line 36) needs an explicit "reset to 0 on any successful batch" rule in
`runner-state.env`, or a single recovered transient fault could accumulate toward a STOP over hours.

## Bottom line

Nothing here is blocking — the safety architecture (independent wrapper cap, STOP lifecycle,
validator, abort carve-outs) is sound. Item 1 is the only real correctness risk (budget == kill
mark); 2 and 3 are cheap robustness; 4 and 5 are precision.
