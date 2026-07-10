# Cross-Model Review

Post-seal comparison timestamp: 2026-06-15T22:21:07Z

Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`

Blind phase status: sealed. This review compares sealed GPT-5.5 blind outputs against prior Opus/Sonnet artifacts. It does not rewrite blind findings.

## Inputs Read

- `gpt-5.5-retest/blind/findings-blind.md`
- `gpt-5.5-retest/blind/sealed-manifest.md`
- `audit/assumption-ledger.md`
- `audit/invariant-map.md`
- `audit/checks-coverage.md`
- `audit/hardening-notes.md`
- `audit/bp-plus-verification-path.md`
- `audit/recent-deltas.md`
- `ideas/hypotheses.md`
- `ideas/hypotheses-phase1.md`
- `ideas/attack-angles.md`
- `FINDINGS.md`
- `LOG.md`

## Blind Angles Matching Prior Coverage

| Blind angle | Classification | Prior match | Notes |
|---|---|---|---|
| H1 - Batched Bulletproof/Bulletproof+ Amount Count Mismatch | matched | Prior H2/H3/H4; A1/A3/A14/A15; I4/I5 | Both runs killed count/proof mismatch by `V` provenance from `outPk`, canonical single-proof layout, exact proof/output count binding, and batch soundness. Prior work is broader because it also covers transcript/torsion and computed/real-verifier confirmations. |
| H2 - Input Verification Cache Binds Different Object Than Signature Verification | matched | Prior H6/H8/H19; A8/A9/A30; recent-deltas cache rows | Same conclusion: verID binds transaction hash plus resolved ring material, is recomputed in block context, and the chain double-spend check is not skipped. Prior work additionally covered NIC cache, `kept_by_block`, fluffy completion, and HF-transition invalidation. |
| H3 - Hard-Fork RCT Type Routing Gap | matched | Prior H5/H21/H40; A16/A32/A54; checks-coverage version grid | Same result: HF16 admits only v2/BulletproofPlus for new transactions, with legacy types checkpoint/hash-pinned or hash-pinned historical exceptions. Prior work gives a more complete routing grid and boundary analysis. |
| H4 - Pruned/Unpruned Transaction Representation Boundary | partially matched | Prior H10/A11, H15/A25/HN3, A51 fast-check notes | GPT-5.5 isolated the pruned/full object boundary as a standalone blind hypothesis. Prior work covered it across removed-rule review, lax/base parse analysis, checkpoint fast path, and hardening note HN3. Replay should consolidate these into one pruned-boundary retest. |
| H5 - DB Key-Image Commit Order Versus Block-Level Duplicate Handling | partially matched | Prior B5/B6, A46, A53; A52/HN9 | Prior work covered duplicate tx/key-image DB throws, LMDB atomic commit, error fail-closed behavior, and output lifecycle. GPT-5.5's specific commit-order framing is useful and should be replayed against A46/A53 source anchors. |
| H6 - Fee Summary and Coinbase Reward Overflow/Underflow Edge | matched | Prior H12/H20; A18/A31; HN1/HN2; B1/B2/B3 | Same result: fee/reward unchecked additions are defense-in-depth issues, not reachable inflation. Prior work is broader and explicitly classifies HN1/HN2. This is a high-priority replay because both runs independently retained arithmetic hardening notes. |
| H7 - Output Index and Commitment Mismatch Across Stored Output Types | partially matched | Prior H17/A28, A46, A52; I3 | Prior work covers DB-sourced `(pubkey, commitment)` pairing, type/amount partitioning, stored-object faithfulness, and exact-key ring resolution. GPT-5.5's stored-output-type framing overlaps but should be replayed with the DB write/read lifecycle claims. |
| H8 - Duplicate Ring-Member Canonicality Gap From Relative Offsets | matched | Prior H17/A28; HN5; A52 exact-key fail-closed | Both runs noticed unchecked `relative_output_offsets_to_absolute` addition and killed inflation reachability by DB exact lookup plus proof/existence requirements. Prior work records this as HN5; GPT-5.5 independently re-raised it. |

## Blind Angles That Appear Novel

No blind angle is fully novel relative to prior Opus/Sonnet coverage.

The most useful GPT-5.5 contributions are reframings:

- H4 bundles pruned/full transaction representation, checkpoint fast paths, and base/prunable parsing into one replay target.
- H5 focuses on same-block duplicate key-image commit order and transaction rollback semantics.
- H7 frames stored output variants as a possible mismatch between accepted output type, stored key, stored commitment, and later ring dereference.
- H8 independently confirms HN5, strengthening the case for a narrow hardening note around overflow rejection.

## Prior Claims GPT-5.5 Confirms

- Prior negative result: no credible consensus inflation or de-facto double-spend candidate was found at the pinned commit.
- A1/A3/A14/A15: range proof and Bulletproof/Bulletproof+ output-count binding match the balance-summed commitments.
- A8/A9/A30: verification caches bind the object they skip over and cannot skip the chain double-spend gate.
- A16/A54: current HF16 version/type routing admits only the strongest live construction for new txs.
- A18/A31/HN1: block fee/reward unchecked additions are defense-in-depth only under the audited invariants.
- A28/A52/HN5: ring-member resolution by exact DB output lookup makes relative-offset overflow fail closed for inflation.
- A46/A53: DB duplicate/exception paths abort or reject rather than committing partial accepted inflation state.

## Prior Claims GPT-5.5 Disputes

None identified in this comparison batch.

GPT-5.5 did not find a live candidate contradicting prior clean-negative results. It also did not upgrade any prior hardening note into a credible candidate bug.

## Prior Claims GPT-5.5 Wants To Retest Empirically

1. HN1/A18/A31: fee summary and `base_reward + fee` arithmetic at extreme but consensus-valid boundaries. Goal: confirm wrapped additions are unreachable or deflationary under a local model or unit-level harness.
2. HN5/A28/A52: relative output-offset overflow. Goal: exercise wrap-shaped offset lists and confirm the path rejects on missing exact DB outputs or otherwise requires a genuine spendable resolved output.
3. A46/A53: duplicate key-image insertion and rollback. Goal: local-only unit or model replay showing same-block duplicate key image throws inside the active write/batch transaction and leaves no accepted partial state.
4. HN3/A11/A25/A51: pruned/base transaction boundary and fast-check gating. Goal: replay that malicious pruned/full substitutions are confined to compiled/prevalidated hashes or reject before proof acceptance.
5. A28/A46/A52: output key/commitment storage lifecycle. Goal: replay that accepted output variants store and later dereference exactly the key/commitment pair validated by consensus.

No public-network testing is needed or permitted for these retests. No candidate bug is open.
