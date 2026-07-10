# G122 Fast-Check, Fee Metadata, And Reward Model

## Scope

Local-only deterministic model. No transaction blobs, block blobs, wallets, mining,
network sync, or live-network inputs were used.

Question: whether F003 adds a distinct fast-check / txpool fee-weight metadata /
reward-validation invariant beyond H6/A002/A008/E002.

## Consensus Surfaces

| Surface | Source value for fee | Source value for weight | Shortcut allowed | Reward gate reached? | Kill condition |
| --- | --- | --- | --- | --- | --- |
| Block supplement, unpruned transaction | `get_tx_fee(tx)` after parsed supplement lookup | `get_transaction_weight(tx, txblob.size())` | None for fee or weight | Yes, after accumulation | Cannot claim miner output above `get_block_reward(... cumulative_block_weight ...) + fee_summary`. |
| Txpool transaction selected by txid | `meta.fee`, set by `tx_memory_pool::add_tx()` from `get_tx_fee(tx)` | `meta.weight`, supplied by caller or wrapper from `get_transaction_weight(tx, blob.size())` | `valid_input_verification_id` can skip proof work only inside input checking | Yes, after accumulation | Metadata influences block weight and fee, but not the later equality/overflow reward comparison. |
| Per-block fast-check historical block | Same block loop still accumulates fee from pool or supplement | Same block loop accumulates weight unless pruned historical branch applies | Non-input and input tx checks can be skipped only for matching prevalidated block hash | Yes | Fast-check does not skip `prevalidate_miner_transaction()` or `validate_miner_transaction()`. |
| Pruned transaction in historical fast-check window | Fee is still from parsed base metadata path available to block processing | `cumulative_block_weight` is replaced by the prevalidated table weight | Requires nonzero `m_blocks_hash_check[height].second` bound by hash-of-hashes weight check | Yes | Missing or unbound historical weight rejects before reward validation. |

## Invariant

All reviewed paths join at:

1. `prevalidate_miner_transaction()`: coinbase height, unlock time, output type, and
   miner-output overflow gate.
2. Block transaction loop: `fee_summary += fee` and
   `cumulative_block_weight += tx_weight`, or a prevalidated historical pruned
   block weight is substituted.
3. `validate_miner_transaction()`: recomputes `base_reward` from the accepted
   cumulative block weight and compares miner outputs against `base_reward + fee`.

Therefore, the only accepted fee/weight tuples are:

- parsed transaction fee/weight from the block supplement;
- txpool metadata derived from the same parsed transaction on pool insertion;
- fixed historical block weights admitted by compiled hash-of-hashes validation.

None is a path that accepts a miner transaction under one fee/weight model while
storing or validating the block under another.

## Result

F003 is duplicate/consolidated evidence rather than a distinct new invariant.
A002/A008 cover validator-time reward recomputation from accepted cumulative
weight, E002 covers fixed historical fast-check binding, and F003 only composes
those with txpool metadata provenance.

Candidate-bug status: none.
