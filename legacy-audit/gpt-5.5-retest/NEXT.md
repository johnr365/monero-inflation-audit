# NEXT - GPT-5.5 Second-Stage Bug Hunt

## Status

- Phase: third-stage compile-backed hardening follow-up complete.
- Health: focused third-stage follow-up completed clean-negative with no known candidate bug; G159 build-environment blocker has been remediated to configure-ready, G167 compiled a bounded non-network test target, G168 produced a dry-apply-checked parser regression patch artifact, G169 classified the parser target run attempt as needs-fixture-adjustment, G170 produced a dry-apply-checked relative-offset wrap regression patch artifact, G171 produced a dry-apply-checked checked relative-offset hardening patch artifact plus compatibility notes, G172 compile-checked that patch against the bounded `cryptonote_core` library target in an isolated artifact worktree, and G173 closed the compile-backed follow-up with a stop/operator-review decision.
- Cursor: focused queue exhausted; no due steward and no open Campaign A-G row remain.
- Current selected item: none.
- Current selected prompt: none.
- Blind seal: sealed on 2026-06-15T22:10:39Z.
- Prior retest state: H1-H8 killed; replay R1-R8 completed; no candidate bug found.

## Configured Source Checkout

- Path: `gpt-5.5-retest/source/monero-clean`
- Required commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Required state: clean working tree.
- Current state: verified clean at required commit during G173 on 2026-06-19T16:21:40Z.
- Note: do not clean, revert, delete, or move the existing `../monero` checkout without explicit user approval.

## Startup Reads

Read in this order:

1. `gpt-5.5-retest/NEXT.md`
2. `gpt-5.5-retest/second-stage/campaigns.md`
3. `gpt-5.5-retest/second-stage/summary.md`
4. `gpt-5.5-retest/CLEANROOM-RULES.md`
5. `gpt-5.5-retest/SCOPE.md`
6. `gpt-5.5-retest/refs/allowed-inputs.md`
7. `DISCLOSURE.md`

This is post-seal work. Second-stage batches may read sealed blind outputs, replay outputs, root `audit/**`, root `ideas/**`, `FINDINGS.md`, `LOG.md`, and other post-seal comparison artifacts when relevant to their backlog item. They must not rewrite sealed blind findings or claim independent rediscovery.

## Hard Stops

- `gpt-5.5-retest/STOP` exists.
- Configured source checkout missing, dirty, or at the wrong commit.
- Any credible consensus inflation or de-facto double-spend candidate.
- Any action that would touch mainnet, testnet, stagenet, public seed nodes, wallets, mining, or network sync.
- Any request to publish, disclose, or share exploit-capable artifacts.
- Runner checkpoint cap reached: before third-stage, 24 hours since first Codex launch or 144 Codex launches; during third-stage, 24 hours since first third-stage Codex launch or 144 third-stage Codex launches. A running task is not killed by this cap; later cron fires skip on the lock until it finishes.
- No executable backlog item: no due steward and no open Campaign A-G row.
- Disk guard tripped: less than 10 GB free or generated artifacts over the 20 GB soft budget without operator-approved override.

## Queue Source Of Truth

`gpt-5.5-retest/second-stage/backlog.jsonl` is the executable queue. `NEXT.md` records phase, health, and the current pointer only; it does not maintain a separate queue.

Current queue:

- 0 open Campaign A-G compile-backed hardening follow-up items.
- 0 blocked Campaign G items; `G159` was remediated to configure-ready on 2026-06-19.
- 0 open scheduled Campaign H steward items; `H016` completed and unreachable future stewards `H017-H026` remain superseded because the focused queue can reach at most 135 completed experimental rows without adding tail refill.
- Validator: `gpt-5.5-retest/second-stage/validate-backlog.sh`.
- Checkpoint: `gpt-5.5-retest/second-stage/third-stage-checkpoint.md`.
- Stop marker: `gpt-5.5-retest/STOP` created after G173 because the focused queue is exhausted.
- Pre-prune snapshot: `gpt-5.5-retest/second-stage/backlog-pre-third-stage-20260618.jsonl`.

Selection rule:

- Choose the first open scheduled steward item if its cadence is due.
- Otherwise choose the highest-priority open experimental item, preserving backlog order within the same priority.
- Before starting work, reset stale `in_progress` items older than 30 minutes to `open` with a stale-run note unless their result file proves completion.

## Current Item

None. G173 completed on 2026-06-19 and recommended stopping the focused unattended queue rather than adding another row. Operator review may package the existing hardening artifacts as a clean-negative memo.

## Last Completed Item

- `G173`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G173.md`. Result classification: refined. Candidate-bug status: none.
- `G172`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G172.md`. Result classification: refined. Candidate-bug status: none.
- `G171`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G171.md`. Result classification: refined. Candidate-bug status: none.
- `G170`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G170.md`. Result classification: refined. Candidate-bug status: none.
- `G169`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G169.md`. Result classification: refined/needs-fixture-adjustment. Candidate-bug status: none.
- `G168`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G168.md`. Result classification: refined. Candidate-bug status: none.
- `G167`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G167.md`. Result classification: refined. Candidate-bug status: none.
- `G166`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G166.md`. Result classification: refined. Candidate-bug status: none.
- `G165`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G165.md`. Result classification: refined. Candidate-bug status: none.
- `G164`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G164.md`. Result classification: refined. Candidate-bug status: none.
- `G163`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G163.md`. Result classification: refined. Candidate-bug status: none.
- `G162`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G162.md`. Result classification: refined. Candidate-bug status: none.
- `G161`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G161.md`. Result classification: refined. Candidate-bug status: none.
- `G159`: remediated on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G159.md`. Result classification: remediated-configure-ready. Candidate-bug status: none.
- `G160`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/G160.md`. Result classification: refined. Candidate-bug status: none.
- `H016`: completed on 2026-06-19. Result note: `gpt-5.5-retest/second-stage/results/H016.md`. Result classification: duplicate. Candidate-bug status: none.
- Queue maintenance: G173 added no tail-refill rows and no targeted follow-up row. No scheduled steward rows remain open and no Campaign A-G rows remain open; STOP was created for focused queue exhaustion.

## Completion Rules

- A normal Codex-executed fire completes or blocks exactly one backlog item.
- A normal Codex-executed fire writes exactly one result note.
- Each result note includes batch ID, campaign, question, source commit, cleanliness check, files inspected, commands run, artifacts produced, result classification, follow-ups, and candidate-bug status.
- Each completed batch atomically updates `backlog.jsonl`, `second-stage/summary.md`, and `NEXT.md`, then runs `second-stage/validate-backlog.sh`.
- Wrapper-aborted fires write to `second-stage/failures.md` instead of producing a result note.

## Last Setup Step

- Second-stage backlog created and validated on 2026-06-16.
- `loop-prompt.txt` updated for the post-seal read contract.
- Runner guards prepared for STOP, source preflight, disk budget, launch cap, closed-failure stop, non-overlap lock skips, and post-fire backlog validation.
