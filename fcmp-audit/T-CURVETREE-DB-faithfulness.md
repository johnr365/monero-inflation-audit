# T-CURVETREE-DB — Curve-tree DB faithfulness, path resolution, reorg trim

**Verdict: REFUTED — Phase-A static.** Consensus verification never depends on path resolution
(those functions have zero consensus callers — RPC/wallet only), and any tree-build/trim/off-by-one
divergence yields a deterministically-wrong root that fails the block-header root binding → block
rejected (fail-closed). Defects here are confined to **wallet availability**, not inflation.

Pins: FORK `8ed2f78`.

---

## Risk hypothesis (from the plan)

A wrong/missing leaf, a faulty reorg trim, or an off-by-one height attribution could let an output be
provable that should not be, or unlock early → spend-authorization gap. Kill criterion: show consensus
verification never depends on path resolution, and the block-header root binding rejects any divergent
tree.

## Consensus reads the root directly; path resolution has no consensus callers

- The consensus verifier resolves the membership reference via `get_fcmp_tx_tree_root`
  (`blockchain.cpp:98-114`) → `db->get_tree_root_at_blk_idx(reference_block, root_out)`, which reads
  the root straight from the stored `tree_edges` at the reference block. It also re-checks
  `tx.n_tree_layers == n_tree_layers` (`:114`).
- The path-resolution functions `get_path_by_unified_id` / `find_leaf_idx_by_unified_id_bounded_search`
  have **zero** consensus callers: the only callers are RPC `on_get_path_by_unified_id_bin`
  (`core_rpc_server.cpp:1170`) and `wallet2.cpp:2084` (over HTTP). A defect there breaks *wallet
  spendability* (fail-closed — denial of spend), not consensus acceptance, and cannot mint money.

## Block-header root binding rejects any divergent tree (fail-closed)

On block add (`blockchain.cpp:4595-4601`):
```
const uint8_t n_tree_layers = m_db->get_tree_root_at_blk_idx(expected_tree_tip_block_idx, fcmp_pp_tree_root);
if (bl.fcmp_pp_n_tree_layers != n_tree_layers || bl.fcmp_pp_tree_root != fcmp_pp_tree_root) {
  MERROR_VER("Block ... used incorrect FCMP++ n tree layers or tree root"); /* reject */
}
```
The node computes the root from its **own** deterministically-built tree and rejects the block if the
miner-claimed `fcmp_pp_tree_root`/`n_tree_layers` differ. A tree-build defect (wrong/missing leaf,
off-by-one) produces a different root on every honest node → either the block's claimed root is wrong
(rejected) or all nodes agree on the same (correct) deterministic tree. There is no attacker lever:
the tree is a pure function of the accepted block outputs, not a wire input. Alt chains can't even
build the tree (`:1755`) so they don't bypass this.

## Reorg / off-by-one

- Reorg: the tree is trimmed on every block pop (`remove_block` → `trim_block`) and rebuilt from
  snapshotted edges; the root binding re-validates on re-add. (A33 established.)
- Maturity / "early referenceable root": output existence+maturity is structural — the membership
  reference is the root at `reference_block`, which includes only outputs up to that block, and
  maturity is the `last_locked_block` attribution. An off-by-one would change the deterministic root
  identically on all nodes (consensus-visible), and is bounded by the same root binding; it cannot
  selectively let one attacker prove an immature/nonexistent output while others reject.

## Residual (overlaps, already covered)

The leaf COMMITMENT inserted equals the range-proved/balance-checked commitment on every path:
non-coinbase RCT = `outPk.mask` (BP+ range-proved + balance-checked, T2/I4); coinbase/v1 =
verifier-recomputed `zeroCommitVartime(amount)` (**T-COINBASE**, refuted). No separate residual here.

## Conclusion

Consensus acceptance depends only on the DB-sourced root (read from edges) + the block-header root
binding, never on path resolution; tree defects are deterministic and fail-closed (rejection or
denial-of-spend), never inflationary. T-CURVETREE-DB killed for inflation/double-spend.

## Anchors

- `src/cryptonote_core/blockchain.cpp:98-114` (`get_fcmp_tx_tree_root` → `get_tree_root_at_blk_idx`),
  `:4595-4601` (block-header root binding, fail-closed), `:1755` (alt chains can't build tree).
- `src/rpc/core_rpc_server.cpp:1170`, `src/wallet/wallet2.cpp:2084` (the only path-resolution
  callers — non-consensus).
- `src/blockchain_db/lmdb/db_lmdb.cpp` path resolution + grow/trim; reorg `remove_block→trim_block`.
- Cross-ref: T2 / T-COINBASE (leaf commitment), A33/A46/A52 (regression matrix).
