# R3 - DB Duplicate Key-Image Atomicity Retest

- Timestamp: 2026-06-15T22:51:26Z
- Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Result: `confirm`

## Prior Claim

Prior claims A46, A53, B5, and B6 say same-block duplicate key images are fail-closed at the DB layer and that block commit side effects are atomic. The replay target is whether a block containing two transactions with the same key image can leave partial output, transaction, spent-key, block-height, hard-fork, or acceptance-side state after the block is rejected.

## Blind-Phase Match

GPT-5.5 independently found the same angle as blind H5, "DB Key-Image Commit Order Versus Block-Level Duplicate Handling". The blind verdict killed the candidate because `KEY_IMAGE_EXISTS` is thrown inside the active LMDB write/batch transaction and the block handler marks that batch unsuccessful before success-side state changes.

## Source Anchors

- `src/cryptonote_core/blockchain.cpp:4222-4233`: the in-block `check_for_double_spend` scan is commented out with the note that `db->add_block()` checks duplicate key images.
- `src/cryptonote_core/blockchain.cpp:4239-4261`: ordinary non-fast-check block validation still runs `check_tx_inputs` for each transaction before accumulating the fee and reaching DB insertion.
- `src/cryptonote_core/blockchain.cpp:4310-4331`: `m_db->add_block` is wrapped in `try`; `KEY_IMAGE_EXISTS` and other exceptions set `m_batch_success = false`, set `bvc.m_verifivation_failed = true`, return taken txs to the pool, and return `false`.
- `src/cryptonote_core/blockchain.cpp:4359-4395`: success-side state and notifications occur only after `m_db->add_block` returns successfully.
- `src/cryptonote_core/blockchain.cpp:4667-4679`: cleanup commits with `batch_stop()` only when `m_batch_success` is true; otherwise it calls `batch_abort()`.
- `src/cryptonote_core/blockchain.cpp:4891-4937` and `5238-5257`: incoming-block prepare paths open a DB batch and set `m_batch_success = true`.
- `src/cryptonote_core/cryptonote_core.cpp:1448-1484`: `handle_single_incoming_block` pairs `prepare_handle_incoming_block_no_preprocess()` with cleanup via a scope-leave handler.
- `src/blockchain_db/blockchain_db.cpp:182-248`: `BlockchainDB::add_transaction` inserts every `txin_to_key` key image with `add_spent_key` before transaction data and outputs.
- `src/blockchain_db/blockchain_db.cpp:250-307`: `BlockchainDB::add_block` adds the miner transaction, then every block transaction, then block metadata and hard-fork state.
- `src/blockchain_db/lmdb/db_lmdb.cpp:1259-1274`: `BlockchainLMDB::add_spent_key` uses `mdb_cursor_put(..., MDB_NODUPDATA)` and maps `MDB_KEYEXIST` to `KEY_IMAGE_EXISTS`.
- `src/blockchain_db/lmdb/db_lmdb.cpp:3851-3891`, `3931-3957`, and `3960-3980`: `batch_start` creates the LMDB write transaction, `batch_stop` commits it, and `batch_abort` explicitly aborts it.
- `src/blockchain_db/lmdb/db_lmdb.cpp:4131-4155`: the LMDB `add_block` wrapper delegates the whole block insertion to `BlockchainDB::add_block` under the active write context.

## Reachability Status

The DB duplicate path is reachable for a candidate block containing two otherwise valid non-coinbase transactions with the same `txin_to_key.k_image`. Before `m_db->add_block`, each transaction is checked against already-committed spent keys, but the candidate block's first duplicate key image has not yet been durably committed as accepted chain state.

The second duplicate reaches `BlockchainDB::add_transaction`, which calls `add_spent_key` before writing that transaction's tx data or outputs. If the first copy was inserted earlier in the same block insertion transaction, LMDB's duplicate insert returns `MDB_KEYEXIST` and `BlockchainLMDB::add_spent_key` throws `KEY_IMAGE_EXISTS`.

## Kill Criterion Tested

Kill the candidate if source trace shows the duplicate-key-image throw happens before success-side acceptance state, inside one active write/batch transaction, and all prior writes for the failed block are aborted rather than committed.

Upgrade to candidate bug only if a reachable path can commit any partial spent-key, output, tx, block metadata, hard-fork, height, or notification state after the duplicate block is rejected.

## Reasoning

1. The commented in-memory duplicate scan means the DB duplicate backstop is intentionally part of the reachable validation path.
2. `BlockchainDB::add_transaction` writes key images before transaction data and outputs. For the second duplicate transaction, `KEY_IMAGE_EXISTS` fires at the earliest write step for that transaction.
3. Earlier writes from the miner transaction and prior block transactions are still within the active LMDB batch opened by the incoming-block prepare path.
4. `handle_block_to_main_chain` catches `KEY_IMAGE_EXISTS`, marks `m_batch_success = false`, marks verification failed, returns pool transactions, and returns before setting `m_added_to_main_chain`, incrementing `m_sync_counter`, notifying txpool/miner/block observers, or changing RandomX seed state.
5. Cleanup gates the commit solely on `m_batch_success`; after this catch it calls `batch_abort`, and `batch_abort` calls `m_write_batch_txn->abort()`.
6. `BlockchainDB::add_block` writes block metadata and hard-fork state only after all transactions have been added. A duplicate key image in the transaction loop therefore fails before those later metadata calls, and the surrounding batch abort also covers any prior writes.
7. A generic DB exception on this insertion path has the same `m_batch_success = false` handling, matching the broader A53 fail-closed error-channel claim.

## Result

`confirm`: the prior clean-negative result is confirmed. Same-block duplicate key images can reach DB insertion, but the duplicate throws inside the active LMDB write/batch transaction; the block handler marks the batch unsuccessful; cleanup aborts the transaction; and success-side acceptance state is not reached.

No credible consensus inflation or de-facto double-spend candidate appeared.

## Follow-Up

No candidate-bug follow-up. The remaining replay value is to continue with R4, the pruned/base transaction boundary, because it covers a different representation and fast-check surface.
