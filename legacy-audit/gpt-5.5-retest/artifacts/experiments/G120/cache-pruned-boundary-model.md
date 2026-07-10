# G120 Cache And Pruned Transaction Boundary Model

Source commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`

Question: can F001's verification-ID plus full-txid storage invariant be consolidated without constructing transaction artifacts?

## State Matrix

| Boundary | Input state | Required binding before acceptance | Fail-closed condition | Subsumed by |
| --- | --- | --- | --- | --- |
| Full parse | Full tx blob | Full serializer expands unpruned tx and calculates full txid | malformed or non-expanded tx rejects before storage | B002/R4 |
| Base/pruned parse | Base blob plus external prunable hash | `get_pruned_transaction_hash()` reconstructs the block full txid only for membership checking | direct full hash refuses `tx.pruned`; missing proof bytes are not verified | B002/R4 |
| Ordinary fluffy supplement | Block tx entry | Entry txid must be in parsed block `tx_hashes`; pruned entries are disallowed | non-null `prunable_hash` rejects with `allow_pruned=false` | R4/F001 |
| Txpool-to-block bridge | Stored blob, `meta.pruned`, optional verID | Block validation reparses according to `meta.pruned` and calls `check_tx_inputs()` | pruned RingCT object reaches proof path and fails before proof success | R4/F001 |
| Verification-ID hit | Parsed tx and current DB-resolved ring | `make_input_verification_id(full_tx_hash, dereferenced_mix_ring)` must match | current hard-fork, spent-key, output lookup, unlock, age, and ring gates run first | D003/D009 |
| DB insertion | Accepted block tx and block `tx_hashes[i]` | `BlockchainDB::add_transactions()` passes the block full txid into `add_transaction()` | storage identity is not recalculated from a base/prefix representation | B002/F001 |

## Consolidation Verdict

F001 is fully subsumed as a cross-surface composition of R4/B002 and D003/D009:

- R4/B002 kill the representation side: base/pruned parsing can reconstruct a block full txid from base plus prunable hash, but ordinary new-block supplement paths reject pruned tx entries, direct full hash calculation refuses pruned objects, and pruned RingCT proof paths fail closed.
- D003/D009 kill the cache side: a carried `valid_input_verification_id` skips only proof work for the same full transaction hash and same current dereferenced mix ring after current-chain gates have already run.
- F001 adds the useful composed storage observation that DB transaction and output rows are keyed by the block full txid, so no separate base, prefix, or pruned identity becomes spendable after validation.

No transaction artifact is needed for this model because every transition is an identity or state-machine boundary in source: representation parse, txid membership, current-ring cache key, and DB full-txid storage.

Candidate-bug status: none.
