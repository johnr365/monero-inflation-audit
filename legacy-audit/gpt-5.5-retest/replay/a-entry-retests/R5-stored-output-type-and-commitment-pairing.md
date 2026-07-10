# R5 - Stored Output Type And Commitment Pairing Retest

- Timestamp: 2026-06-15T23:11:32Z
- Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Result: `confirm`

## Prior Claim

Prior claims A28, A46, A52, and invariant I3 say ring-member spend authorization uses the genuine on-chain `(pubkey, commitment)` pair: accepted outputs are stored faithfully, output lookup is exact by amount bucket and amount index, and later RingCT/CLSAG verification receives DB-sourced ring material rather than attacker-supplied commitments.

The replay target is whether an accepted output target variant, ordinary v2 output, transparent amount output, or v2 miner output can be validated under one public key or commitment but stored or later dereferenced under another.

## Blind-Phase Match

GPT-5.5 independently found the same angle as blind H7, "Output Index and Commitment Mismatch Across Stored Output Types". The blind verdict killed the candidate because accepted output target variants share `get_output_public_key`, ordinary v2 outputs store `tx.vout[i]` with `outPk[i].mask`, transparent and miner outputs use deterministic `zeroCommit(amount)` commitment semantics, and later ring dereference builds the verifier mix ring directly from DB `output_data_t`.

## Source Anchors

- `src/cryptonote_basic/cryptonote_format_utils.cpp:121-142`: `expand_transaction_1` rejects v2 non-coinbase transactions when `rv.outPk.size() != tx.vout.size()` and fills each `rv.outPk[n].dest` from `get_output_public_key(tx.vout[n])`.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:155-170` and `190-194`: Bulletproof+ and Bulletproof `V` vectors are reconstructed from each `rv.outPk[i].mask`.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:853-868`: `check_outs_valid` extracts each output public key with `get_output_public_key` and rejects invalid keys.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:910-924`: `get_output_public_key` recognizes only `txout_to_key` and `txout_to_tagged_key`.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:961-990`: `check_output_types` gates output target variants by hard-fork version and requires uniform type during the view-tag transition fork.
- `src/cryptonote_core/cryptonote_core.cpp:851-867` and `918-924`: semantic checks reject invalid outputs, mismatched `vout/outPk` counts, and invalid hard-fork output types.
- `src/cryptonote_core/blockchain.cpp:3190-3211`: block output checks reject disallowed proof/type combinations and run `check_output_types`.
- `src/cryptonote_core/tx_verification_utils.cpp:394-464`: non-input RingCT semantic routing rejects Null/unknown types and fails closed if selected RingCT semantics reject.
- `src/ringct/rctSigs.cpp:1344-1463`: `verRctSemanticsSimple` checks output/proof/ECDH counts, sums every `rv.outPk[i].mask`, adds the fee commitment, and range-verifies the same output commitments.
- `src/blockchain_db/blockchain_db.cpp:182-248`: `BlockchainDB::add_transaction` stores ordinary outputs with `tx.vout[i]` and `tx.rct_signatures.outPk[i].mask`; v2 miner outputs are copied, changed to amount zero, and stored with `rct::zeroCommit(vout.amount)`.
- `src/blockchain_db/lmdb/db_lmdb.cpp:1054-1119`: `BlockchainLMDB::add_output` extracts the stored public key through `get_output_public_key`, rejects amount-zero outputs without a commitment, and stores amount-zero commitments in the output row.
- `src/blockchain_db/lmdb/db_lmdb.cpp:3435-3466` and `4207-4255`: LMDB output lookup returns stored amount-zero commitments directly and reconstructs nonzero-amount commitments as `rct::zeroCommit(amount)`.
- `src/cryptonote_core/blockchain.cpp:137-245`: `scan_outputkeys_for_indexes` converts relative offsets, performs exact DB output lookup, rejects short/missing output results, and passes `unlock_time`, `pubkey`, and `commitment` to the visitor.
- `src/cryptonote_core/blockchain.cpp:3728-3785`: `check_tx_input` checks spend-time unlock and pushes `rct::ctkey({pk2rct(pubkey), commitment})` into the mix ring.
- `src/cryptonote_core/tx_verification_utils.cpp:45-65` and `327-365`: RingCT input verification expands with the dereferenced mix ring, asserts `rv.mixRing == mix_ring`, and dispatches by RCT type.
- `src/ringct/rctSigs.cpp:875-883` and `960-983`: CLSAG verification uses the DB-sourced `pubs[i].dest` and `pubs[i].mask` for each ring column.
- `src/cryptonote_core/blockchain.cpp:1345-1375`: miner transaction prevalidation enforces coinbase shape, version/signature restrictions, exact unlock time, output-sum overflow rejection, and output-type gates.
- `src/ringct/rctOps.cpp:325-333`: `zeroCommit(amount)` is the deterministic transparent-amount commitment primitive.

## Reachability Status

Reachable as a validation/storage/readback surface, but fail-closed for inflation and de-facto double spend.

Ordinary v2 non-coinbase outputs pass through full transaction expansion, semantic checks, RingCT semantic verification, DB insertion, and later DB lookup. Miner outputs pass through prevalidation and DB insertion. Later spends dereference DB outputs and use those exact rows to build the RingCT mix ring. The reachable path does not expose an attacker-controlled alternate commitment source after DB insertion.

## Kill Criterion Tested

Kill the candidate if every accepted output variant has one public-key extraction path, ordinary v2 outputs store the same `outPk[i].mask` verified by RingCT semantics, transparent or miner outputs use deterministic `zeroCommit(amount)` semantics, and later input verification uses the DB-returned `(pubkey, commitment)` pair without reinterpretation.

Upgrade to candidate bug only if source shows an accepted transaction can validate one output key/commitment but store or later dereference a different spendable pair under the same amount index.

## Reasoning

1. `expand_transaction_1` binds `rv.outPk[n].dest` to `tx.vout[n]` with the same helper later used by output validity and LMDB insertion. Unsupported target variants therefore fail during expansion/checking or throw before storage.
2. The `vout/outPk` index relation is checked twice on ordinary v2 transactions: expansion rejects size mismatch, and semantic validation rejects `tx.rct_signatures.outPk.size() != tx.vout.size()`. This prevents shifted masks from being silently paired with different output targets.
3. RingCT semantics verify the same output commitments later stored for ordinary v2 outputs. `verRctSemanticsSimple` sums every `rv.outPk[i].mask`, checks proof/ECDH counts against `rv.outPk.size()`, and range-verifies the same commitments.
4. `BlockchainDB::add_transaction` stores ordinary outputs by passing `tx.vout[i]` and `&tx.rct_signatures.outPk[i].mask` to `add_output`. The LMDB layer then extracts the public key from that same `tx_out` and stores the amount-zero commitment in the row.
5. Nonzero transparent outputs intentionally do not store an arbitrary RingCT commitment. Lookup reconstructs `zeroCommit(amount)`, matching transparent amount semantics and preventing commitment substitution from a hidden field.
6. V2 miner outputs are transparent coinbase amounts. Prevalidation enforces miner shape, unlock time, no RingCT signatures in coinbase at current forks, output type, and output-sum overflow rejection. DB insertion then stores each v2 miner output as amount zero with `zeroCommit(vout.amount)`, which is the intended RingCT-spend representation of the validated coinbase amount.
7. Later input checks dereference output rows by exact amount bucket and amount index. Missing or short lookup results reject before proof verification, and successful lookup passes only DB `pubkey` and `commitment` into the visitor.
8. RingCT input verification expands using the dereferenced mix ring and asserts the expanded `rv.mixRing` equals that DB-sourced mix ring before CLSAG/MLSAG verification. CLSAG verification then uses `pubs[i].dest` and `pubs[i].mask` from the DB material for each ring column.
9. No separate post-validation or post-storage interpretation of target variant, public key, or commitment was found. The write/read lifecycle is therefore consistent with A28/A46/A52/I3.

## Result

`confirm`: the prior clean-negative result is confirmed. Accepted output target variants, ordinary v2 output commitments, transparent amount outputs, and v2 miner outputs do not create a mismatched stored `(pubkey, commitment)` pair. Later ring dereference and CLSAG verification use the same DB-sourced pair produced by the accepted output lifecycle.

No credible consensus inflation or de-facto double-spend candidate appeared.

## Follow-Up

No candidate-bug follow-up. The useful hardening posture is continued regression coverage around `get_output_public_key`, `check_output_types`, `BlockchainDB::add_transaction`, and LMDB `get_output_key`, because those functions are the load-bearing boundary for stored output material.
