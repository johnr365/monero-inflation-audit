# consensus-delta.md — FCMP++ block/tx ACCEPT-or-REJECT path delta (BASE → FORK)

Scope: the consensus decision points (block & tx accept/reject) that changed between
BASE = `230de379498039b5ca229ab80d4dd04812bb33cd` and
FORK = `8ed2f782517db08bd6069517b7dcc2959b816e69` (v0.19.0.0-beta.2.0, FCMP++).

All file:line citations are at FORK in the read worktree `$STAGING/monero-fcmp`.
SAFETY: read-only analysis. Key-image / unified-spent-set facts are taken from
`cross-scheme-spent-set.md` (INSPECTION TARGET #1 = CLOSED) and are **not re-derived** here.

This document maps the accept/reject pipeline; it does not re-state per-file deltas already
catalogued in `diff-base.md` / the MAP JSON. It exists to make the *control flow* of a
block/tx decision auditable end-to-end, and to flag **TARGET #2 (mixed-tx balance/commitment
summation)** at the exact line it fires.

---

## 0. Pipeline overview (where each decision lives)

A tx is accepted into a block via two distinct phases (unchanged structure, new branches):

1. **Non-input consensus (NIC)** — structural / semantic, no chain state required.
   `cryptonote::ver_non_input_consensus()` → `ver_non_input_consensus_templated()`
   in `src/cryptonote_core/tx_verification_utils.cpp`. Runs: version gate, output-type gate,
   reject_* rules, FCMP++ layout canonicality, **Pedersen balance + BP+ range proofs**
   (`ver_mixed_rct_semantics` → `verRctSemanticsSimple`), torsion check.
2. **Input proofs** — requires chain state (spent_keys table, curve-tree root).
   `Blockchain::check_tx_inputs()` in `src/cryptonote_core/blockchain.cpp` →
   per-scheme: ring path `ver_input_proofs_rings` (CLSAG) vs FCMP path `ver_input_proofs_fcmps`
   → `fcmp_pp::verify()` (membership + SAL + linking-tag).

Block-level: `prevalidate_miner_transaction` / `validate_miner_transaction` (emission),
`handle_block_to_main_chain` (batched FCMP proof verify + tree advance), and the
block-content-hash binding of the FCMP tree root.

---

## 1. HF17 gates (HF_VERSION_FCMP_PLUS_PLUS / HF_VERSION_CARROT == 17)

All new behavior is gated on HF17. Constants in `src/cryptonote_config.h`:
`HF_VERSION_FCMP_PLUS_PLUS=17`, `HF_VERSION_CARROT=17`, plus the four REJECT_* constants and
`HF_VERSION_2026_SCALING=17`, `MAX_HF_VERSION=18`. HF schedule rows in
`src/hardforks/hardforks.cpp` (mainnet v17/v18 are **mock heights 2689609/2689610** — flagged
in MAP `consensus_misc`; a deployment-gating risk, not a crypto bypass).

Decision points that branch on the HF version:

| Gate | file:line (FORK) | What changed vs BASE | Reject if |
|---|---|---|---|
| RCT type accept ceiling | `cryptonote_format_utils.cpp:591` | `tx.rct_signatures.type <= RCTTypeFcmpPlusPlus` (was `<= RCTTypeBulletproofPlus`) | type byte > 7 |
| Output-type ↔ proof-type binding | `cryptonote_format_utils.cpp:1186-1201` (`check_output_types`) | NEW at hf==17: `txout_to_carrot_v1 ⇔ RCTTypeFcmpPlusPlus` AND `txout_to_tagged_key ⇔ RCTTypeBulletproofPlus`, **non-coinbase only** (`hf==CARROT && !is_coinbase`, line 1197) | output type / proof type mismatch |
| Tx version window | `tx_verification_utils.cpp:323-324` (`get_minimum/maximum_transaction_version`) | inline min/max gate refactored into helpers; now also enforces a MIN version | version < min or > max |
| Tx weight cap | `tx_verification_utils.cpp:569-571` | adds `FCMP_PLUS_PLUS_MAX_TX_WEIGHT` cap; `static_assert(MAX_HF_VERSION==18)` reminder | non-coinbase weight > cap |

### New REJECT_* rules (all == HF17, all *add* rejections — none remove a check)

| Rule | file:line (FORK) | Rejects |
|---|---|---|
| REJECT_UNLOCK_TIME | `tx_verification_utils.cpp:349-352` | any tx with `tx.unlock_time != 0` at hf≥17 |
| REJECT_UNMIXABLE_V1 | `tx_verification_utils.cpp:605-613` | v1 (unmixable) tx versions at hf≥17 (tightens min-version) |
| REJECT_LARGE_EXTRA | `blockchain.cpp:1445` (`prevalidate_miner_transaction`) | coinbase with oversized `tx_extra` |
| REJECT_MANY_MINER_OUTPUTS | `blockchain.cpp:1453` | coinbase output count over `FCMP_PLUS_PLUS_MAX_MINER_OUTPUTS=10000` |

These are pure tightenings; they cannot, by themselves, open an inflation path. They are noted
so the audit knows the accept-surface at HF17 is *narrower* than BASE for legacy-shaped txs.

---

## 2. RCTTypeFcmpPlusPlus verification path (the core accept change)

The new type **rides the bulletproof_plus dispatch** because
`is_rct_bulletproof_plus(RCTTypeFcmpPlusPlus)==true` and `is_rct_simple(...)==true`
(`rctTypes.cpp`). Consequence: the legacy balance + range-proof machinery in
`verRctSemanticsSimple` runs for FCMP++ **unchanged**, while the *input* proof is swapped.

### 2a. Signing-hash domain separation
`get_pre_mlsag_hash` (`rctSigs.cpp:630-633`): for `RCTTypeFcmpPlusPlus` it does `goto done`,
so the SAL signing hash = `H(message, H(rctsig_base))` (2 elements, BP+ range proofs **not**
hashed in). `rctsig_base` still covers pseudoOuts, outPk.mask, txnFee, ecdhInfo. Range proofs
are bound only by independent BP+ verification (§2c), not by the spend proof. This is by design
(see MAP ringct finding rank MEDIUM) — the binding that matters for balance is
`V[i] == 8·outPk.mask[i]` enforced inside `verBulletproofPlus`.

### 2b. Input proof (replaces CLSAG)
`verRctNonSemanticsSimple` (`rctSigs.cpp:1510`): asserts `is_rct_simple` (1515); for FCMP++
asserts `rv.type==RCTTypeFcmpPlusPlus` (1524) and **early-returns through**
`fcmp_pp::verify(message, fcmp_pp_proof, n_tree_layers, tree_root, pseudo_outs, key_images)`
at `rctSigs.cpp:1532`, instead of CLSAG verification. The same `fcmp_pp::verify` is the batch
unit at `rctSigs.cpp:1774/1781` (`batchVerifyFcmpPpProofs`).
`tree_root` and `key_images` come from `rv.p.fcmp_ver_helper_data`, which is **not serialized**
and is populated by `expand_fcmp_pp_tx()` — if expansion is skipped, tree_root is null
(MAP ringct finding, MEDIUM: confirm `fcmp_pp::verify` rejects null root; this is the
"fast-check skip" concern in §5).

The actual key-image binding (L = x·Hp(O), unified spent set, invariant across schemes) is
**established and CLOSED in `cross-scheme-spent-set.md`** — not re-derived here.

### 2c. Balance + range proof — ★ TARGET #2 ★
`verRctSemanticsSimple` (`rctSigs.cpp:1379-1444`):

- BP+ verification runs because `bulletproof_plus = is_rct_bulletproof_plus(rv.type)` is true
  for FCMP++ (`rctSigs.cpp:1379`, `:1426`). Output count check at `1382-1386` with the FCMP++
  branch at `1386`.
- **The Pedersen balance equality** is the unconditional check at `rctSigs.cpp:1438-1442`:
  ```
  key sumPseudoOuts = addKeys(pseudoOuts);            // 1438
  ... equalKeys(sumPseudoOuts, sumOutpks)             // 1442  → reject if unequal
  ```
  `sumOutpks` includes `txnFee·H`. This fires for FCMP++ because the type is classified
  simple/bp+. **This single line is the only C++ balance enforcement for mixed/FCMP++ txs.**

**TARGET #2 flag.** Inflation in this scheme requires that the `pseudoOuts` summed at
`rctSigs.cpp:1438` are the *same bytes* bound by the membership proof. Per
the monero-oxide layer (MAP `monero-oxide-rust`): SAL does **not** constrain `C_tilde`;
amount/balance is split between (a) FCMP `first_layer` binding `C` into the leaf tuple and
(b) this C++ sum check. `C_tilde` is **not serialized in the proof** — it is re-injected from
`pseudoOuts` at `fcmp_pp_types.cpp:315`. So the open inflation question is end-to-end:
> is the `rv.p.pseudoOuts` vector consumed by `equalKeys` (`rctSigs.cpp:1442`) byte-identical
> to the `C_tilde` fed into `fcmps::Input::new` inside `fcmp_pp::verify`?
This is the top-ranked active hunt. The C++ side appears to route the same `rv.p.pseudoOuts`
through `rct2pt` into `pseudo_outs` for `fcmp_pp::verify` (`rctSigs.cpp:1532`), but the
binding must be confirmed across the FFI into monero-oxide (`fcmp_pp_types.cpp:315` ↔
`monero-oxide/ringct/fcmp++/src/lib.rs:261-263`). **Not yet closed.**

### 2d. Post-expansion sanity
`check_fcmp_pp_expanded_tx` (`tx_verification_utils.cpp:53`, called at `:195`): asserts
mixRing/CLSAGs/MGs/rangeSigs emptiness, tree_root set, `pseudoOuts.size()==vin.size()==
key_images.size()`, per-input key-image match. `is_canonical_fcmp_plus_plus_layout`
(`:286`, invoked from `ver_mixed_rct_semantics` at `:814`) enforces structural size:
`reference_block>0`, `0 < n_tree_layers ≤ FCMP_PLUS_PLUS_MAX_LAYERS(12)`, input/output
bounds, exact proof blob size. These are the structural gates that must hold *before* the
type-classified balance/proof checks are trusted.

---

## 3. DB migration (curve-tree build / spent_keys)

`src/blockchain_db/lmdb/db_lmdb.cpp`: `#define VERSION 6` (`:62`, was 5) triggers
`migrate_5_6()` (`:7096`, dispatched at `:7450`). The migration:
- iterates existing outputs, computes last-locked-block, populates `locked_outputs` and
  `timelocked_outputs`, then drives `advance_tree` block-by-block (`:7393`) to bootstrap the
  initial curve tree for the pre-FCMP++ chain segment.
- Commitment for transparent/coinbase/v1 outputs derived via `zeroCommitVartime` (renamed from
  `zeroCommit`, algebraically `1·G + amount·H`; MAP removed-checks-pass: value unchanged).

**spent_keys is NOT migrated or schema-changed.** Per `cross-scheme-spent-set.md`, the FCMP++
linking tag *is* the legacy key image, written to the same `spent_keys` LMDB table via
`add_spent_key` (`MDB_NODUPDATA` → `KEY_IMAGE_EXISTS` guard preserved byte-for-byte; MAP
blockchain_db removed-checks-pass). The double-spend guard is therefore identical across
schemes — this is the CLOSED Target #1 fact and is not re-audited here.

Migration findings already logged (MAP blockchain_db, all NON-inflation): `MDB_NEXT_MULTIPLE`
first-entry skip (`get_outs_at_last_locked_block_idx`), `MDB_NODUPDATA` dedup gap, and the
`add_block` return-value semantics change (`return ++prev_height`, blockchain_db.cpp:307) →
off-by-one tree-height attribution. These are DoS / spend-timing, not balance.

---

## 4. Mempool admission (tx_pool.cpp)

`Blockchain::*` admission via `tx_memory_pool::add_tx` (`src/cryptonote_core/tx_pool.cpp`):

- **NIC reorder** (MAP cryptonote_core): `ver_non_input_consensus` now runs **after** the fee
  check. Anchor `tx_pool.cpp:206` (fee/capacity) then `tx_pool.cpp:236`
  (`ver_non_input_consensus(tx, tvc, version)`, guarded by `version != nic_verified_hf_version`).
  Functionally equivalent ordering change; no check dropped. NIC = the §2c balance/range +
  §1 gates, so **the balance check still runs at pool-admission time for FCMP++**.
- **reference_block stored as max_used_block_height**: `tx_pool.cpp:279`
  `meta.max_used_block_height = (is_rct_fcmp ? rv.p.reference_block : 0)`. This is the FCMP
  tx's claimed tree-root anchor; it is what `check_tx_inputs` later resolves to a root.
- **Relay staleness check**: `expect_invalid_tx_inputs` (`tx_pool.cpp:125`, used at `:906`)
  looks up `get_tree_root_at_blk_idx(reference_block)`; **on exception it returns true
  (treat as invalid / suppress relay)** — fail-closed for relay, does not bypass admission
  (MAP cryptonote_core new_surface: "fails closed" — DoS-adjacent, not inflation).

Input verification in the pool goes through the same `check_tx_inputs` path as block
acceptance (`tx_pool.cpp:1519`), so the spent-key dedup and FCMP proof both apply.

---

## 5. Block acceptance, batched FCMP verify, and the fast-check skip

`Blockchain::handle_block_to_main_chain` (`src/cryptonote_core/blockchain.cpp`):

- `fast_check` is set true under `PER_BLOCK_CHECKPOINT` for checkpointed blocks
  (`blockchain.cpp:4532,4545`).
- **Batched FCMP proof verification** `batch_verify_fcmp_pp_txs` (`blockchain.cpp:2843`, called
  at `:4643`) AND the per-tx `check_tx_inputs` (`:4825`) both sit inside `if (!fast_check)`
  blocks (`:4622,:4640,:4825`). **★ Under fast_check, FCMP++ input proofs
  (membership / SAL / linking-tag) are skipped entirely.** (MAP cryptonote_core, rank HIGH:
  maps to handbook invariant I3 "input proof required before acceptance".) Whether this is
  exploitable depends on the checkpoint trust model and whether non-checkpointed peers
  re-validate — flagged for the active hunt but identical in spirit to legacy CLSAG fast-check
  behavior (legacy CLSAG verify was also skipped under fast_check), so it is *not novel* to
  FCMP++. Note the §2c balance check (NIC, not input-path) is **not** gated by fast_check.
- **VerID cache short-circuit**: `batched_fcmp_valid_input_verification_id_by_txid`
  (`blockchain.cpp:4638`, consumed at `:4772-4773`) lets a tx skip re-verification if its
  `make_input_verification_id(tx, mix_ring, fcmp_root)` matches. The id binds tx_hash + FCMP
  tree root via `HASH_KEY_TXHASH_AND_TREE_ROOT` (`tx_verification_utils.cpp:735,754`).
  MAP cryptonote_core finding (HIGH, §2 active hunt): confirm the cache cannot return a
  "valid" skip for a tx whose `ver_mixed_rct_semantics` (balance) never ran at least once,
  and that `HASH_KEY_TXHASH_AND_TREE_ROOT` is domain-distinct from
  `HASH_KEY_TXHASH_AND_MIXRING` (MAP consensus_misc, MEDIUM).

### Miner emission (UNCHANGED rule, new wiring)
`validate_miner_transaction` (`blockchain.cpp:1463`): emission inequality
`base_reward + fee < money_in_use → reject` is at `blockchain.cpp:1497`, and the
exact-amount path at `:1505/:1517`. **The emission rule is byte-for-byte unchanged**; only
the signature gained `transparent_amount_commitments` (used downstream for the torsion check
and curve-tree leaf, not for the emission sum). `prevalidate_miner_transaction`
(`blockchain.cpp:1411`) adds the REJECT_LARGE_EXTRA / REJECT_MANY_MINER_OUTPUTS / output-order
limits (§1). Coinbase unlock-time rule `b.miner_tx.unlock_time == height + WINDOW` unchanged
(`blockchain.cpp:1430`).

### FCMP tree advance / block-content-hash binding
After a block is added, `handle_fcmp_tree` (`blockchain.cpp:2871`, called at
`blockchain.cpp:4953` with `new_height-1`) grows the curve tree using
`transparent_amount_commitments` for coinbase/v1 leaves. The block header now commits to the
tree: `get_block_content_hash` hashes `miner_tx | fcmp_pp_n_tree_layers | fcmp_pp_tree_root |
tx_hashes` (`cryptonote_format_utils.cpp`, gated at `cryptonote_format_utils.cpp:1838`
`b.major_version >= HF_VERSION_FCMP_PLUS_PLUS`). So a wrong tree root changes the block hash
(consensus split), but the **tree root itself is memcpy'd raw with no point/torsion validity
check at this layer** (MAP cryptonote_basic finding, MEDIUM — validity expected in the FCMP
verifier, not confirmed at the hashing layer).

---

## 6. Reorg / rollback across the HF boundary

`pop_block_from_blockchain` (`blockchain.cpp:636`): calls `m_db->pop_block(...)`; at the LMDB
layer `remove_block()` (`db_lmdb.cpp:876`) now calls `BlockchainDB::trim_block()`
(`db_lmdb.cpp:892`) to **roll back the curve tree** (trim leaves/layers, re-add trimmed
outputs to `locked_outputs`, `trim_leaves` at `db_lmdb.cpp:1826`) before removing the block.
`pop_block_fast` (`db_lmdb.cpp:5440`) is the fast reorg path that skips loading full tx
objects.

Chain-switch logic (`rollback_blockchain_switching` `:1169`, `switch_to_alternative_blockchain`
flow `:1236`, `handle_alternative_block` `:2056`) is structurally unchanged; it pops via
`pop_block_from_blockchain`, so the tree-trim happens automatically on every popped block.
The tree edge per-block snapshot (`tree_edges` table) and `tree_meta` (`n_leaf_tuples` per
block) are what make this rollback exact (MAP blockchain_db new_surface).

**Stressnet beta-rollback hack** (`blockchain.cpp:422-435`): if a beta-2.x binary opens a
beta-1.x DB, it rolls back past the old v17 height (`beta_1x_v17_height`) by detecting
`txout_to_carrot_v1` blocks. Stressnet-only; flagged in MAP consensus_misc as a
deployment-gating artifact, not a consensus rule.

The HF boundary itself: blocks below HF17 use the legacy path (no tree fields, type ≤ BP+);
at/after HF17 the tree fields and FCMP++ type are required. Because HF version is derived from
block height via the hardfork table, a reorg that crosses the boundary re-derives versions via
`m_hardfork->reorganize_from_chain_height` (`blockchain.cpp:1191,1201`) — no special-casing of
the FCMP fields beyond the per-block tree trim.

---

## 7. Mixed-tx handling (legacy ring-sig + FCMP++) — seam map

There is no "mixed within one tx": a tx is wholly legacy (CLSAG, `txout_to_tagged_key`,
`RCTTypeBulletproofPlus`) or wholly FCMP++ (`txin_to_key` with empty key_offsets,
`txout_to_carrot_v1`, `RCTTypeFcmpPlusPlus`), enforced by the type↔proof binding at
`cryptonote_format_utils.cpp:1200-1201`. "Mixed" = **both kinds coexisting in the same block
and the same unified spent set**. The single classification gate that routes a tx is
`rct::is_rct_fcmp(tx.rct_signatures.type)`:

| Decision | file:line (FORK) | Legacy branch | FCMP++ branch |
|---|---|---|---|
| Ring vs no-ring in `check_tx_inputs` | `blockchain.cpp:3883,3891` | resolve ring members, `check_tx_input` | `continue` (skip ring resolution) **after** spent-key check |
| Double-spend guard | `blockchain.cpp:3876` | `have_tx_keyimg_as_spent(k_image)` | **same call, same table** (runs before the FCMP `continue`) |
| Tree-root resolution | `blockchain.cpp:3923-3929` (`get_fcmp_tx_tree_root` `:98`) | n/a | resolve `reference_block` → root from DB; enforce in-chain |
| Input proof | `tx_verification_utils.cpp` | `ver_input_proofs_rings` (CLSAG) | `ver_input_proofs_fcmps` (`:686`) → `fcmp_pp::verify` |
| Balance + range | `rctSigs.cpp:1442` (`verRctSemanticsSimple`) | runs (simple/bp+) | **runs identically** (FCMP++ classified simple/bp+) — §2c |

**Key seam (MAP cryptonote_core, HIGH):** the type classification
`is_rct_fcmp(tx.rct_signatures.type)` at `blockchain.cpp:3883` is the *single critical gate*
that decides whether ring-member resolution + `check_tx_input` is skipped. The double-spend
guard `have_tx_keyimg_as_spent` (`blockchain.cpp:3876`) is positioned **before** the FCMP
`continue` (`:3891`), so the unified spent set is enforced for both schemes — this is the
CLOSED Target #1 invariant from `cross-scheme-spent-set.md`. The residual inflation question
at this seam: whether a malformed type byte could pass NIC (where `is_canonical_fcmp_plus_plus_layout`
+ the output-type↔proof-type binding live) yet reach `check_tx_inputs` mis-classified — the
two gates must be jointly airtight.

The **balance-summation seam for mixed blocks (TARGET #2)** is §2c
(`rctSigs.cpp:1442`): every FCMP++ tx's pseudoOuts must equal its outPks+fee, and within a
block each scheme enforces its own balance independently — there is no cross-tx commitment
netting. The open work is confirming the FCMP pseudoOuts↔proof-C_tilde binding end-to-end
(§2c), which is the active top-ranked hunt.

---

## 8. What is CLOSED vs OPEN after this synthesis

CLOSED (per `cross-scheme-spent-set.md`, do not re-open):
- Cross-scheme spent-set replay (Target #1): FCMP++ linking tag = legacy key image, one
  `spent_keys` table, checked before the type branch. Designed-out.
- Emission rule unchanged (`blockchain.cpp:1497`).
- Double-spend guard placement (spent-key check before FCMP `continue`,
  `blockchain.cpp:3876` < `:3891`).

OPEN / active (TARGET #2 and adjacent), for downstream deep-dives:
1. **pseudoOuts ↔ FCMP C_tilde binding** end-to-end across the FFI
   (`rctSigs.cpp:1442` balance vs `fcmp_pp_types.cpp:315` C_tilde injection vs
   monero-oxide `Input::new`). — primary inflation vector.
2. **VerID cache** cannot skip a tx whose balance/semantics never ran
   (`blockchain.cpp:4772`).
3. **fast_check** FCMP proof skip on checkpointed blocks (`blockchain.cpp:4640`) — confirm
   trust model / re-validation (note: parallels legacy CLSAG fast-check).
4. **Domain separation** `HASH_KEY_TXHASH_AND_TREE_ROOT` vs `..._AND_MIXRING`
   (`tx_verification_utils.cpp:735` vs ring variant `:715`).
5. **Null tree_root** into `fcmp_pp::verify` if expansion skipped
   (`rctSigs.cpp:1532`, `fcmp_ver_helper_data`).
