# T-COINBASE — Coinbase commitment → FCMP++ leaf (get_commitment routing)

**Verdict: REFUTED — Phase-A static.** Every coinbase (and v1) output's leaf commitment is the
verifier-recomputed `rct::zeroCommitVartime(amount) = amount·H + 1·G`, keyed on the **plaintext**
`tx_out.amount` (which is emission-capped) with **no blinding freedom** — on every build path (live
consensus, DB store, import, migrate, and the query/path-resolution reconstruction). A coinbase
**never** routes to the `outPk.mask` branch (structurally guarded by `!is_coinbase`), and coinbase
is forced `RCTTypeNull` so there is no `outPk` to leak. No inflated/garbage commitment reaches the
tree.

Pins: FORK `8ed2f78`.

---

## Risk hypothesis (from the plan)

(1) v2-coinbase might hit the `outPk.mask` branch (coinbase `outPk` unpopulated → garbage commitment
into the leaf); (2) `transparent_amount_commitments` is a new caller-controlled trust boundary that
could feed an inflated commitment. Kill criterion: show every coinbase/v1 output's leaf commitment
is `zeroCommitVartime(amount)` on the consensus-capped plaintext amount on every build path (live,
import, migrate).

## (1) Coinbase never hits the outPk branch

`get_commitment` (`cryptonote_format_utils.cpp:1113-1133`):
```
if (tx.version >= 2 && !cryptonote::is_coinbase(tx)) { c_out = outPk.at(o_idx).mask; return; }
// tx v1 OR miner tx → c_out = transparent_amount_commitments[ tx.vout[o_idx].amount ]
```
The `outPk.mask` branch is gated by `!is_coinbase(tx)`. `is_coinbase` is structural (`vin[0]` is
`txin_gen`), enforced for miner txs at `blockchain.cpp:1414-1415`. So a coinbase always falls
through to the precomputed-map lookup. Moreover, v2 coinbase is forced `RCTTypeNull`
(`blockchain.cpp:1419-1421`, `HF_VERSION_REJECT_SIGS_IN_COINBASE`), so `outPk` is empty — the map
path is mandatory, and the value is plaintext in `tx_out.amount`.

## (2) The map is a deterministic memoization, not an attacker knob

`collect_transparent_amount_commitments` (`tx_verification_utils.cpp:506-525`): for every v1/coinbase
output, `map[amount] = rct::zeroCommitVartime(amount)`. The value is a pure function of the plaintext
amount with the blinding factor fixed to **1** — the attacker controls only `tx_out.amount`, which is
independently bounded by the emission/reward cap in `validate_miner_transaction`
(`blockchain.cpp:1463-…`, sum of plaintext `tx_out.amount` ≤ `base_reward + fee`). No blinding
freedom ⇒ no commitment to a value different from the (capped) declared amount.

## Identical formula on every build/store path

| path | site | formula |
|---|---|---|
| live consensus (map build) | `tx_verification_utils.cpp:523` | `zeroCommitVartime(amount)` |
| live block store (leaf) | `blockchain_db.cpp:233-241` (coinbase reads map by orig amount, then zeroes the **output-record** amount only) | map = `zeroCommitVartime` |
| live tree grow / query | `db_lmdb.cpp:1740-1748` | `amount==0 → outPk.mask` (hidden RCT); else `zeroCommitVartime(amount)` |
| import | `blockchain_import.cpp:492-499` (`collect_transparent_amount_commitments`) | `zeroCommitVartime(amount)` |
| migrate / rebuild | `db_lmdb.cpp:4767, 5532, 7266` | `zeroCommitVartime(amount)` |

Crucial consistency check on the query/reconstruction path (`get_unified_output_by_id`,
`db_lmdb.cpp:1702-1755`): it reads `get_pruned_tx` — the **original** tx blob, whose coinbase
`vout.amount` is intact (the `vout.amount = 0` at `blockchain_db.cpp:239` mutates only the
output-table record, not the stored blob). So `out.amount != 0` for coinbase ⇒ the
`zeroCommitVartime(out.amount)` branch — matching the consensus build. The `amount==0 → outPk.mask`
branch is only for genuine hidden-RCT outputs (populated `outPk`); a coinbase never lands there.

## Benign fail-closed edge

A hypothetical coinbase output with `amount == 0` would route to `outPk.at(...).mask` at
`db_lmdb.cpp:1742`, which on `RCTTypeNull` (empty `outPk`) throws → DB error / abort. That is
fail-closed (denial, not money) and coinbase reward outputs are non-zero in practice. Not an
inflation path.

## Conclusion

Coinbase leaf commitments are deterministic, verifier-recomputed `amount·H + G` on the capped
plaintext amount, identical across live/import/migrate/query. The `outPk.mask` garbage-commitment
hypothesis is structurally impossible for coinbase, and the map exposes no blinding freedom.
T-COINBASE killed. (Overlaps T-CURVETREE-DB on offline-vs-live tree faithfulness — the formula
identity shown here is the shared core.)

## Anchors

- `src/cryptonote_basic/cryptonote_format_utils.cpp:1113-1133` (`get_commitment`, `!is_coinbase` guard).
- `src/cryptonote_core/blockchain.cpp:1414-1421` (coinbase structural + `RCTTypeNull`),
  `:1463-…` (emission cap), `:2191`/`:4625` (live map build).
- `src/cryptonote_core/tx_verification_utils.cpp:506-525` (`collect_transparent_amount_commitments`).
- `src/blockchain_db/blockchain_db.cpp:229-248` (leaf store; coinbase output-amount zeroing).
- `src/blockchain_db/lmdb/db_lmdb.cpp:1702-1755` (query reconstruction), `:4767,5532,7266` (migrate).
- `src/blockchain_utilities/blockchain_import.cpp:492-499` (import build).
