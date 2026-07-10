# Long-Running Second-Stage GPT-5.5 Bug-Hunt Plan

## Summary

Run a long-lived post-seal GPT-5.5 bug hunt using cron automation and a managed backlog instead of a short fixed queue. The phase starts with residual stress testing of H6 fee/reward arithmetic and H8 relative-offset overflow, then expands into parser, database, cache, hard-fork, hash-boundary, and cross-surface campaigns. The sealed blind findings remain immutable; this phase may use post-seal prior artifacts, deterministic local models, isolated harnesses, and tightly bounded local build work, but must never touch mainnet, testnet, or stagenet.

The goal is to keep cron supplied with bounded, reviewable, non-duplicate work for at least 24 hours of unattended 10-minute fires, with enough margin for short batches, while preserving one-task-per-fire discipline and immediate escalation on any credible consensus inflation or de-facto double-spend candidate. A mandatory operator checkpoint happens after 24 hours or 144 cron fires, whichever comes first.

## Key Changes

- Add a second-stage work system:
  - `gpt-5.5-retest/second-stage/backlog.jsonl`
  - `gpt-5.5-retest/second-stage/backlog.schema.json`
  - `gpt-5.5-retest/second-stage/results/`
  - `gpt-5.5-retest/second-stage/campaigns.md`
  - `gpt-5.5-retest/second-stage/summary.md`
  - `gpt-5.5-retest/second-stage/failures.md`
  - `gpt-5.5-retest/PROMPTS/06-second-stage-experimental-hunt.md`
  - `gpt-5.5-retest/PROMPTS/06A-second-stage-queue-steward.md`
- Update `gpt-5.5-retest/.gitignore` for runtime-only state:
  - ignore `STOP`;
  - ignore `STOP.reason.md`;
  - ignore `second-stage/runner-state.env`;
  - keep `backlog.jsonl`, `summary.md`, and `failures.md` tracked.
- Treat `gpt-5.5-retest/second-stage/backlog.jsonl` as the single source of truth for work selection. `NEXT.md` records phase, health, and a pointer to the selected backlog item, but does not maintain an independent queue.
- Update `loop-prompt.txt` so a valid queue item includes either:
  - one second-stage experimental/audit/model/build batch; or
  - one queue-steward batch.
  - Replace the existing pre-seal forbidden-file paragraph with the post-seal read contract below; do not leave contradictory instructions that forbid `audit/**`, `ideas/**`, `LOG.md`, `FINDINGS.md`, or second-stage artifacts during this phase.
- Re-enable cron with the previous tagged line:
  - `*/10 * * * * $REPO/gpt-5.5-retest/run-cycle.sh # GPT55_MONERO_RETEST`
- Update `run-cycle.sh` before re-enabling cron:
  - exit immediately if `gpt-5.5-retest/STOP` exists;
  - assert `source/monero-clean` is at `101e607139dd26e1b58006ac1d4b9c86b8c7c418` with an empty `git status --porcelain`;
  - maintain a wrapper-owned state file, for example `gpt-5.5-retest/second-stage/runner-state.env`, with first-launch timestamp, successful Codex launch count, and consecutive closed-failure count;
  - define the 144-fire cap as 144 Codex launches, not cron invocations, flock skips, or STOP-guard exits;
  - create `gpt-5.5-retest/STOP` from the wrapper itself once 24 hours have elapsed or 144 Codex launches have occurred, independent of steward cadence, and exit before launching Codex on the cap-reached fire;
  - write `gpt-5.5-retest/STOP.reason.md` whenever it creates `STOP`, including reason, timestamp, fire count, consecutive failure count, latest log path, and next operator action;
  - run `codex exec` without a per-fire wall-clock timeout; the non-blocking `flock` is the concurrency guard, so if a previous task is still running, later cron fires log a skip and exit;
  - check disk before launching Codex and create `STOP` if free space is below 10 GB or second-stage generated artifacts exceed the 20 GB soft budget without operator approval;
  - log stop-sentinel, source-preflight, cap-reached, disk-budget, and child-process failures as closed failures rather than leaving silent skips;
  - create `gpt-5.5-retest/STOP` after 3 consecutive closed failures from source-preflight failure, disk-budget failure, or child-process failure;
  - reset `consecutive_closed_failures=0` after any successful Codex-executed batch and after clean STOP-guard exits; increment it only for source-preflight, disk-budget, and child-process failures;
  - run `validate-backlog.sh` after Codex exits and create `STOP` if the post-fire `backlog.jsonl` state is invalid.
- Do not re-enable cron until the second-stage files exist, `NEXT.md` points at a concrete backlog item, and `backlog.jsonl` contains at least 215 incomplete experimental items plus scheduled steward items.

STOP lifecycle:

- `gpt-5.5-retest/STOP` is operator-owned once created; unattended cycles must not delete it.
- The operator may remove `STOP` only after reading `NEXT.md`, `second-stage/summary.md`, `STOP.reason.md`, and the latest cron log, then explicitly deciding to resume.
- When resuming after `STOP`, reset or intentionally preserve `runner-state.env` according to the reason for stopping:
  - preserve candidate-bug stops until disclosure triage completes;
  - reset cap/failure counters only after operator review or environment repair.

## Backlog And Campaign Model

Use campaigns with budgets instead of a one-shot S1-S10 queue. Each backlog item must have an ID, campaign, priority, question, source anchors or discovery target, allowed artifact type, stop condition, and expected output file.

Initial campaigns:

- Campaign A, Residual Stress, 30 batches:
  - H6 fee/reward arithmetic models, H8 offset overflow models, duplicate-ring reachability, cache interactions, and explicit fail-closed boundary cases.
- Campaign B, Parser And Canonicality, 40 batches:
  - Transaction/RCT parse variants, full/pruned/base hash boundaries, EOF/canonical serialization, proof-container shape, and object reconstruction mismatches.
- Campaign C, DB/Reorg/Persistence, 30 batches:
  - LMDB batch rollback, duplicate key images, output insertion/readback, detach/reorg behavior, spent-key state, and partial-write failure paths.
- Campaign D, Mempool/Block/Cache, 30 batches:
  - Mempool-vs-block validation differences, non-input-consensus cache, input-verification IDs, kept-by-block behavior, hard-fork cache invalidation, and pool supplement completion.
- Campaign E, Version/Hard-Fork/Legacy Routing, 25 batches:
  - Version and RCT type matrices across boundary hard forks, grandfathered txids, legacy v1 paths, miner tx gates, unlock/maturity routing, and current HF16 restrictions.
- Campaign F, Cross-Surface Interaction Hunts, 30 batches:
  - Pairwise interactions such as cache plus pruned tx, offset wrap plus output storage, fee accounting plus fast-check, reorg plus verification cache, and parser ambiguity plus DB persistence.
- Campaign G, Build/Test Harness Attempts, 30 batches:
  - Build feasibility, targeted unit-style harnesses, deterministic model-to-source checks, and regression tests that would accompany any hardening patch. Full Monero builds must use a persistent isolated build directory and must be decomposed into bounded setup/check/resume tasks; a batch may run longer than one cron interval, and later fires must skip while the lock is held.
- Campaign H, Synthesis And Stewardship, 1 steward batch every 8 experimental batches:
  - Promote follow-ups, add new backlog items from uncovered matrix cells, retire duplicates, update summaries, and decide whether to continue, narrow, or stop.

The initial backlog should seed at least 215 concrete experimental items across Campaigns A-G plus scheduled steward entries. At 10-minute cron cadence, 24 hours can produce up to 144 fires; 215 experimental items plus roughly 27 steward items gives enough margin for a full day even if many batches complete quickly. Queue-steward batches may add more items, but each new item must be bounded enough for one cron fire and must pass deduplication against sealed H1-H8 results, replay R1-R8 results, and existing second-stage results.

Backlog item schema:

- `ID`: stable item ID, for example `A001` or `F017`.
- `Status`: `open`, `in_progress`, `completed`, `blocked`, or `superseded`.
- `Campaign`: one of A-G for experiments, H for stewardship.
- `Priority`: `P1`, `P2`, or `P3`.
- `Question`: one precise bug-hunt question for this batch.
- `Anchors`: source files, prior result IDs, or discovery target.
- `Allowed work`: `source-review`, `deterministic-model`, `bounded-local-build`, `unit-harness`, or `synthesis`.
- `Stop condition`: the condition that ends the batch in one cron fire.
- `Time budget`: a soft planning estimate, not a wrapper kill timer. Prefer bounded work sized for one cron interval when practical, but allow longer parser/build/model batches to finish while later cron fires skip on the lock.
- `Expected output`: exact result-note path under `second-stage/results/`.

Backlog format decision:

- Use JSONL, not YAML, for the executable backlog.
- Each line in `backlog.jsonl` is one JSON object matching `backlog.schema.json`.
- JSONL is chosen because cron can append follow-ups safely, validators can process it line-by-line with `jq`, and a malformed item can be isolated without corrupting the whole backlog.
- `campaigns.md` and `summary.md` remain human-readable Markdown; `backlog.jsonl` is the machine-readable queue.

Campaign budgets alone are not executable work. Setup must materialize the full initial backlog as concrete schema-compliant JSONL items before cron is turned on.

Setup validation:

- Add `gpt-5.5-retest/second-stage/validate-backlog.sh`.
- Run it before enabling cron and after every steward batch.
- The validator must fail if:
  - fewer than 215 `open` experimental items exist at setup;
  - any line is invalid JSON or fails `backlog.schema.json`;
  - required fields are missing or have unsupported values;
  - item IDs or expected output paths are duplicated;
  - a result output path already exists for an `open` item;
  - steward entries are not real backlog rows scheduled after every 8 experimental items;
  - the first selected item is not a Campaign A residual-stress item;
  - seeded items duplicate sealed H1-H8, replay R1-R8, or existing second-stage result questions/anchors.

Work selection is priority-then-order:

- choose the first `open` scheduled steward item if its cadence is due;
- otherwise choose the highest-priority `open` experimental item, preserving backlog order within the same priority;
- before starting work, reset stale `in_progress` items older than 30 minutes to `open` with a stale-run note unless their result file proves completion.

Post-seal read contract:

- second-stage batches may read sealed blind outputs, replay outputs, prior `audit/**`, `ideas/**`, `FINDINGS.md`, `LOG.md`, and other post-seal comparison artifacts when relevant to their backlog item;
- second-stage batches must not rewrite sealed blind findings or claim independent rediscovery;
- second-stage batches must continue using only the clean pinned source checkout for source truth, not the dirty `../monero` checkout.

## Batch Execution Rules

- Each cron fire performs exactly one incomplete backlog item or one scheduled steward item.
- Each batch writes one result note under `gpt-5.5-retest/second-stage/results/`.
- Each result note must include:
  - batch ID and campaign;
  - exact question tested;
  - source commit and cleanliness check;
  - files inspected;
  - commands run, if any;
  - artifacts produced;
  - result classification;
  - follow-up items proposed, if any;
  - candidate-bug status.
- Result classifications:
  - `killed`: tested concern is fail-closed or unreachable.
  - `refined`: prior wording or risk model changed, but no candidate bug.
  - `needs-follow-up`: bounded follow-up is justified.
  - `blocked-build`: local build or harness failed for environmental reasons.
  - `candidate-bug`: credible reachable consensus inflation or de-facto double-spend candidate; stop normal work.
  - `out-of-scope`: not relevant to the defined consensus objective.
  - `duplicate`: already covered by an existing result.
- Each completed batch updates `backlog.jsonl`, `summary.md`, and `NEXT.md`.
- All mutations to `backlog.jsonl`, `NEXT.md`, and other queue-state files must be atomic: write a temp file in the same directory, validate it where applicable, then rename over the old file.
- If a credible `candidate-bug` appears, the batch must create `gpt-5.5-retest/STOP` before exiting so future cron fires stop at the wrapper guard.

## Experiment And Artifact Policy

- All experiments are local-only. No mainnet, testnet, stagenet, public seed nodes, wallets, mining, or network sync.
- Builds are allowed only in isolated build/artifact directories under `gpt-5.5-retest/artifacts/` or another clearly generated path. Do not modify the dirty `../monero` checkout or the clean source checkout.
- Campaign G build work must begin with build-environment discovery and persistent compile-cache setup items before any compilation item is allowed. Full build or test tasks must be split into bounded resumeable items and may span multiple cron intervals while the lock prevents overlap.
- The clean source checkout at `gpt-5.5-retest/source/monero-clean` must remain at `101e607139dd26e1b58006ac1d4b9c86b8c7c418` with a clean working tree.
- Generated models, scripts, harnesses, fixtures, and results must live under:
  - `gpt-5.5-retest/artifacts/experiments/`
  - `gpt-5.5-retest/artifacts/fixtures/`
  - `gpt-5.5-retest/artifacts/results/`
- Do not publish exploit-capable artifacts or instructions.
- If a credible candidate appears, stop the current batch, update `NEXT.md` and `blind/LOG.md`, write the minimum private evidence needed for triage, and follow `DISCLOSURE.md`.
- Enforce disk discipline:
  - keep second-stage generated artifacts under a 20 GB soft budget unless the operator approves more;
  - wrapper preflight must stop before Codex launch if available disk falls below 10 GB;
  - wrapper preflight must stop before Codex launch if generated second-stage artifacts exceed 20 GB and no operator-approved override file exists;
  - keep each result note concise and link to large generated artifacts instead of embedding them;
  - rotate or compress old `cron-logs` once the second-stage summary captures their relevant state.

## Queue Steward Behavior

Queue-steward batches prevent the cron from exhausting the backlog prematurely.

Every 8 experimental batches, the steward must:

- summarize completed results since the prior steward run;
- mark stale, duplicate, or low-value backlog items;
- promote `needs-follow-up` results into concrete new backlog items;
- generate new disagreement-pair tasks from uncovered campaign matrices;
- ensure at least 50 incomplete backlog items remain unless the phase is intentionally winding down;
- if fewer than 50 incomplete items remain and the phase is not intentionally winding down, generate enough new bounded items to restore at least 80 incomplete items;
- deduplicate new items against sealed H1-H8, replay R1-R8, and second-stage results before adding them;
- update `second-stage/summary.md` with campaign progress, residual risks, and candidate-bug status;
- run `validate-backlog.sh` and fix or record any validation failures before selecting the next item;
- update `NEXT.md` with the next cursor.

The wrapper must force `operator review needed` by creating `STOP` after 24 hours or 144 cron fires even if backlog remains. The steward should also notice and record that checkpoint when it next runs, but the hard cap does not depend on steward cadence. Before that checkpoint, the steward may recommend stopping only when:

- all campaign budgets are exhausted or intentionally closed;
- no `needs-follow-up` items remain;
- no uncovered high-value matrix cells remain;
- all residual risks are either killed, refined into hardening-only notes, or explicitly out of scope.

## Acceptance Criteria

- Setup acceptance:
  - `backlog.jsonl` is the work-selection source of truth, and `NEXT.md`, `loop-prompt.txt`, and the second-stage prompts all point to that rule.
  - `loop-prompt.txt` no longer contains active pre-seal forbidden-file instructions that conflict with the second-stage post-seal read contract.
  - The first incomplete backlog item is Campaign A residual stress.
  - `backlog.jsonl` contains at least 215 concrete incomplete experimental items plus scheduled steward items, not just campaign budget descriptions.
  - `validate-backlog.sh` passes.
  - `run-cycle.sh` has stop-sentinel, `STOP.reason.md`, source-preflight, runner-state, launch-count cap-stop, disk-budget-stop, consecutive-failure-stop/reset, non-overlap lock-skip behavior, post-fire backlog validation, and failure-logging guards.
  - `gpt-5.5-retest/.gitignore` ignores `STOP`, `STOP.reason.md`, and `second-stage/runner-state.env`.
  - Cron is installed with the `GPT55_MONERO_RETEST` tag.
- Per-cycle acceptance:
  - normal Codex-executed fires complete or block exactly one batch;
  - normal Codex-executed fires write exactly one result note and advance queue state once;
  - wrapper-aborted fires, including STOP guard, source-preflight failure, cap-reached, disk-budget failure, post-fire validation failure, or child-process failure, are exempt from writing a result note but must write a cron log entry, append `second-stage/failures.md`, and update runner-state/failure counters;
  - the clean checkout remains clean and pinned;
  - no live-network action occurs.
- Long-run acceptance:
  - cron can run through at least 24 hours of 10-minute fires without exhausting work, assuming no candidate-bug stop and no operator stop;
  - the initial backlog contains at least 215 experimental items plus steward batches;
  - steward batches maintain at least 50 future incomplete items until the phase is near completion;
  - cron cannot continue silently after a candidate-bug stop, source-preflight failure, cap reached, disk-budget failure, stale lock, or repeated child-process failure;
  - the 24h/144-Codex-launch checkpoint is enforced by `run-cycle.sh`, not only by steward batches;
  - final state is one of `closed clean-negative`, `hardening recommended`, `candidate bug escalation`, or `operator review needed`.

## Assumptions

- The primary goal is a deeper bug hunt, not report packaging.
- Local builds/tests are allowed when they are isolated, bounded, and useful.
- Cron should run unattended for an extended period before human review.
- The sealed blind phase and its findings are not rewritten by second-stage work.
- Post-seal prior artifacts may be used to seed, compare, and refine second-stage tasks.

## Third-Stage Checkpoint Update

After the 24-hour checkpoint, stop optimizing for unattended queue depth.

- Snapshot the old backlog before pruning: `gpt-5.5-retest/second-stage/backlog-pre-third-stage-20260618.jsonl`.
- Add `gpt-5.5-retest/second-stage/third-stage-checkpoint.md` as the summary of what the first 24-hour run taught us.
- Disable the artificial 215-open-experiment floor after the checkpoint.
- Mark low-value P3 duplicate/regression repeats as `superseded` instead of spending cron cycles on them.
- Add a small focused third-stage queue, currently `G151` through `G166`, for checkpoint synthesis, refined-edge models, hardening/regression sketches, and final close/continue/report recommendations.
- Do not add tail-refill rows merely to keep cron busy.
- Prefer operator review after the focused third-stage rows over another broad unattended refill cycle.
