# Third-Stage Checkpoint

Checkpoint time: 2026-06-18.

## Current State

- The second-stage unattended run reached the 24-hour operator checkpoint cleanly.
- No credible consensus inflation or de-facto double-spend candidate is known.
- Completed rows at checkpoint: 133.
- Blocked rows at checkpoint: 0.
- Result mix at checkpoint: 43 killed, 4 refined, 72 duplicate/regression, 14 steward/synthesis.
- Executable backlog before pruning is snapshotted at `gpt-5.5-retest/second-stage/backlog-pre-third-stage-20260618.jsonl`.

## High-Confidence Negative Areas

- H6 fee/reward arithmetic: fee/reward wrap and cumulative-weight reward modeling have not produced accepted overpay. Miner-output prevalidation, validator-time reward recomputation, and generated-coin accounting remain fail-closed for the tested cases.
- H8 relative offsets: unchecked cumulative offset wrap can produce duplicate existing absolute ring members, but exact DB lookup, proof verification, cache binding, scan-table reconstruction, and key-image checks still prevent inflation or de-facto double spend in the tested paths.
- Parser/canonicality: full transaction parsing, EOF enforcement, noncanonical varints, pruned/base/full txid boundaries, RCT vector counts, proof-container shapes, and reconstruction/import paths have repeatedly failed closed.
- DB/reorg/persistence: LMDB batch abort, duplicate key-image insertion, output insert/readback, pop-block cleanup, migration/version routing, and exception paths have not shown durable partial consensus state.
- Mempool/block/cache: final block admission reruns current-chain gates, verification IDs bind full transaction hash plus dereferenced mix ring, and non-input-consensus markers are hard-fork scoped.
- Version/hard-fork/cross-surface rows completed so far have consolidated prior negatives rather than opened a new candidate path.

## Refined But Not Candidate-Bug Areas

- Relative offset accumulation should be treated as a hardening edge: wrap can happen before absolute lookup and can create duplicate existing absolute offsets.
- BP/BP+ proof-container parsing can admit over-padded capacity, but semantic count checks and verifiers reject the shape before range-proof acceptance.
- Varint/vector/offset count-domain work refined parser wording but did not produce a parser-to-consensus acceptance gap.
- Base parser no-EOF behavior is constrained to bookkeeping or pruned/base paths and has not become a full-transaction consensus acceptance path.

## What The Run Taught Us

- Broad unattended coverage was useful for confidence, but the open-experiment floor caused many tail-refill and duplicate/regression rows.
- After the first 24 hours, preserving 215 open experiments is no longer valuable. It keeps cron busy but lowers discovery yield.
- Future cron work should require a new validation entry point, state transition, disagreement pair, model artifact, harness artifact, or hardening/regression deliverable.
- Duplicate/regression rows are useful only when they consolidate evidence into a reusable artifact or close a specific report section.

## Third-Stage Operating Rules

- Do not preserve an artificial open-experiment floor.
- Do not add tail-refill rows solely to maintain queue depth.
- Mark low-value repeats as `superseded` instead of completing them one by one.
- Supersede unreachable scheduled steward rows instead of leaving permanently open rows after the focused queue can no longer make them due.
- Stop before launching Codex if no steward is due and no Campaign A-G row remains open.
- Use a separate third-stage 24-hour/144-launch operator checkpoint; this checkpoint is checked only before a new Codex launch and does not interrupt an already-running task.
- Prefer P1/P2 rows that produce one of:
  - a checkpoint synthesis;
  - a model or harness for a refined hardening edge;
  - a focused source review over an uncovered validation entry point;
  - a final clean-negative evidence package for a campaign;
  - a concrete hardening/regression-test recommendation.
- Keep local-only constraints and disclosure stops unchanged.

## Recommended Third-Stage Queue

- Finish with a smaller high-signal queue rather than resuming the old P3 repeat stream.
- Start with `G151` and proceed through the new P1/P2 rows added during this checkpoint.
- Leave superseded rows in `backlog.jsonl` for auditability.
- Keep only reachable steward rows open. `H015` and `H016` remain reachable in the focused queue; `H017-H026` are superseded unless a later operator review intentionally adds new non-tail-refill experimental work.
- After the new third-stage rows complete, prefer an operator review over automatic refill.
