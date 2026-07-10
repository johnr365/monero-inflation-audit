# G154 Durable-State Invariant Model

## Scope

This is a non-exploit deterministic model for the Campaign C consolidation question:
whether LMDB batch rollback, duplicate key-image insertion, and output readback can be
represented as one durable-state invariant for rejected blocks and reorgs.

Source truth: `gpt-5.5-retest/source/monero-clean` at
`101e607139dd26e1b58006ac1d4b9c86b8c7c418`.

## Durable State Set

For an accepted block height `h`, the spendable durable state is modeled as:

`D(h) = {B, BI, BH, TX, TXO, OA, OT, SK, HF}`

Where:

- `B`: block blob row.
- `BI`: block-info row, including cumulative generated coins and RCT count.
- `BH`: block-hash to height row.
- `TX`: transaction/pruned/prunable rows and tx identity rows.
- `TXO`: transaction to amount-output-index vector.
- `OA`: amount-bucket output rows, the spend-time source of public key,
  commitment, unlock time, and height.
- `OT`: global output-id to transaction/local-index rows.
- `SK`: spent key-image rows.
- `HF`: hard-fork version rows.

The rejected-block invariant is:

`Reject(add_block(x)) => durable(D_after) == durable(D_before)`

The accepted-pop invariant is:

`Success(pop_top_block()) => durable(D_after) == durable(D_before_top_block)`

The failed-pop invariant is:

`Failure(pop_top_block()) => durable(D_after) == durable(D_before)`

## Add-Block Transition

Incoming block handling starts exactly one LMDB batch before DB insertion:

- `Blockchain::prepare_handle_incoming_blocks()` calls `batch_start()` and sets
  `m_batch_success = true`.
- `Blockchain::prepare_handle_incoming_block_no_preprocess()` does the same for the
  single-block path.
- `BlockchainLMDB::batch_start()` creates one write transaction and assigns it to
  `m_write_txn`.
- `TXN_PREFIX` reuses `m_write_txn` while `m_batch_active` is true, and local
  `TXN_POSTFIX_SUCCESS` commits only outside batch mode.

`BlockchainDB::add_block()` inserts state in this order:

1. miner transaction;
2. ordinary block transactions;
3. block metadata;
4. hard-fork metadata.

`BlockchainDB::add_transaction()` inserts state in this order:

1. spent key images;
2. transaction data;
3. outputs;
4. transaction amount-output-index vector.

`BlockchainLMDB::add_output()` writes `OT` before `OA`, so there is an internal
two-table partial-write point. This is still inside the active batch transaction.

Commit is gated only by `m_batch_success`:

- DB insertion `KEY_IMAGE_EXISTS` and generic exceptions in
  `Blockchain::handle_block_to_main_chain()` set `m_batch_success = false`.
- `Blockchain::cleanup_handle_incoming_blocks()` calls `batch_stop()` only when
  `m_batch_success` is still true.
- Otherwise cleanup calls `batch_abort()`, which aborts the active LMDB write
  transaction and clears batch state.

Therefore no rejected-block path reviewed durably preserves a proper subset of
`SK`, `TX`, `OT`, `OA`, `TXO`, `B`, `BI`, `BH`, or `HF`.

## Duplicate Key-Image Transition

The block-local duplicate key-image scan in `handle_block_to_main_chain()` is inactive;
the active duplicate check is at DB insertion.

State transition:

1. First occurrence of a key image in the active batch may insert `SK(k)`.
2. A second occurrence of `k`, either same block or already durable, reaches
   `BlockchainLMDB::add_spent_key()`.
3. `MDB_NODUPDATA` returns `MDB_KEYEXIST`.
4. `add_spent_key()` throws `KEY_IMAGE_EXISTS`.
5. `handle_block_to_main_chain()` sets `m_batch_success = false`.
6. Cleanup aborts the whole batch.

This means duplicate detection can be later than validation-local scanning, but it is
still before durable commit and before success-side chain notification/state.

## Output Readback Transition

Spend-time output lookup reads from `OA`, not from attacker-supplied transaction data:

- `BlockchainLMDB::get_output_key(amount, offsets, outputs, allow_partial)` looks up
  exact amount-bucket rows.
- amount-zero rows return stored commitments;
- nonzero rows reconstruct deterministic `rct::zeroCommit(amount)`;
- `Blockchain::scan_outputkeys_for_indexes()` rejects when the returned output count is
  shorter than the requested absolute-offset count.

Thus a rejected add-block cannot create a durable partial `OT`/`OA` pair, and a missing
`OA` row during spend validation is fail-closed rather than re-paired with `OT` or
transaction-local material.

## Reorg/Pop Transition

`Blockchain::pop_blocks()` starts a batch across top-block removal and aborts that batch
on exception. `BlockchainLMDB::pop_block()` also uses a write transaction and aborts on
exception.

`BlockchainDB::pop_block()` removes:

1. block metadata;
2. non-miner transactions in reverse block order;
3. miner transaction.

`BlockchainDB::remove_transaction()` removes spent key images before transaction data
and outputs. `remove_tx_outputs()` loads the saved `TXO` vector and calls
`remove_output()` for each output. `remove_output()` requires `OA`, extracts `output_id`,
requires the paired `OT` row, then deletes both. Missing paired rows throw, causing the
pop transaction to abort rather than committing a half-detach.

The key-image order is safe for accepted blocks because accepted state cannot contain two
transactions with the same key image: the second insert would have failed before commit.

## Consensus-Relevant Conclusion

The composed invariant is:

For consensus-reachable block add and pop paths, key-image state, transaction identity,
output metadata/readback rows, block metadata, and hard-fork metadata share a single
durability boundary. Rejected block insertion aborts all partial writes; successful pop
removes exactly accepted state; failed pop aborts without durable partial detach.

This model is a clean-negative consolidation of C001, C002, and C003. It does not expose
a consensus inflation or de-facto double-spend candidate. Remaining value is regression
or hardening harness coverage for the invariant, already represented by later focused
queue work.
