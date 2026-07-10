# R6 - Cache Binding And Block Inclusion Retest

- Timestamp: 2026-06-15T23:21:21Z
- Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Result: `confirm`

## Prior Claim

Prior claims A8, A9, A30, and A53 say Monero's verification caches cannot turn a mempool-valid transaction into a block-accepted different transaction, different ring, stale hard-fork context, or fail-open consensus result. The relevant caches are the non-input-consensus hard-fork marker `nic_verified_hf_version` and the input-proof `valid_input_verification_id`.

The replay target is whether a mempool cache hit can skip verification for a different transaction, a different dereferenced ring, or a changed chain/hard-fork state in a way that admits inflation or a de-facto double spend.

## Blind-Phase Match

GPT-5.5 independently found the core verID angle as blind H2, "Input Verification Cache Binds Different Object Than Signature Verification". The blind verdict killed it because `make_input_verification_id` binds `get_transaction_hash(tx)` plus serialized DB-dereferenced mix-ring material, while `check_tx_inputs` re-runs chain-state checks and ring dereference before honoring a cache hit.

The prior work is broader than blind H2 because it also covers the non-input-consensus cache, `kept_by_block` pool relaxations, block-supplement construction, and hard-fork invalidation.

## Source Anchors

- `src/cryptonote_core/tx_verification_utils.cpp:327-365`: `ver_input_proofs_rings` only enables the cache for known tx/RCT versions and dispatches recognized legacy, Full, Simple, Bulletproof, CLSAG, and Bulletproof+ input proof verification.
- `src/cryptonote_core/tx_verification_utils.cpp:374-391`: `make_input_verification_id` domain-separates the cache key, writes the transaction hash, serializes the dereferenced mix ring, and hashes that blob.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:1272-1293` and `1352-1385`: the v2 transaction hash commits the prefix hash, unprunable RingCT base blob, and prunable RingCT hash; prunable serialization includes proof/signature material.
- `src/ringct/rctTypes.h:510-602`: prunable serialization binds CLSAG/MG signature material and pseudo-outs to input/output/mixin-sized layouts.
- `src/cryptonote_core/blockchain.cpp:3357-3451`: `check_tx_inputs` enforces current hard-fork mixin/ring-size and tx-version rules before any input-proof cache hit.
- `src/cryptonote_core/blockchain.cpp:3488-3512`: chain spent-key checks and DB output/ring dereference run before the verID branch.
- `src/cryptonote_core/blockchain.cpp:3524-3558`: the verID skip recomputes the ID from the current transaction hash and current dereferenced mix ring; mismatch clears the cache path and verifies normally; successful verification sets the current ID.
- `src/cryptonote_core/blockchain.cpp:4054-4067`: non-fast-check main-chain block validation runs `ver_non_input_consensus(extra_block_txs, tvc, hf_version)` for block-supplement transactions.
- `src/cryptonote_core/blockchain.cpp:4171-4219`: block inclusion pulls txs from the txpool or block supplement and carries any txpool verID into per-tx input validation.
- `src/cryptonote_core/blockchain.cpp:4239-4255`: non-fast-check block inclusion calls the three-argument `check_tx_inputs(tx, tvc, valid_input_verification_id)`; there is no `kept_by_block` forgiveness on this consensus path.
- `src/cryptonote_core/tx_verification_utils.cpp:472-489`: pool-supplement non-input consensus only skips when `ps.nic_verified_hf_version == hf_version`, and it sets that marker only after `ver_non_input_consensus_templated` succeeds.
- `src/cryptonote_protocol/cryptonote_protocol_handler.inl:87-115`: peer block-supplement construction initializes `nic_verified_hf_version = 0`, so peer-supplied supplement transactions do not arrive pre-marked.
- `src/cryptonote_core/blockchain.cpp:2049-2088`: alt-block supplement handling verifies non-input consensus before adding supplement txs to the mempool, then clears supplement txs and resets `nic_verified_hf_version` to zero.
- `src/cryptonote_core/tx_pool.cpp:137-230`: txpool admission runs non-input consensus unless the supplied `nic_verified_hf_version` equals the current version, then calls `check_tx_inputs` and stores only the resulting `valid_input_verification_id`.
- `src/cryptonote_core/tx_pool.cpp:231-270`: `kept_by_block` can keep a tx in the pool after failed input checks, but this only affects pool storage and marks verification impossible.
- `src/cryptonote_core/tx_pool.cpp:537-588`: `take_tx` returns the stored tx blob and `meta.valid_input_verification_id` for block inclusion; it does not prove block validity by itself.
- `src/cryptonote_core/blockchain.cpp:635-703` and `4095-4111`: popped or failed-block txs can be returned to the pool with cached NIC/verID data only from already-chain-observed material or from txs just taken during the same block attempt.
- `src/cryptonote_core/blockchain.cpp:721-725`, `4358-4377`, and `src/cryptonote_core/tx_pool.cpp:1785-1812`: hard-fork changes trigger txpool validation, and re-addition passes `nic_verified_hf_version = 0`, forcing non-input consensus to re-run under the new version.
- `src/cryptonote_core/blockchain.h:647-653` and `src/cryptonote_core/tx_pool.h:143-147`: comments match the implementation: verID skips only on current-state ID match; NIC skips only when the known hard-fork version equals the target version.

## Reachability Status

Reachable as a cache surface, but fail-closed for inflation and de-facto double spend.

Txpool transactions can carry a previously valid input-verification ID into block inclusion, and pool-supplement transactions can carry a non-input-consensus hard-fork marker inside the in-memory supplement object. Those caches can skip work, but only after the block path has recomputed the relevant current-chain object or confirmed the same hard-fork version.

## Kill Criterion Tested

Kill the candidate if source shows:

- cache set-sites occur only after successful verification or from already accepted block material;
- `make_input_verification_id` binds the same transaction and ring material that input-proof verification consumes;
- ring resolution, spent-key checks, hard-fork ring-size/type checks, and output-age checks run before a verID skip;
- hard-fork changes invalidate NIC cache state before pool txs can ride into new-rule blocks;
- `kept_by_block` relaxations remain pool policy and are not honored by block acceptance.

Upgrade to candidate bug only if a cache hit can carry an invalid or different verification object into an accepted non-checkpoint block.

## Reasoning

1. A verID hit cannot substitute a different transaction object. `make_input_verification_id` includes `get_transaction_hash(tx)`, and the v2 transaction hash commits prefix data, unprunable RingCT base data, and prunable proof/signature data. Mutating inputs, key images, key offsets, pseudo-outs, range proofs, CLSAG/MG signatures, fees, outputs, or other verifier-relevant tx fields changes the tx hash or fails serialization/layout checks.
2. A verID hit cannot substitute stale ring material. Before the branch, `check_tx_inputs` re-checks the chain spent-key set, dereferences current DB output keys and commitments through `check_tx_input`, enforces output age, and then serializes that current `pubkeys` matrix into the recomputed ID. A reorg or different output lookup changes the serialized ring and forces a miss.
3. The verID skip is narrower than block validation. It only skips `ver_input_proofs_rings`; it does not skip hard-fork tx-version and ring-size gates, sorted-input checks, spent-key checks, DB output existence/unlock checks, or minimum-output-age checks.
4. The input-proof cache is set after successful verification. On a miss, the code clears the inout ID, runs `ver_input_proofs_rings`, and only then stores the freshly computed ID. `take_tx` merely returns metadata that must match the block-time recomputation.
5. The non-input-consensus cache is keyed by hard-fork version and covers non-input structural/semantic checks, not ring authorization or spent-key state. For pool supplements, `nic_verified_hf_version` is set only after `ver_non_input_consensus_templated` succeeds for the same `hf_version`.
6. Peer-supplied block supplements start with `nic_verified_hf_version = 0`. Alt-block supplement handling verifies non-input consensus before adding supplement txs to the mempool and then clears/resets the supplement object, so a peer cannot inject a pre-verified NIC marker.
7. Hard-fork transitions revalidate the pool. Both block-pop and block-add paths call `m_tx_pool.validate(new_hf_version)` when the active version changes; the re-add path passes `nic_verified_hf_version = 0`, forcing `ver_non_input_consensus` under the new version before the transaction remains pool-eligible.
8. `kept_by_block` is a pool-level relaxation. It can bypass fee/extra/unlock policy and can keep a returned tx after failed input checks, but block inclusion later calls `check_tx_inputs(tx, tvc, valid_input_verification_id)` without the `kept_by_block` parameter. Therefore block acceptance still runs the consensus input path and rejects on spent key images, missing outputs, proof failure, or verID mismatch.
9. The only broad block-validation skips are the existing fast-check/checkpoint paths, outside this replay's novel tx-cache question. For non-fast-check novel blocks, both non-input supplement validation and per-tx input validation are reached.

## Result

`confirm`: the prior clean-negative result is confirmed. Mempool and supplement cache hits can skip expensive repeated work, but they do not skip consensus acceptance for a different transaction, different ring, different hard-fork context, or unchecked double spend. The verID cache binds transaction hash plus current dereferenced mix ring; the NIC cache is hard-fork-version-scoped and invalidated by pool revalidation at version changes; `kept_by_block` remains pool bookkeeping and is backstopped by block-add input validation.

No credible consensus inflation or de-facto double-spend candidate appeared.

## Follow-Up

No candidate-bug follow-up. Retain the existing low-priority hardening note around `kept_by_block` pool data hygiene: future changes should not treat pool membership or `kept_by_block` status as consensus evidence without the current block-add revalidation.
