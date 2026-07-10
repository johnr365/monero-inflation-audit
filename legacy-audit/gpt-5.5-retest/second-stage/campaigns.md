# Second-Stage Campaigns

This phase is a post-seal, local-only bug hunt. It may read sealed blind outputs, replay outputs, prior audit notes, ideas, `FINDINGS.md`, and `LOG.md` when relevant, but it must not rewrite sealed blind findings or claim independent rediscovery.

The executable queue is `backlog.jsonl`. Campaign budgets describe coverage intent only; they are not work items by themselves.

## Third-Stage Checkpoint Mode

After the 24-hour operator checkpoint, the project is no longer optimizing for queue depth. The checkpoint file is `gpt-5.5-retest/second-stage/third-stage-checkpoint.md`.

Third-stage cron work must be higher signal than the initial unattended sweep:

- no artificial 215-open-experiment floor;
- no tail-refill rows added only to keep cron busy;
- low-value duplicate/regression repeats should be marked `superseded`;
- new rows should add a validation entry point, state transition, disagreement pair, model/harness artifact, hardening recommendation, or final evidence package;
- after the focused third-stage rows complete, prefer operator review over automatic refill.

## Campaigns

- A, Residual Stress: 30 seeded batches for H6 fee/reward arithmetic, H8 relative offsets, duplicate-ring reachability, cache interactions, and fail-closed boundary cases.
- B, Parser And Canonicality: 40 seeded batches for transaction/RCT parse variants, pruned and base hash boundaries, EOF/canonical serialization, proof-container shape, and reconstruction mismatches.
- C, DB/Reorg/Persistence: 30 seeded batches for LMDB rollback, duplicate key images, output insertion/readback, detach/reorg behavior, spent-key state, and partial-write failure paths.
- D, Mempool/Block/Cache: 30 seeded batches for pool-vs-block validation differences, non-input-consensus cache, input-verification IDs, kept-by-block behavior, hard-fork cache invalidation, and supplement completion.
- E, Version/Hard-Fork/Legacy Routing: 25 seeded batches for version and RCT type matrices, grandfathered txids, legacy paths, miner tx gates, unlock/maturity routing, and HF16 restrictions.
- F, Cross-Surface Interaction Hunts: 30 seeded batches for pairwise interactions across cache, pruned tx, offset wrap, output storage, fee accounting, reorg, parser ambiguity, and persistence.
- G, Build/Test Harness Attempts: 30 seeded batches for bounded local build discovery, isolated cache setup, deterministic models, and unit-style harnesses.
- H, Synthesis And Stewardship: one scheduled steward row after every 8 experimental rows.

## Rules

- Use only `gpt-5.5-retest/source/monero-clean` at commit `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
- Never use live mainnet, testnet, stagenet, wallets, mining, public seed nodes, or network sync.
- Write one result note per normal batch under `second-stage/results/`.
- Stop immediately on a credible consensus inflation or de-facto double-spend candidate by creating `gpt-5.5-retest/STOP`.
- Keep generated artifacts under `gpt-5.5-retest/artifacts/` and avoid exploit-capable public artifacts.
