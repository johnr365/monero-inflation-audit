# Blind Candidate Angles

Generated independently during the pre-seal clean-room phase. No prior audit/result artifacts were read.

## Surface Inventory

- Transaction parse/hash paths: `parse_and_validate_tx_from_blob`, transaction/prefix/prunable hash calculation, pruned/base transaction boundaries, RCT serialization.
- Semantic validation: `core::check_tx_semantic`, output type checks, key-image uniqueness/domain checks, duplicate ring-member checks, v1 amount accounting.
- RingCT verification: batched semantic verification, Bulletproof/Bulletproof+ amount counting, CLSAG/MLSAG non-semantic verification, pseudo-output storage by RCT type.
- Block validation: hard-fork gates, miner transaction prevalidation, fee summary, block reward validation, transaction input checks.
- DB commit/index paths: transaction insertion, output indexing, key-image insertion, block add failure handling, detach/pop removal.
- Fast paths and caches: valid input verification ID binding to transaction hash plus dereferenced mix ring.
- Error handling: parser returns, verification-context flags, DB exceptions such as duplicate key image.

## Ranked Hypotheses

### 1. Batched Bulletproof/Bulletproof+ Amount Count Mismatch

- Invariant at risk: every hidden output amount must be range-proved exactly once, and every verified commitment must correspond to the committed transaction outputs.
- Disagreement pair: prunable serialization capacity checks (`rctTypes.h:424`) versus semantic verification exact amount checks (`rctSigs.cpp:1344`) and batched proof verification (`rctSigs.cpp:137`, `rctSigs.cpp:163`).
- Reachability path: v2 transaction in a block, accepted by `ver_non_input_consensus` (`tx_verification_utils.cpp:260`), routed through `Blockchain::check_tx_outputs` (`blockchain.cpp:3063`) and `ver_mixed_rct_semantics` (`tx_verification_utils.cpp:394`) into `verRctSemanticsSimple` (`rctSigs.cpp:1344`).
- Why inflation/double-spend could result: if serialized proof capacity can exceed or underspecify the exact number of commitments that the batched verifier actually binds, an output commitment might be accepted without a corresponding range proof, permitting a hidden out-of-range amount while the balance equation still passes modulo the group order.
- Source anchors to inspect: `rctTypes.h:424-610`, `rctTypes.cpp:258-333`, `rctSigs.cpp:1364-1448`, `tx_verification_utils.cpp:394-418`.
- Predicted failure mode: a transaction with malformed proof grouping passes deserialization and batched proof verification while `rv.outPk.size()` and `n_bulletproof_plus_amounts` or `n_bulletproof_amounts` disagree about the exact committed amount count.
- Kill criteria: prove that deserialization plus semantic verification requires exact equality between `outPk.size()` and the amount count derived from all proofs, and that each proof verifier binds its `V` commitments to `outPk` with no extra or missing commitments.
- Minimum evidence needed for candidate-bug status: a local-only unit/regtest acceptance trace showing a v2 tx where an output commitment is spendable but not range-proved, or a source-level proof that an accepted proof shape leaves any `outPk` commitment outside the verifier's bound set.

### 2. Input Verification Cache Binds Different Object Than Signature Verification

- Invariant at risk: cached input-proof success must only apply to the exact transaction and exact referenced ring material that was previously verified.
- Disagreement pair: cache key construction in `make_input_verification_id` (`tx_verification_utils.cpp:356`) versus signature verification inputs after `expand_transaction_2` and `ver_input_proofs_rings` (`blockchain.cpp:3329`, `tx_verification_utils.cpp:327`).
- Reachability path: block path obtains a tx and optional `valid_input_verification_id` from the pool (`blockchain.cpp:4117-4185`), rechecks ring members in `check_tx_inputs`, then may skip proof verification if the calculated ID matches (`blockchain.cpp:3487-3503`).
- Why inflation/double-spend could result: if any signature-relevant field is not covered by `get_transaction_hash(tx)` or by the dereferenced mix ring hash, a malicious variant could reuse a valid cache ID while changing proof semantics, key-image binding, or spend authorization.
- Source anchors to inspect: `tx_verification_utils.cpp:327-380`, `blockchain.cpp:3329-3523`, `cryptonote_format_utils.cpp:201-243`, `rctSigs.cpp:620-700`.
- Predicted failure mode: a mutation of prunable signature/proof fields or expanded RCT state changes what `verRctNonSemanticsSimple` checks but leaves the transaction hash and mix-ring hash used by the cache unchanged.
- Kill criteria: show that transaction hash coverage includes all attacker-controlled signature and RCT proof fields relevant to non-semantic verification, or that the cache is never trusted across a mutation boundary where such fields can differ.
- Minimum evidence needed for candidate-bug status: a pair of locally constructed transactions with identical input verification ID but different non-semantic verification result, with the invalid variant accepted via cache hit.

### 3. Hard-Fork RCT Type Routing Gap

- Invariant at risk: every tx type accepted at a given hard fork must receive the required output, range-proof, pseudo-output, and input-proof checks for that type.
- Disagreement pair: hard-fork output gates in `Blockchain::check_tx_outputs` (`blockchain.cpp:3063`) versus RCT type dispatch in semantic and non-semantic verification (`rctSigs.cpp:1344`, `tx_verification_utils.cpp:327`).
- Reachability path: block validation calls `ver_non_input_consensus`, then `check_tx_inputs`; type acceptance is split across non-input checks, semantic RCT verification, and later input proof verification.
- Why inflation/double-spend could result: if a tx type is allowed or grandfathered by the hard-fork gate but routed through a verifier branch with weaker or mismatched proof-shape requirements, it could skip the current consensus balance or signature constraints.
- Source anchors to inspect: `blockchain.cpp:3063-3198`, `tx_verification_utils.cpp:260-318`, `tx_verification_utils.cpp:327-353`, `rctSigs.cpp:1344-1415`, `rctTypes.h:299-617`.
- Predicted failure mode: a hard-fork boundary accepts an obsolete RCT type or proof container combination whose extra fields are ignored by the selected verifier branch, or whose required fields are absent but tolerated.
- Kill criteria: enumerate accepted `tx.version` and `rct_signatures.type` combinations for the current pinned code's hard-fork versions and confirm each branch rejects all non-canonical proof container mixtures.
- Minimum evidence needed for candidate-bug status: a reachable hard-fork version/type combination accepted by `check_tx_outputs` and `check_tx_semantic` but not covered by the expected semantic and non-semantic RCT checks.

### 4. Pruned/Unpruned Transaction Representation Boundary

- Invariant at risk: a block must not be accepted with only pruned/base transaction data unless the missing prunable bytes are either not consensus-relevant or are cryptographically bound to the advertised transaction hash and block weight.
- Disagreement pair: pruned/base parsing and pruned hash calculation (`cryptonote_format_utils.cpp:212`, `cryptonote_format_utils.cpp:1316`) versus full transaction parsing, semantic RingCT verification, input-proof verification, and block weight accounting (`cryptonote_format_utils.cpp:201`, `tx_verification_utils.cpp:250`, `blockchain.cpp:4122`).
- Reachability path: block validation may take transactions from the pool or block supplement; `tx_memory_pool::take_tx` parses `meta.pruned` entries with `parse_and_validate_tx_base_from_blob`, and `Blockchain::handle_block_to_main_chain` counts `n_pruned`, uses `get_pruned_transaction_weight`, and later still calls `check_tx_inputs` on the transaction object.
- Why inflation/double-spend could result: if a block path accepts a pruned transaction without verifying the prunable RCT proof/signature bytes, or if a supplied prunable hash can bind to different proof semantics than full verification, a transaction could be indexed, charged fees, or spend outputs without the actual range/signature proof bytes being checked.
- Source anchors to inspect: `cryptonote_format_utils.cpp:201-243`, `cryptonote_format_utils.cpp:1260-1415`, `tx_verification_utils.cpp:46-106`, `tx_verification_utils.cpp:250-490`, `tx_pool.cpp:537-590`, `blockchain.cpp:4122-4272`.
- Predicted failure mode: a pruned transaction from txpool or block supplement reaches block acceptance with missing or attacker-chosen prunable proof/signature data while the transaction hash, fee, weight, or verification cache still indicates a valid full transaction.
- Kill criteria: prove that pruned transaction representations are not accepted for new block consensus unless backed by already-validated full data or a checkpointed pruned-block sync rule that cannot introduce new consensus state; additionally prove `check_tx_inputs` and RingCT non-semantics fail closed on pruned transactions.
- Minimum evidence needed for candidate-bug status: an isolated local block-validation trace where a transaction with missing or substituted prunable bytes is accepted into a block or produces persistent output/key-image state under the advertised tx hash.

### 5. DB Key-Image Commit Order Versus Block-Level Duplicate Handling

- Invariant at risk: no block can commit two transactions spending the same key image, and a failed commit must not leave partial spend/output state.
- Disagreement pair: pre-commit checks in `Blockchain::check_tx_inputs` (`blockchain.cpp:3329`) and omitted in-block duplicate key-image scan (`blockchain.cpp:4227` comment) versus DB insertion order and duplicate key-image exception (`blockchain_db.cpp:182`, `db_lmdb.cpp:1259`).
- Reachability path: block validation checks each tx against existing DB key images, accumulates fee, then relies on `m_db->add_block` to catch duplicate key images inside the candidate block (`blockchain.cpp:4314-4318`).
- Why inflation/double-spend could result: if DB insertion catches duplicates only after some transaction/output state is durably visible, a failed block or reorg path could leave inconsistent spend/output indexes that later allow a de-facto double spend or phantom spendability.
- Source anchors to inspect: `blockchain.cpp:4117-4324`, `blockchain_db.cpp:182-298`, `db_lmdb.cpp:1259-1288`, `blockchain_db.cpp:336-370`.
- Predicted failure mode: duplicate key image inside a block throws `KEY_IMAGE_EXISTS` after earlier tx data, outputs, or spent keys were written and not fully rolled back.
- Kill criteria: verify that `BlockchainDB::add_block` runs inside one atomic DB transaction and that every exception path aborts all writes before block acceptance state changes.
- Minimum evidence needed for candidate-bug status: an isolated local DB test where a rejected block with duplicate in-block key image changes spent-key, tx, output, or height state.

### 6. Fee Summary and Coinbase Reward Overflow/Underflow Edge

- Invariant at risk: miner transaction must never claim more than base reward plus the sum of real transaction fees, and emission accounting must not wrap.
- Disagreement pair: per-transaction fee derivation (`get_tx_fee`, RCT `txnFee`) and cumulative `fee_summary` in block validation (`blockchain.cpp:4117-4278`) versus `validate_miner_transaction` reward comparison (`blockchain.cpp:1379`).
- Reachability path: block path collects transactions, calculates or receives each `fee`, sums into `fee_summary`, then validates miner output amounts against `base_reward + fee`.
- Why inflation/double-spend could result: if fee summation or `base_reward + fee` wraps `uint64_t`, a coinbase overclaim could pass the comparison or emission update with an incorrect generated-coin value.
- Source anchors to inspect: `blockchain.cpp:1379-1438`, `blockchain.cpp:4117-4278`, `cryptonote_core.cpp:832-900`, `rctSigs.cpp:1398-1428`.
- Predicted failure mode: many high-fee transactions or an unchecked RCT fee value cause `fee_summary` or `base_reward + fee` to wrap before the coinbase amount comparison.
- Kill criteria: show that each RCT `txnFee` is consensus-bounded by balance semantics, that block weight bounds cap aggregate fees below overflow, and that reward arithmetic checks overflow where needed.
- Minimum evidence needed for candidate-bug status: a local-only block validation trace where wrapped fee arithmetic permits an otherwise excessive miner output, or a static bound showing the absence of a cap with reachable inputs.

### 7. Output Index and Commitment Mismatch Across Stored Output Types

- Invariant at risk: the output later referenced by a ring member must be the same public key and commitment that was validated and stored at block acceptance.
- Disagreement pair: output-type validation and `outPk` count checks (`cryptonote_core.cpp:832`, `blockchain.cpp:3063`) versus DB `add_output` storage of output keys and commitments (`blockchain_db.cpp:182`) and later dereference in `check_tx_input` (`blockchain.cpp:3728`).
- Reachability path: accepted v2 tx stores each output with `tx.rct_signatures.outPk[i].mask`; later spends dereference the amount/output index and use the stored `(dest, mask)` pair for CLSAG/MLSAG verification.
- Why inflation/double-spend could result: if an output type or indexing edge stores a commitment/public key different from the one verified in RingCT semantics, the later spend can be authorized against a different commitment than the one whose amount was range- and balance-checked.
- Source anchors to inspect: `cryptonote_core.cpp:832-884`, `blockchain.cpp:3063-3198`, `blockchain.cpp:3728-3830`, `blockchain_db.cpp:182-245`.
- Predicted failure mode: a tx with a valid `outPk` vector but unusual `vout` target type or miner-v2 special case stores a commitment under an amount/index class inconsistent with later spend verification.
- Kill criteria: confirm all consensus-accepted output target variants have a single canonical public key extraction path and that stored commitments are exactly the verified `outPk[i].mask` or the intended miner zero commitment.
- Minimum evidence needed for candidate-bug status: a locally accepted output whose DB dereferenced ring material differs from the transaction output/commitment pair used during original verification.

### 8. Duplicate Ring-Member Canonicality Gap From Relative Offsets

- Invariant at risk: a ring signature should not include duplicate members where consensus assumes distinct anonymity-set columns, especially when key-image or mixin rules rely on member count.
- Disagreement pair: semantic duplicate-ring-member check over relative offsets (`cryptonote_core.cpp:1050`) versus conversion to absolute indexes and DB dereference in `scan_outputkeys_for_indexes` called by `check_tx_input` (`blockchain.cpp:3728`).
- Reachability path: `check_tx_semantic` rejects zero relative offsets for hard fork >= 6, then `check_tx_inputs` dereferences ring offsets and passes the resulting matrix to RCT verification.
- Why inflation/double-spend could result: if relative offset canonicality allows two encoded offset lists to resolve to duplicate absolute output indexes, a signature could satisfy a lower effective ring size than consensus enforces, weakening spend authorization assumptions. This is primarily a double-spend-adjacent authorization risk rather than direct amount inflation.
- Source anchors to inspect: `cryptonote_core.cpp:1038-1065`, `blockchain.cpp:3329-3523`, `blockchain.cpp:3728-3830`, offset conversion helpers reachable from `scan_outputkeys_for_indexes`.
- Predicted failure mode: non-canonical relative offsets pass the zero-delta duplicate check but resolve to repeated absolute indexes or an unexpected output order.
- Kill criteria: prove the relative-to-absolute conversion is strictly increasing for all accepted offset vectors after hf >= 6, and earlier hard-fork exceptions are not reachable for current consensus validation.
- Minimum evidence needed for candidate-bug status: an accepted transaction whose ring member list contains duplicate absolute output indexes despite passing semantic duplicate checks.

## Ranking Rationale

1. Proof-count and batching mismatches have direct hidden-amount impact and cheap source-level kill criteria.
2. Input-verification cache binding is high impact because a false cache hit can skip expensive signature checks.
3. Hard-fork routing spans several independently maintained gates and can produce check omission at boundaries.
4. Pruned/base transaction handling is a broad parsed-bytes versus verified-object boundary not fully covered by H2. It is likely fail-closed if pruned transactions cannot pass new-block input proof verification, but it should be audited before DB persistence because it can affect whether proof bytes are checked at all.
5. DB duplicate handling is high impact but likely killed if LMDB transactions are atomic.
6. Fee/reward arithmetic is direct inflation if reachable, but block and proof constraints may cheaply bound it.
7. Output storage mismatch is consensus-critical but has fewer apparent moving parts.
8. Relative-offset canonicality is more likely an authorization/mixin weakness than direct inflation, but it remains relevant to de-facto double-spend review.

## Coverage Review Residual Notes

- Parsed bytes vs hashed bytes vs verified object: H1, H2, H3, and new H4 cover exact proof-count binding, transaction hash/cache binding, type-selected serialization, and pruned/full transaction hash boundaries.
- Pruned vs unpruned transaction representations: new H4 added because existing H2 only covers cache identity, not acceptance with missing prunable bytes or pruned block sync weight rules.
- Block validation vs mempool validation differences: H2 covers input verification cache reuse; H4 covers pruned txpool/block-supplement parsing; no separate hypothesis added for relay-only policy differences because consensus block acceptance reruns non-input and input checks unless the exact cache ID matches.
- RingCT amount conservation and range-proof verification: H1 and H3 cover proof-count/type routing; H6 covers fee/reward interaction with transaction fees.
- CLSAG/MLSAG input authorization and key-image checks: H2, H3, H5, and H8 cover cache binding, type routing, duplicate key-image persistence, and ring member canonicality.
- Hard-fork/version/type routing and grandfathering: H3 covers the main surface.
- Miner transaction, fees, emission, unlock, and maturity rules: H6 covers fee/reward arithmetic; H7 covers stored unlock/commitment output metadata. No separate unlock-only hypothesis added because premature spendability is handled through output dereference and spendtime checks already represented by H7.
- Database commit/index/detach/reorg behavior: H5 covers duplicate key-image commit atomicity; H7 covers output/commitment persistence.
- Output/key-image lookup and persistence boundaries: H5, H7, and H8 cover spent-key uniqueness, output material, and offset dereference.
- Parser/serialization canonicality and error handling: H1, H3, H4, and H8 cover exact proof layout, unknown type rejection, pruned/full parsing, and relative-offset canonicality.
