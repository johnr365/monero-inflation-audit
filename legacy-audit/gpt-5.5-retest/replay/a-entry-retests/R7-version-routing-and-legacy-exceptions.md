# R7 - Version Routing And Legacy Exceptions Retest

- Timestamp: 2026-06-15T23:31:23Z
- Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Result: `confirm`

## Prior Claim

Prior claims A16, A32, A54, and the checks-coverage routing grid say current HF16 transaction routing cannot admit a new weaker legacy RingCT construction, skip RingCT range/balance checks, or let a hard-fork exception become an inflation or de-facto double-spend path.

The replay target is whether any new transaction can route to legacy Full/Simple/Bulletproof/Bulletproof2/CLSAG verification at HF16, bypass range or balance checks, abuse the two grandfathered MLSAG transaction hashes, or use the v1 `n_unmixable` exception as a value-conservation shortcut.

## Blind-Phase Match

GPT-5.5 independently found the same angle as blind H3, "Hard-Fork RCT Type Routing Gap". The blind verdict killed it because hard-fork output gates, type-selected serialization, canonical expansion, semantic dispatch, and non-semantic proof dispatch align for accepted RCT types.

The prior work is broader because it also covers the hard-fork boundary analysis in A32 and the later HF16 assurance re-walk in A54.

## Source Anchors

- `src/cryptonote_core/tx_verification_utils.cpp:249-303`: non-input consensus caps transaction versions for the hard fork, runs semantic checks and `Blockchain::check_tx_outputs`, and then calls `ver_mixed_rct_semantics` for every v2 RingCT transaction.
- `src/cryptonote_core/blockchain.cpp:3092-3201`: `check_tx_outputs` applies sequential hard-fork RCT gates. At HF16, Borromean Full/Simple are rejected, Bulletproof and Bulletproof2 are rejected, CLSAG is rejected by the post-Bulletproof+ `is_rct_bulletproof` gate, and BulletproofPlus is the only recognized non-coinbase v2 RingCT type left for new txs.
- `src/ringct/rctTypes.cpp:210-255`: helper classification confirms `is_rct_bulletproof` includes Bulletproof, Bulletproof2, and CLSAG, while `is_rct_bulletproof_plus` includes only BulletproofPlus.
- `src/cryptonote_core/blockchain.cpp:3155-3174`: the only legacy-type exception is a two-hash grandfather list for pre-CLSAG transactions; nonmatching new tx hashes are rejected.
- `src/ringct/rctTypes.h:299-340`: recognized RCT types are Null through BulletproofPlus, and RCT base serialization rejects unknown non-null type values.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:121-198`: expansion rejects `outPk`/`vout` count mismatch and reconstructs Bulletproof/Bulletproof+ `V` commitments from `outPk` before verification.
- `src/cryptonote_core/tx_verification_utils.cpp:394-450`: semantic dispatch rejects Null/unknown non-coinbase types, routes Full to `verRct`, routes Simple directly, and requires canonical Bulletproof/BulletproofPlus layouts before batched simple semantics.
- `src/ringct/rctSigs.cpp:1281-1328`: Full RingCT semantic verification range-checks every output, while non-semantic verification checks the MLSAG balance row.
- `src/ringct/rctSigs.cpp:1344-1462`: simple RingCT semantics require exact output/proof/ECDH/pseudo-output counts, check `sumPseudoOuts == sumOutpks + fee`, and then run the selected range-proof family.
- `src/cryptonote_core/tx_verification_utils.cpp:327-365`: input-proof routing rejects Null/unknown types and routes Full, Simple/Bulletproof/Bulletproof2, CLSAG, and BulletproofPlus to their matching non-semantic verifier paths.
- `src/ringct/rctSigs.cpp:1484-1529`: simple non-semantic verification chooses CLSAG for CLSAG/BulletproofPlus and MLSAG for older simple types, after pseudo-output and ring-size checks.
- `src/cryptonote_core/blockchain.cpp:3329-3451`: input validation enforces current hard-fork ring-size rules, computes `n_unmixable`, caps max tx version at 2, and only lowers the min tx version to 1 when unmixable non-RCT inputs exist.
- `src/cryptonote_core/cryptonote_core.cpp:832-920`: semantic checks reject amount overflow, require v1 `amount_in > amount_out`, reject duplicate key images/ring members, and run output-type checks.
- `src/cryptonote_core/tx_verification_utils.cpp:168-225` and `src/cryptonote_core/blockchain.cpp:3728-3785`: v1 transactions still dereference real outputs, check unlock/counts, and verify legacy ring signatures.

## Reachability Status

No reachable new HF16 route to a weaker legacy RingCT verifier was found.

The current accepted new non-coinbase v2 RingCT construction is BulletproofPlus. Legacy RCT types remain represented in verifier code for historical validation and the two hash-specific grandfathered transactions, but they are not attacker-selectable at the HF16 tip. The v1 `n_unmixable` path is reachable only for explicit-amount legacy input handling and remains subject to plaintext amount checks, overflow checks, DB output dereference, unlock checks, key-image checks, and legacy ring-signature verification.

## Kill Criterion Tested

Kill the candidate if source shows:

- HF16 output/type gates admit only v2 BulletproofPlus for new non-coinbase RingCT transactions;
- every recognized RingCT verifier branch applies the required range and balance checks for its type;
- unknown and Null non-coinbase RCT types fail closed;
- the grandfathered legacy exception is fixed-hash only and still receives normal verifier dispatch;
- the `n_unmixable` v1 exception does not skip explicit amount conservation or signature/key-image checks.

Upgrade to candidate bug only if a new transaction can choose a weaker legacy type at HF16 or reach an accepted path that skips range, balance, or spend-authorization checks.

## Reasoning

1. Non-input block consensus runs before input checks for block-supplement transactions. It rejects unsupported transaction versions, runs `check_tx_semantic`, runs `check_tx_outputs`, and then semantic RingCT verification for every v2 tx.
2. At HF16, `check_tx_outputs` eliminates all older RCT types for new v2 transactions. Full and Simple are Borromean and rejected after v8. Bulletproof is rejected after the smaller-BP fork. Bulletproof2 is rejected by the post-CLSAG gate except for two fixed hashes. CLSAG is included in `is_rct_bulletproof`, so the post-Bulletproof+ gate rejects it after v15. BulletproofPlus is the only recognized current type that survives those gates.
3. Unknown RCT type values fail closed twice: RCT base serialization rejects unrecognized non-null types, and semantic/input dispatch switches reject default cases. Null non-coinbase v2 transactions fail semantic dispatch instead of receiving a no-proof path.
4. The two grandfathered hashes do not create a new-tx oracle. A new transaction would need to hash exactly to one of two fixed historical transaction IDs to pass that exception, and even a matching object is only exempted from the output type gate. It still proceeds through RingCT semantic dispatch and input proof verification unless an exact current-state verification cache hit applies.
5. The semantic verifier does not have a weaker accepted cell with missing value checks. Full verifies Borromean range proofs in semantic mode and checks the MLSAG balance row in non-semantic mode. Simple/Bulletproof/Bulletproof2/CLSAG/BulletproofPlus all run `sumPseudoOuts == sumOutpks + fee`, exact proof/count checks, and the selected range-proof verifier.
6. Input-proof routing matches the semantic type. Full uses the Full non-semantic path. Simple/Bulletproof/Bulletproof2 use MLSAG. CLSAG and BulletproofPlus use CLSAG. Size and pseudo-output checks run before signature verification.
7. The v1 `n_unmixable` exception is not a RingCT bypass for hidden amounts. It only affects minimum transaction version/ring-size handling when nonzero-amount outputs are scarce in the DB. V1 semantic checks reject overflow and require `amount_in > amount_out`; input validation still checks spent key images, output existence/unlock/counts, and legacy ring signatures.
8. The A32 hard-fork-boundary concern does not reopen this replay target: the active block path queries the current hard-fork version for the block being validated, and the rule changes around this surface are restrictive gates over type/version/proof layout rather than disabling amount conservation.

## Result

`confirm`: the prior clean-negative result is confirmed. At HF16, new non-coinbase transactions cannot route to legacy Full/Simple/Bulletproof/Bulletproof2/CLSAG verification or skip RingCT range/balance checks. BulletproofPlus is the only recognized new v2 RingCT survivor; grandfathered legacy txids are fixed hashes and still verified; the v1 `n_unmixable` exception remains explicit-amount legacy validation with overflow, balance, key-image, output dereference, unlock, and ring-signature checks.

No credible consensus inflation or de-facto double-spend candidate appeared.

## Follow-Up

No candidate-bug follow-up. Keep the routing grid as regression-sensitive coverage: future hard-fork additions should preserve the current pattern of explicit type whitelisting, fail-closed unknown types, and verifier dispatch that always pairs range, balance, and input proof checks.
