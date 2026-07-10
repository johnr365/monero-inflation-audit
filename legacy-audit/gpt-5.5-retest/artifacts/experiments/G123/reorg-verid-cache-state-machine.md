# G123 Reorg VerID Cache State Machine

## Scope

Local-only deterministic state model for F004:

- reorg pop / rollback;
- retained `valid_input_verification_id`;
- spent-key removal;
- output lookup removal and re-read;
- scan-table and txpool cache invalidation.

No transaction, block, wallet, network, mining, or sync artifact was constructed.

## State Transitions

| Step | Durable DB state | In-memory/cache state | Consensus gate before acceptance | Kill criterion |
| --- | --- | --- | --- | --- |
| Accepted block before pop | Spent keys, transaction rows, output amount rows, output global rows, block metadata are present. | Txpool cache may contain unrelated entries; scan table may exist only for current incoming handling. | Already accepted block state. | Baseline only. |
| `pop_block_from_blockchain()` enters DB pop | `BlockchainLMDB::pop_block()` opens one write transaction and calls base `BlockchainDB::pop_block()`. | No new trust yet. | Pop aborts on exception. | Partial committed rollback would be needed. |
| Transaction removal during pop | `remove_transaction()` removes key images, then transaction data; LMDB output removal requires amount-bucket and global-output rows. | Popped tx object is returned from DB for possible txpool re-add. | Missing output-pair state throws inside the active write transaction. | Spent-key removal without matching output removal would be needed. |
| Popped non-pruned tx returned to pool | After DB pop, rings are dereferenced through `scan_outputkeys_for_indexes()` and `make_input_verification_id(tx_hash, ring)` is stored if lookup succeeds. | `relay_method::block` metadata may carry the retained verID. | VerID is built from post-pop current output lookup. | A stale pre-pop ring would need to be trusted. |
| Chain-decrement invalidation | Durable pop has committed. | `m_blocks_longhash_table` and `m_scan_table` are cleared; `tx_pool.on_blockchain_dec()` clears `m_input_cache` and `m_parsed_tx_cache`. | Txpool input cache is skipped for kept-by-block re-adds and not used for block inclusion. | A stale scan/input/parsed cache would need to survive into block consensus. |
| Candidate block later includes tx | DB contains current-chain spent keys and output rows. | `take_tx()` can pass the retained verID to block admission. | `Blockchain::check_tx_inputs()` checks hard-fork/ring policy, DB key-image spent state, current output lookup, and output age before comparing the verID. | A verID hit before current spendability checks would be needed. |
| VerID comparison | Current dereferenced ring is in `pubkeys`. | Supplied verID is compared with `make_input_verification_id(current_tx_hash, current_pubkeys)`. | Match skips only proof verification for the same transaction hash and current dereferenced ring; mismatch falls back to proof verification. | A different current ring or tx hash would need to collide or be accepted before lookup. |

## Consolidation Verdict

F004 is fully subsumed by the C004/C010/C016/C022 detach and output-lookup evidence plus the D006/D009 cache and verification-ID evidence.

The composed state machine does not add a distinct reorg/cache/spendability invariant. The only retained metadata, `valid_input_verification_id`, is recomputed from current DB output material after current key-image, output-existence, output-age, and hard-fork gates. Durable rollback does not expose a separate spent-key-only commit point, and in-memory lookup caches are cleared on chain decrement and cleanup.

Candidate-bug status: none.
