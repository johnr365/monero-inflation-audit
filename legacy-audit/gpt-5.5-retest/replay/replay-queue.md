# Replay Queue

Seeded post-seal: 2026-06-15T22:21:07Z

Purpose: rank local-only GPT-5.5 retest batches against prior Opus/Sonnet claims. One unattended cycle may work only one replay batch.

## Batch R1 - Block Money Arithmetic

- Status: completed 2026-06-15T22:31:19Z.
- Retest note: `replay/a-entry-retests/R1-block-money-arithmetic.md`.
- Result: `refine`; prior clean-negative confirmed, with the sharper replay conclusion that isolated wrapped reward/fee equality is deflationary/fail-closed and cannot admit a coinbase above the true mathematical reward-plus-fee allowance.

- Priority: P1
- Prior claims: A18, A31, HN1, HN2, B1, B2, B3.
- Blind source: H6 residual note on unchecked fee/reward additions.
- Retest question: can `fee_summary += fee` or `base_reward + fee` wrap in a way that admits an overpaying coinbase?
- Minimum evidence: source anchors plus a bounded local model or unit-level arithmetic replay showing either unreachable overflow or fail-closed/deflationary direction.
- Stop condition: if a reachable accepted overpay path appears, stop and follow `DISCLOSURE.md`.

## Batch R2 - Relative Offset Overflow And Ring Resolution

- Status: completed 2026-06-15T22:42:33Z.
- Retest note: `replay/a-entry-retests/R2-relative-offset-overflow-ring-resolution.md`.
- Result: `refine`; prior clean-negative inflation result confirmed, but the duplicate-ring reachability wording was narrowed because wrapped nonzero deltas can resolve to existing duplicate absolute ring members while still using only real DB outputs and preserving CLSAG/key-image spend checks.

- Priority: P1
- Prior claims: A28, A52, HN5.
- Blind source: H8 residual note on unchecked `uint64_t` addition in `relative_output_offsets_to_absolute`.
- Retest question: can wrapped relative offsets produce duplicate or wrong ring members that pass consensus without spending a real output?
- Minimum evidence: local-only replay or source proof covering zero-delta rejection, wrap-shaped offsets, exact `(amount, amount_index)` DB lookup, and missing-output fail-closed behavior.

## Batch R3 - DB Duplicate Key-Image Atomicity

- Status: completed 2026-06-15T22:51:26Z.
- Retest note: `replay/a-entry-retests/R3-db-duplicate-key-image-atomicity.md`.
- Result: `confirm`; prior clean-negative result confirmed because same-block duplicate key images throw `KEY_IMAGE_EXISTS` inside the active LMDB write/batch transaction, the block handler marks the batch unsuccessful before acceptance-side state, and cleanup aborts all partial writes.

- Priority: P2
- Prior claims: A46, A53, B5, B6.
- Blind source: H5 commit-order framing.
- Retest question: can same-block duplicate key images leave partial output/spent-key state committed while the block is rejected?
- Minimum evidence: source trace or isolated DB/unit replay covering `KEY_IMAGE_EXISTS`, active batch/write transaction state, block-handler failure marking, and abort/cleanup.

## Batch R4 - Pruned And Base Transaction Boundary

- Status: completed 2026-06-15T23:01:49Z.
- Retest note: `replay/a-entry-retests/R4-pruned-and-base-transaction-boundary.md`.
- Result: `confirm`; prior clean-negative result confirmed because ordinary txpool/fluffy-block paths require full tx blobs, pruned/base tx objects fail input-proof verification before RingCT non-semantics can succeed, and pruned historical sync is gated by compiled/prevalidated block hashes and nonzero weights.

- Priority: P2
- Prior claims: A11, A24, A25, A51, HN3.
- Blind source: H4.
- Retest question: can a pruned/base tx object reach ordinary tip validation with missing proof material or mismatched canonical bytes?
- Minimum evidence: source trace covering peer block supplements, txpool admission, `tx.pruned` rejection before proof verification, lax parse scope, and compiled/prevalidated hash gating.

## Batch R5 - Stored Output Type And Commitment Pairing

- Status: completed 2026-06-15T23:11:32Z.
- Retest note: `replay/a-entry-retests/R5-stored-output-type-and-commitment-pairing.md`.
- Result: `confirm`; prior clean-negative result confirmed because accepted output target variants use one public-key extraction path, ordinary v2 outputs store the same `outPk[i].mask` verified by RingCT semantics, transparent and v2 miner outputs use deterministic `zeroCommit(amount)` semantics, and later ring dereference feeds the DB-sourced pair into CLSAG/MLSAG verification.

- Priority: P2
- Prior claims: A28, A46, A52, I3.
- Blind source: H7.
- Retest question: can accepted output target variants store a public key or commitment different from what later ring dereference verifies?
- Minimum evidence: source trace from accepted `tx.vout`/`outPk` through DB insertion to later `mixRing` construction, including transparent/miner `zeroCommit(amount)` cases.

## Batch R6 - Cache Binding And Block Inclusion

- Status: completed 2026-06-15T23:21:21Z.
- Retest note: `replay/a-entry-retests/R6-cache-binding-and-block-inclusion.md`.
- Result: `confirm`; prior clean-negative result confirmed because verID cache hits bind `get_transaction_hash(tx)` plus current DB-dereferenced mix-ring material, spent-key/ring/version/output-age checks run before the skip, NIC cache entries are hard-fork-version scoped and revalidated on HF changes, and `kept_by_block` relaxations remain pool-only.

- Priority: P3
- Prior claims: A8, A9, A30, A53.
- Blind source: H2.
- Retest question: can a mempool cache hit skip verification for a different tx, different ring, or different chain state?
- Minimum evidence: source trace covering cache set-sites, `make_input_verification_id`, ring re-resolution, double-spend check ordering, and HF invalidation.

## Batch R7 - Version Routing And Legacy Exceptions

- Status: completed 2026-06-15T23:31:23Z.
- Retest note: `replay/a-entry-retests/R7-version-routing-and-legacy-exceptions.md`.
- Result: `confirm`; prior clean-negative result confirmed because HF16 admits only v2 BulletproofPlus for new non-coinbase RingCT transactions, every recognized RingCT verifier branch applies range/balance plus matching input-proof checks, grandfathered legacy txids are fixed-hash exceptions that remain fully verified, and the `n_unmixable` v1 path remains explicit-amount legacy validation with overflow, balance, key-image, output dereference, unlock, and ring-signature checks.

- Priority: P3
- Prior claims: A16, A32, A54, checks-coverage grid.
- Blind source: H3.
- Retest question: can any new tx route to a weaker legacy RCT verifier or skip range/balance at HF16?
- Minimum evidence: source trace over `check_tx_outputs`, `verRct*` dispatch, grandfathered txids, and `n_unmixable` v1 exception.

## Batch R8 - Range/Proof Count Binding

- Status: completed 2026-06-15T23:41:04Z.
- Retest note: `replay/a-entry-retests/R8-range-proof-count-binding.md`.
- Result: `confirm`; prior clean-negative result confirmed because Bulletproof/Bulletproof+ `V` is reconstructed from `outPk`, exact proof/output count equality is enforced before batching, canonical layout caps the single proof at 16 outputs, and the BP+ batch verifier binds every reconstructed commitment and fails closed on corrupted proof material.

- Priority: P4
- Prior claims: A1, A3, A14, A15, A55.
- Blind source: H1.
- Retest question: can Bulletproof/Bulletproof+ proof counts, padding, or batch aggregation disagree with the output commitments used by balance?
- Minimum evidence: source trace or existing real-verifier replay evidence covering `V` reconstruction, proof-count equality, cap 16, and batch fail-closed behavior.
