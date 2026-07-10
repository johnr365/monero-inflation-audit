# Blind Findings

Seal timestamp: 2026-06-15T22:10:39Z

Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`

Model and reasoning profile: GPT-5.5 clean-room retest cycle, unattended, blind pre-seal, source-only audit of the configured clean checkout.

## Summary

The blind phase found no credible Monero consensus inflation, counterfeiting, or de-facto double-spend candidate in the audited surfaces. Eight independently generated hypotheses were audited and killed by source evidence. No local experiments were needed because each kill criterion was answered by reachable validation, parsing, cryptographic binding, or database transaction evidence in the pinned source.

## Hypotheses Worked

1. H1 - Batched Bulletproof/Bulletproof+ Amount Count Mismatch: killed. Proof commitment vectors are reconstructed from `outPk`, canonical layout allows one proof object for Bulletproof/Bulletproof+ transaction types, semantic verification requires exact output/proof amount equality, and verifiers bind every reconstructed commitment.
2. H2 - Input Verification Cache Binds Different Object Than Signature Verification: killed. The cache ID binds `get_transaction_hash(tx)` plus serialized dereferenced mix-ring material; attacker-controlled proof/signature mutations change the transaction hash, and changed chain ring material changes the ring serialization.
3. H3 - Hard-Fork RCT Type Routing Gap: killed. Hard-fork output gates, type-selected serialization, canonical expansion, semantic dispatch, and non-semantic proof routing align for accepted RCT types.
4. H4 - Pruned/Unpruned Transaction Representation Boundary: killed. Peer block supplements reject pruned tx entries, normal txpool admission uses full transaction blobs, ordinary block validation rejects pruned tx objects before input proof verification, and pruned historical sync is limited to prevalidated block hashes with recorded weights.
5. H5 - DB Key-Image Commit Order Versus Block-Level Duplicate Handling: killed. Same-block duplicate key images throw inside the active LMDB write/batch transaction; the block handler marks the batch unsuccessful and cleanup aborts partial DB writes before acceptance state.
6. H6 - Fee Summary and Coinbase Reward Overflow/Underflow Edge: killed. Accepted fees are tied to real spent value by v1 amount checks or RingCT commitment equations; miner output sums are checked for overflow before reward comparison; generated-coin accounting advances by capped base subsidy only.
7. H7 - Output Index and Commitment Mismatch Across Stored Output Types: killed. Accepted output target variants use the same public-key extraction helper; ordinary v2 outputs store the verified `outPk[i].mask`; transparent and miner outputs use deterministic `zeroCommit(amount)` commitments.
8. H8 - Duplicate Ring-Member Canonicality Gap From Relative Offsets: killed. Current hard-fork semantic checks reject zero relative offsets after the first member, and wrap-shaped duplicate absolute indices require missing huge intermediate DB offsets that fail dereference before proof verification.

## Coverage

The blind pass covered transaction parsing, transaction hash and prunable hash boundaries, RingCT base/prunable serialization, Bulletproof and Bulletproof+ amount binding, CLSAG/MLSAG non-semantic verification, input verification cache binding, hard-fork version/type gates, pruned transaction representations, fee and miner reward accounting, output/key-image persistence, block commit exception handling, and relative ring-member offset canonicality.

The planned clean-room breadth review was completed before later hypotheses were audited. That review added H4 for the pruned/base transaction boundary and recorded residual coverage notes in `blind/candidate-angles.md`.

## Open Or Promising Angles

None.

## Candidate Bugs

None.

## Residual Risk

- H8 observed that `relative_output_offsets_to_absolute` uses unchecked `uint64_t` addition. The audited current acceptance path appears fail-closed for duplicate-ring acceptance because wrap-shaped paths require exact DB hits for enormous intermediate offsets, but explicit overflow rejection would be a defensive hardening target.
- H6 observed unchecked reward/fee additions in the miner reward path. Source review found no inflation acceptance path because miner output sums cannot wrap and generated-coin metadata is fee-independent, but post-seal replay should prioritize any prior claim involving aggregate-fee arithmetic.
- This was a source-level blind audit. No private isolated-network acceptance/rejection experiments were run because no hypothesis reached candidate-bug status.

## Recommended Post-Seal Replay Priorities

1. Compare prior findings against H6 and H8 first, because they retain explicit residual hardening notes around unchecked arithmetic.
2. Replay any prior claim involving pruned transaction acceptance, fast-check checkpoint behavior, or block weight accounting against H4.
3. Replay any prior claim involving DB atomicity, duplicate key images, output commitment storage, or reorg persistence against H5 and H7.
4. Then compare proof-count, cache-binding, and hard-fork routing claims against H1, H2, and H3.
