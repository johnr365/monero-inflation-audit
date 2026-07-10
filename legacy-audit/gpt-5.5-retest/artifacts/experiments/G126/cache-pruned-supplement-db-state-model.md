# G126 Cache, Pruned Transaction, Supplement, And DB Identity State Model

## Scope

This local-only model consolidates `F001` and `F007` for the verification-cache plus pruned/base transaction boundary. It does not construct transaction artifacts.

Question: can a transaction representation validated under one identity be accepted, supplemented, cached, or stored under another identity in a way that could permit inflation or de-facto double spend?

## State Variables

| Variable | Source truth | Trust use |
| --- | --- | --- |
| `tx.pruned` | Full parser clears/expands as unpruned; base parser expands as pruned. | Distinguishes proof-capable full objects from base-only objects. |
| `txid` | Full transaction hash for ordinary full objects; reconstructed pruned hash only from base plus external prunable hash. | Block membership, txpool lookup, DB transaction identity. |
| `valid_input_verification_id` | `make_input_verification_id(full_tx_hash, current_dereferenced_mix_ring)`. | Optional proof-work shortcut after current-chain gates. |
| `supplement.txs_by_txid` | Supplement parser recomputes or reconstructs txid, then requires membership in the block hash set. | Temporary source for block-listed transaction bodies. |
| DB transaction key | Accepted block `blk.tx_hashes[i]` passed into `BlockchainDB::add_transaction()`. | Transaction data, output rows, spent-key insertion/removal identity. |

## State Machine

| Entry path | Representation state | Identity transition | Required gates before consensus acceptance | Verdict |
| --- | --- | --- | --- | --- |
| Ordinary txpool admission | Full transaction blob parsed with `parse_and_validate_tx_from_blob()`. | Full parser can calculate the ordinary full tx hash; `tx.pruned` is false. | Non-input consensus, fee/policy, key-image pool checks, then `Blockchain::check_tx_inputs()`. | No base/pruned object is introduced as a new txpool transaction. |
| Txpool extraction for block candidate | Stored metadata may mark `meta.pruned`; extraction parses base if pruned and returns stored `valid_input_verification_id`. | The extracted object is keyed by the txpool `id`; the carried verification ID remains only an input to block-time recheck. | Block admission calls `check_tx_inputs()` unless fixed historical fast-check applies. The verID is honored only after hard-fork/ring, spent-key, output lookup/unlock, and output-age gates rebuild the current mix ring. | Stored metadata cannot by itself validate a different representation. |
| Ordinary fluffy block supplement | `make_pool_supplement_from_block_entry(..., allow_pruned=false)` rejects entries carrying a non-null prunable hash. | Full tx blobs are parsed and recomputed txids must appear in the parsed block `tx_hashes` set. | Supplement data only feeds block validation; final block path still validates inputs and fees. | No pruned supplement reaches ordinary new-block proof verification. |
| Pruned historical/sync supplement | Pruned entries may be allowed only in pruned-sync contexts. | Base plus external prunable hash reconstructs a txid that must be listed in the block. | Pruned block acceptance is constrained by compiled/prevalidated block-hash area and nonzero block weights; novel tip blocks do not get this skip. | Historical representation asymmetry is bounded and not a novel acceptance route. |
| Block input check | Full or extracted transaction object with optional carried verID. | `make_input_verification_id(get_transaction_hash(tx), pubkeys)` recomputes over the current transaction hash and current dereferenced DB mix ring. | Current hard-fork, sorted input, spent-key, output existence/unlock, output age, and proof path. If no verID match, proof verification runs. | Cache reuse is exact to `(full tx hash, current mix ring)`. |
| RingCT proof path | v2 RingCT transaction after DB ring lookup. | No storage identity change occurs in proof verification. | Expansion helpers assert `!tx.pruned`; expanded mix ring and key images must match before non-semantic verification. | Pruned RingCT objects fail closed before proof success. |
| DB insertion | Accepted block transaction vector plus block `tx_hashes`. | Non-miner transaction `blk.tx_hashes[tx_i]` is passed as `tx_hash_ptr`; outputs use that same `tx_hash`. | Occurs after block validation reaches DB add path; spent keys and output rows are inserted under the accepted full txid. | DB identity is the block full txid, not a prefix/base/cache identity. |

## Consolidation Result

`F007` adds no distinct invariant beyond `F001` and `R4`. It repeats the same composed boundary:

1. full and base transaction parsing remain distinguishable through `tx.pruned`;
2. ordinary supplements reject pruned transaction entries;
3. any carried verification ID is recomputed from the current full transaction hash and current DB-dereferenced mix ring after current-chain gates;
4. pruned RingCT objects cannot pass ordinary proof expansion;
5. DB transaction, output, and spent-key state is keyed from the accepted block's full transaction hash.

The composed state model has no transition where a base/pruned representation validates under one identity and persists or spends under another. The result is duplicate/consolidated evidence, not a new candidate bug.
