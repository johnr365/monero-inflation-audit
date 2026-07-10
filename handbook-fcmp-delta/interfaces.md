# interfaces.md — FCMP++/Carrot ↔ legacy consensus seams (function-level entry points)

Scope: the exact places where FCMP++/Carrot code enters legacy consensus and wallet
paths. Each seam is documented as **legacy entry point ↔ FCMP++ replacement/extension**,
with file:line on both sides. Consensus accept/reject seams are prioritised.

Pins / verification basis:
- BASE = `230de37949…`, FORK (v0.19.0.0-beta.2.0) = `8ed2f78251…`.
- Source read from the fork worktree `$STAGING/monero-fcmp` (HEAD `101e6071…`,
  a few commits ahead of the FORK pin; line numbers below are from that worktree and may
  drift ±2 lines vs the FORK pin — re-anchor by symbol name, which is stable).
- Off-tree Rust proof crypto from `$STAGING/monero-oxide` (@ `0e438aed`).
- Every seam below was grep/Read-verified against source, not taken from the Map JSON alone.

Legend: **[A/R]** = consensus accept/reject seam (a node decision to admit or reject a
tx/block). **[FFI]** = C++↔Rust foreign-function boundary. **[DB]** = persistent-state
seam. **[W]** = wallet-side only (not a node consensus gate).

---

## 0. The master dispatch predicate (the gate every other seam keys off)

The single classifier that routes a tx into FCMP++ vs legacy logic is the RCT-type
predicate family in `src/ringct/rctTypes.cpp`. Everything downstream branches on these.

| Predicate | file:line | Returns true for FCMP++? | Consensus effect |
|---|---|---|---|
| `is_rct_fcmp(type)` | `rctTypes.cpp:275` | **yes** (only `RCTTypeFcmpPlusPlus`) | exhaustive switch, throws on unknown type; the dedicated FCMP gate |
| `is_rct_bulletproof_plus(type)` | `rctTypes.cpp:220` | **yes** | makes FCMP++ ride the BP+ range-proof + balance path in `verRctSemanticsSimple` |
| `is_rct_short_amount(type)` | `rctTypes.cpp:256` | **yes** | ecdh 8-byte amount encoding |
| `is_rct_simple(type)` | `rctTypes.cpp` (simple family) | **yes** (via BP+ inclusion) | makes `verRctSemanticsSimple` / `verRctNonSemanticsSimple` accept the tx as "simple-style", so the Pedersen balance check fires |
| `is_rct_clsag(type)` | `rctTypes.cpp:244` | **no** | FCMP++ does NOT take the CLSAG ring path |
| `is_rct_borromean(type)` | `rctTypes.cpp:232` | **no** | — |

**SEAM-0 (critical type gate):** `is_rct_fcmp(tx.rct_signatures.type)` is the *only*
discriminator deciding whether ring-member resolution is skipped (see SEAM-2). If a tx's
type byte deserialises to `RCTTypeFcmpPlusPlus` but its outputs/proofs are not canonical
FCMP++, the airtightness of admission depends on the type↔output-type↔proof-type binding
enforced at SEAM-7 (`check_output_types`) running *before* `check_tx_inputs`.

---

## 1. Tx admission — RCT-type dispatch into FCMP++ proof verification

### SEAM-1a [A/R] Non-semantic input verification: CLSAG path ↔ fcmp_pp::verify
- **Legacy entry point:** `verRctNonSemanticsSimple(const rctSig&)`
  — `src/ringct/rctSigs.cpp:1510`. Legacy: verifies CLSAG/MLSAG ring sigs.
- **FCMP++ branch:** `src/ringct/rctSigs.cpp:1522` — `if (is_rct_fcmp(rv.type))` early-returns
  by calling `fcmp_pp::verify(...)` at **`rctSigs.cpp:1532`**, passing:
  `rct2hash(message)`, `rv.p.fcmp_pp` (proof bytes), `rv.p.n_tree_layers`,
  `rv.p.fcmp_ver_helper_data.tree_root`, the converted `pseudo_outs`, and
  `rv.p.fcmp_ver_helper_data.key_images`. The CLSAG path is entirely bypassed.
- **Guard:** line 1524 asserts `rv.type == RCTTypeFcmpPlusPlus` (rejects other "fcmp"
  variants). `tree_root` and `key_images` come from `fcmp_ver_helper_data`, which is
  **non-serialized** and populated by expansion (SEAM-5) — if expansion is skipped this
  data is zero/null (see TARGET note in §9).

### SEAM-1b [A/R] Balance equality + range proofs for FCMP++ (TARGET #2)
- **Entry point:** `verRctSemanticsSimple(const std::vector<const rctSig*>&)`
  — `src/ringct/rctSigs.cpp:1361`. Asserts `is_rct_simple(rv.type)` at line 1377 —
  **true for FCMP++**, so the function runs for FCMP++ txs.
- **Pedersen balance check (unchanged, fires for FCMP++):** `rctSigs.cpp:1442`
  `if (!equalKeys(sumPseudoOuts, sumOutpks)) return false;`
  where `sumOutpks = addKeys(outPk[i].mask) + txnFee*H` (built at lines 1429–1438) and
  `sumPseudoOuts = addKeys(pseudoOuts)`. **This is the cross-scheme balance summation
  seam** — the same check legacy RingCT uses, now reached for FCMP++ via the BP+
  classification. Range proofs (BP+) are batch-verified on the same path.
- **Cross-binding to the proof:** `rv.p.pseudoOuts` consumed here must be byte-identical to
  the `pseudo_outs` fed into `fcmp_pp::verify` at SEAM-1a; on the Rust side `C_tilde` is
  taken from those same pseudo-out bytes (see SEAM-8). SAL does **not** constrain amounts;
  balance is enforced *only* by this C++ check plus FCMP membership binding of `C`.

### SEAM-1c [A/R] Signing-hash domain separation (range proofs excluded for FCMP++)
- **Entry point:** `get_pre_mlsag_hash(const rctSig&, hw::device&)` — `src/ringct/rctSigs.cpp:608`.
- **FCMP++ branch:** at `rctSigs.cpp:618` `inputs = is_rct_fcmp ? 0 : …`; at **`rctSigs.cpp:633`**
  `goto done;` skips hashing `bulletproofs_plus` into the prehash. Result for FCMP++:
  `prehash = H(message, H(rctsig_base))` (2 elements, range proofs intentionally not
  committed). `rctsig_base` (covering pseudoOuts, outPk.mask, txnFee, ecdhInfo) **is** still
  hashed.

### SEAM-1d [A/R] Batched FCMP++ proof verification (block path)
- **Entry point:** `rct::batchVerifyFcmpPpProofs(...)` — `src/ringct/rctSigs.cpp` (calls
  `fcmp_pp::verify(batches[i].batch)` at `rctSigs.cpp:1774`/`1781`). New surface; called from
  `batch_ver_fcmp_pp_consensus` (SEAM-3c).

---

## 2. Key-image check (double-spend gate) — unified cross-scheme spent set

### SEAM-2 [A/R][DB] check_tx_inputs: key-image dedup runs for FCMP++ before the ring-skip
- **Entry point:** `Blockchain::check_tx_inputs(...)` — `src/cryptonote_core/blockchain.cpp:3682`
  (public overload at `3336`).
- **Per-input double-spend guard (unchanged, runs for ALL inputs incl. FCMP++):**
  `blockchain.cpp:3876` `if (have_tx_keyimg_as_spent(in_to_key.k_image)) { tvc.m_double_spend=true; return false; }`.
- **FCMP++ ring-skip (the seam):** `blockchain.cpp:3883` `if (is_rct_fcmp(tx.rct_signatures.type))`:
  asserts `in_to_key.amount == 0` and `in_to_key.key_offsets.empty()`, then `continue`
  (line 3890-area). **The `continue` is placed AFTER the spent-key check**, so the
  key-image dedup always executes; only ring-member resolution / `check_tx_input()`
  (CLSAG) is skipped. This is the unified spent-set design: FCMP++ linking tag *is* the
  legacy key image (`txin_to_key.k_image`), checked in the one `spent_keys` LMDB table.
- **DB-level guard (unchanged):** `add_spent_key` / `have_tx_keyimg_as_spent` in
  `src/blockchain_db/lmdb/db_lmdb.cpp` — `MDB_NODUPDATA` put → `KEY_IMAGE_EXISTS` preserved
  byte-for-byte (moved within the file, not modified).
- `have_tx_keyimg_as_spent` defined at `blockchain.cpp:155`.

---

## 3. Tree-root resolution + FCMP++ verification pipeline (cryptonote_core)

### SEAM-3a [A/R][DB] get_fcmp_tx_tree_root (binds tx to an on-chain tree root)
- **New surface, no legacy equivalent:** `get_fcmp_tx_tree_root(db, tx, tree_root_out)`
  — `src/cryptonote_core/blockchain.cpp:98` (anonymous namespace).
- Behavior: returns early `true` for non-FCMP txs; rejects pruned FCMP; checks
  `reference_block < db->height()` via `CHECK_AND_NO_ASSERT_MES_L1` (soft log, returns
  false in release) at `blockchain.cpp:106`; resolves the root with
  `db->get_tree_root_at_blk_idx(reference_block, tree_root_out)` and **hard-asserts**
  `tx.n_tree_layers == n_tree_layers` (the DB-reported layer count) at `blockchain.cpp:113`.
- **Call sites:** `check_tx_inputs` at `blockchain.cpp:3929` (sets `m_no_drop_offense` on
  failure rather than invalid-input, since an unsynced node may legitimately lack the root);
  `expand_*`/batch path at `blockchain.cpp:747` and `blockchain.cpp:2833`.

### SEAM-3b [A/R] Single-tx FCMP proof entry: ver_input_proofs_fcmps
- **Entry point:** `ver_input_proofs_fcmps(tx, dereferenced_fcmp_root)`
  — `src/cryptonote_core/tx_verification_utils.cpp:686`.
- Calls `collect_fcmp_pp_tx_verify_input(...)` (`tx_verification_utils.cpp:421`) → expands the
  tx (`expand_fcmp_pp_tx`, `:187`), builds the `FcmpPpVerifyInput`, decompresses the tree
  root, then verification flows to `fcmp_pp::verify`. This is the non-batched per-tx path
  invoked from the `check_tx_inputs` chain.

### SEAM-3c [A/R] Batched consensus FCMP verification: batch_ver_fcmp_pp_consensus
- **Entry point:** `batch_ver_fcmp_pp_consensus(...)` — `src/cryptonote_core/tx_verification_utils.cpp:849`.
- Per tx: `collect_fcmp_pp_tx_verify_input` (`:883`) then
  `make_input_verification_id(txid, tree_root)` (`:893`) to populate the verID cache, and a
  single batched `rct::batchVerifyFcmpPpProofs`. Driven from the block path
  `batch_verify_fcmp_pp_txs` (`blockchain.cpp:2843`).
- **verID binding seam:** `make_input_verification_id` overloads at
  `tx_verification_utils.cpp:715` (rings) / `:735` (fcmp root) / `:754` (dispatch). The FCMP
  overload binds `tx_hash + fcmp tree_root` via `HASH_KEY_TXHASH_AND_TREE_ROOT`
  (domain-sep string in `cryptonote_config.h:299`). Distinct from the legacy
  `HASH_KEY_TXHASH_AND_MIXRING` — confirm non-aliasing (flagged in Map; the two overloads
  use different key strings and different second operands).

### SEAM-3d [A/R] Non-input consensus (mixed semantics + torsion) entry
- **Entry point:** `ver_non_input_consensus_templated(tx_begin, tx_end, transparent_amount_commitments, tvc, hf_version)`
  — `src/cryptonote_core/tx_verification_utils.cpp:310`. Public wrappers
  `ver_non_input_consensus` at `:920`/`:942`.
- Internally: `ver_mixed_rct_semantics(rvv)` at `tx_verification_utils.cpp:402` (which calls
  `verRctSemanticsSimple` → SEAM-1b balance/range check), then
  `rct::verPointsForTorsion(pubkeys_and_commitments)` at `:411` (new Rule 8 torsion gate on
  all output pubkeys+commitments, FCMP++ included).
- **Structural canonicality gate:** `is_canonical_fcmp_plus_plus_layout(reference_block,
  n_tree_layers, n_inputs, n_outputs, proof)` at `tx_verification_utils.cpp:286`, invoked
  from `ver_mixed_rct_semantics` at `:814`. Enforces `reference_block`, layer bounds, in/out
  counts, exact proof blob size.

### SEAM-3e Expansion bridge: expand_transaction_2 (legacy) extended for FCMP++
- **Entry point:** `Blockchain::expand_transaction_2(tx, tx_prefix_hash, pubkeys, tree_root)`
  — `src/cryptonote_core/blockchain.cpp:3569`. Signature gained the `tree_root` param.
  Builds `rv.message` and `mixRing` for legacy types; for FCMP++ the tree_root is threaded
  through to populate `fcmp_ver_helper_data` consumed at SEAM-1a.

---

## 4. C++ ↔ Rust FFI seam (proof verification crosses the language boundary)

### SEAM-4a [FFI] fcmp_pp::verify (C++) ↔ fcmp_pp_verify (Rust)
- **C++ side:** `fcmp_pp::verify(signable_tx_hash, fcmp_pp_proof, n_tree_layers, tree_root,
  pseudo_outs, key_images)` — `src/fcmp_pp/prove.cpp:280`. Builds a `FcmpPpVerifyInput` via
  `fcmp_pp_verify_input_new` (`prove.cpp:287`) and calls the slice overload
  `verify(inputs)` at `prove.cpp:274`, which invokes `::fcmp_pp_verify(slice)` at
  `prove.cpp:277`.
- **Rust side:** `fcmp_pp_verify(inputs: Slice<*const FcmpPpVerifyInput>) -> bool`
  — `src/fcmp_pp/fcmp_pp_rust/src/lib.rs:1146`. Sub-entries:
  `fcmp_pp_verify_sal` (`lib.rs:1038`), `fcmp_pp_verify_membership` (`lib.rs:1082`),
  `fcmp_pp_verify_input_new` (`lib.rs:960`).

### SEAM-4b [FFI] Rust FFI ↔ monero-oxide proof crate
- `fcmp_pp_verify` → `FcmpPlusPlus::verify(tree, layers, key_images)`
  — `$STAGING/monero-oxide/monero-oxide/ringct/fcmp++/src/lib.rs:234`.
  Requires `inputs.len() == key_images.len()` (`lib.rs:245`); per input runs `SAL.verify`
  then `Fcmp.verify`. **Key image (`L`) is trusted from the caller — NOT torsion-checked on
  this path** (the `Point::key_image()` torsion gate lives at
  `monero-oxide/ed25519/src/point.rs:186` and must be invoked by the C++ seam before the
  spent-key lookup; see §9 inflation note). `C_tilde` is parsed at `lib.rs:106/117` and bound
  into `fcmps::Input`; balance across pseudo-outs is enforced by C++ (SEAM-1b), not here.

---

## 5. Tree-state lifecycle seam (block accept builds/extends the curve tree) [DB]

### SEAM-5 [A/R][DB] handle_block_to_main_chain → handle_fcmp_tree
- **Entry point:** `Blockchain::handle_block_to_main_chain(...)` — block admission engine.
  FCMP-relevant calls within it:
  - `batch_verify_fcmp_pp_txs(m_db, extra_block_txs, …)` at `blockchain.cpp:4643` (gated by
    `!fast_check` under `PER_BLOCK_CHECKPOINT` — see §9 fast-check note).
  - `validate_miner_transaction(..., transparent_amount_commitments)` at `blockchain.cpp:4871`
    (signature extended; emission check `base_reward+fee < money_in_use` unchanged;
    `validate_miner_transaction` at `blockchain.cpp:1463`).
  - `handle_fcmp_tree(m_db, new_height-1, first_unified_id, tx_refs, transparent_amount_commitments)`
    at `blockchain.cpp:4953` (definition `cryptonote::handle_fcmp_tree` at `blockchain.cpp:2871`).
    This inserts the block's outputs as curve-tree leaves. **Leaf commitments come from
    `transparent_amount_commitments` (caller-controlled map) for v1/coinbase and from
    `outPk.mask` for v2** — the map is the new trust boundary (see SEAM-6).
- **Per-block-checkpoint short-circuit:** `batched_fcmp_valid_input_verification_id_by_txid`
  is consulted in `handle_block_to_main_chain` to skip re-verification of already-verified
  FCMP inputs.

---

## 6. Amount-commitment bridge: legacy tx-out ↔ FCMP++ curve-tree leaf

### SEAM-6a get_commitment (routes v2 outPk.mask vs transparent map)
- **New surface:** `get_commitment(...)` — `src/cryptonote_basic/cryptonote_format_utils.cpp`
  (around `:1090`+; `get_output_public_key` carrot branch at `:1095`). For v2 non-coinbase
  reads `outPk[i].mask`; for v1/coinbase reads a caller-supplied
  `transparent_amount_commitments` map keyed by raw `uint64_t` amount.

### SEAM-6b collect_transparent_amount_commitments (builds the map)
- **New surface:** `collect_transparent_amount_commitments(...)`
  — `src/cryptonote_core/tx_verification_utils.cpp:506` (+ overloads `:528/:542/:556`).
  Computes `rct::zeroCommitVartime(amount)` (= `commit(amount,1)`) for v1/coinbase outputs.
- **`zeroCommit` rename:** `zeroCommitVartime` — `src/ringct/rctOps.cpp` (reimplemented with
  precomputed `H_TABLE` bit-scan; algebraically `1*G + amount*H`, all old callers updated).

### SEAM-6c to_output_pair (cryptonote tx_out → fcmp_pp::OutputPair leaf input)
- **New surface:** `to_output_pair(...)` in `cryptonote_format_utils.cpp` (visitor
  `operator()(const txout_to_carrot_v1&)` at `:2018`). Bridges a `txout_target_v` + rct
  commitment into `fcmp_pp::OutputPair` (`LegacyOutputPair` vs `CarrotOutputPairV1`),
  feeding curve-tree leaf construction (`src/fcmp_pp/curve_trees.cpp:output_to_tuple` /
  `leaf_tuple`). The variant choice selects biased vs unbiased `Hp(O)` for `I` derivation
  (`use_biased_hash_to_point`, `src/fcmp_pp/fcmp_pp_types.h`).

---

## 7. Output-type / proof-type binding gate (HF-gated accept/reject)

### SEAM-7 [A/R] check_output_types (binds output variant ↔ RCT proof type at HF17)
- **Entry point:** `check_output_types(tx, hf_version)` — `src/cryptonote_basic/cryptonote_format_utils.cpp:1162`.
  Called from `check_tx_outputs` and from `prevalidate_miner_transaction`
  (`blockchain.cpp:1439`) and `check_tx_inputs` chain (`blockchain.cpp:3538`).
- **Carrot output type acceptance:** at `hf_version == HF_VERSION_CARROT` (==17), accepts
  `txout_to_tagged_key` (non-coinbase) OR `txout_to_carrot_v1`; `> CARROT` requires
  `txout_to_carrot_v1` (`format_utils.cpp:1184-1190`).
- **Cross-binding (the seam, lines 1197–1201):** for `hf == CARROT && !is_coinbase`,
  hard-asserts:
  `(txout_to_carrot_v1 ⟺ RCTTypeFcmpPlusPlus) || (txout_to_tagged_key ⟺ RCTTypeBulletproofPlus)`.
  This is what prevents a carrot-output tx from carrying a non-FCMP proof type (and vice
  versa) on the non-coinbase path. **Coinbase is exempt** from this cross-check (coinbase
  uses `RCTTypeNull`); the all-outputs-same-type rule (`:1170`) still applies.
- This gate runs in the admission chain *before/with* `check_tx_inputs`, so it backstops
  SEAM-0 / SEAM-2's reliance on `is_rct_fcmp`.

---

## 8. Block-header tree-root commitment seam

### SEAM-8 [A/R] get_block_content_hash (FCMP tree root enters the block Merkle root)
- **Legacy ↔ FCMP:** `get_tx_tree_hash(block)` (BASE) → **`get_block_content_hash(block)`**
  — `src/cryptonote_basic/cryptonote_format_utils.cpp:1827` (called from
  `get_block_hashing_blob` path, e.g. `:1684`).
- For `major_version >= HF17` it pushes two fixed leaf slots before the regular tx hashes:
  `fcmp_pp_n_tree_layers` (`format_utils.cpp:1842`) and `fcmp_pp_tree_root` (raw `ec_point`
  `memcpy`'d into a `crypto::hash` slot, `:1846`). Consensus-critical: a non-upgraded node
  computes a different block hash for HF17+ blocks.
- **Block-struct fields + bounds:** `block::fcmp_pp_n_tree_layers` / `fcmp_pp_tree_root` in
  `src/cryptonote_basic/cryptonote_basic.h` with `FCMP_PLUS_PLUS_MAX_LAYERS=12` bound checked
  in `block::serialize`. No point-validity/torsion check on the root *at this layer* (Map
  flags this; validity expected in the FCMP verifier).
- **C_tilde sourcing note (cross-ref SEAM-1b):** the serialized FCMP proof deliberately
  excludes `C_tilde` (`src/fcmp_pp/fcmp_pp_types.cpp:258` "C_tilde not included"); on verify
  it is sourced from `pseudo_outs` (`pseudo_outs_ptrs` built at `fcmp_pp_types.cpp:186-189`,
  passed to the FFI at `:204`). This ties the FCMP membership-bound `C` to the same pseudoOut
  bytes the C++ balance check (SEAM-1b) sums — the junction that closes TARGET #2.

---

## 9. Mempool admission + reorg seams

### SEAM-9a [A/R] tx_pool::add_tx (NIC + input check, FCMP reference_block stored)
- **Entry point:** `tx_memory_pool::add_tx(...)` — `src/cryptonote_core/tx_pool.cpp`.
  - `ver_non_input_consensus(tx, tvc, version)` at `tx_pool.cpp:236` (now runs **after** the
    fee check — reorder, no check removed).
  - `check_tx_inputs(...)` at `tx_pool.cpp:268` (delegates to `Blockchain::check_tx_inputs`
    at `tx_pool.cpp:1519`, with an input-cache at `:1512`).
  - **FCMP staleness storage:** `meta.max_used_block_height = is_rct_fcmp ? reference_block : 0`
    at `tx_pool.cpp:279` / `:359` — for FCMP txs the "max used block" is the tx's
    `reference_block`, not a ring-derived height.
- **Relay-time FCMP staleness probe:** `expect_invalid_tx_inputs(txid, meta, blockchain,
  tree_roots_by_block)` — `tx_pool.cpp:125`, used at `tx_pool.cpp:906`. Re-resolves the tree
  root for the stored `reference_block` via `get_tree_root_at_blk_idx`
  (`tx_pool.cpp:141`); on a DB-fetch exception it returns "treat as invalid" (fail-closed
  for relay, not admission).

### SEAM-9b [A/R][DB] Reorg / pop: pop_block_from_blockchain → trim the curve tree
- **Entry point:** `Blockchain::pop_block_from_blockchain()` — `src/cryptonote_core/blockchain.cpp:636`
  (callers at `:609/:1186/:1236/:4947`).
- DB side: `BlockchainDB::remove_block()` now calls `BlockchainDB::trim_block()` (base-class
  curve-tree rollback in `src/blockchain_db/blockchain_db.cpp`) before removing the block;
  `remove_output` also rolls back `locked_outputs`/`timelocked_outputs`. Fast path
  `m_db->pop_block_fast()` at `blockchain.cpp:450` (stressnet beta-1.x rollback that detects
  `txout_to_carrot_v1` blocks). Tree advancement on re-add goes back through SEAM-5
  (`handle_fcmp_tree`).

---

## 10. Wallet-side seams (NOT consensus gates — listed for completeness) [W]

These are the legacy↔FCMP++ entry points on the wallet path. They do not admit/reject
on-chain; the node backstops them. In-charter only where they construct amount commitments
or spend authorization.

- **Tx construction fork:** `wallet2::create_transactions_2` Carrot branch returns early at
  `src/wallet/wallet2.cpp:10697` **without** calling `sanity_check()` (the legacy path calls
  it at `wallet2.cpp:11376`). New builder: `src/wallet/tx_builder.cpp`
  (`finalize_fcmps_and_range_proofs`), which itself calls `ver_non_input_consensus` +
  `verRctNonSemanticsSimple` as post-signing self-checks.
- **Key-image derivation:** `carrot::key_image_device_composed::derive_key_image_prescanned`
  — `src/carrot_impl/key_image_device_composed.cpp`. Legacy `L = k_s·Hp(O)` ↔ Carrot
  `L = k_gi·Hp(O)` (`k_gi = H_n[s_gp](K_ps)`); device dispatch via `AddressDeriveType`.
- **Amount-commitment construction:** `carrot::get_output_proposal_parts`
  — `src/carrot_core/payment_proposal.cpp:125` builds `C_a = rct::commit(amount, k_a)`;
  coinbase sets `k_a = 1` (`sc_1`). Flows into `RCTOutputEnoteProposal.enote.amount_commitment`
  → `rctSig.outPk[i].mask` (the value SEAM-1b sums).
- **Rerandomization balance (prover):** `fcmp_pp::make_balanced_rerandomized_output_set`
  — `src/fcmp_pp/prove.cpp:113`, called from
  `src/carrot_impl/tx_builder_inputs.cpp:make_carrot_rerandomized_outputs_nonrefundable`.
  Prover-side only; verifier independently enforces balance (SEAM-1b).
- **Incoming scan commitment check:** `view_incoming_scan_pre_carrot_enote`
  — `src/wallet/scanning_tools.cpp` recomputes `C' = zG + aH` vs stored `outPk.mask`
  (commitment verification preserved from legacy).

---

## Top inflation/double-spend watch-points concentrated at these seams (for the active hunt)

1. **TARGET #2 — balance/commitment summation (SEAM-1b ↔ SEAM-8 ↔ SEAM-4b):** confirm the
   `pseudoOuts` summed by `verRctSemanticsSimple` (`rctSigs.cpp:1442`) are byte-identical to
   the `C_tilde` bound inside `fcmps::Input` (sourced from the same pseudo-out bytes,
   `fcmp_pp_types.cpp:186-189`). SAL imposes no amount constraint — this junction is the only
   thing preventing commitment inflation.
2. **Key-image torsion at the spent-set seam (SEAM-2 ↔ SEAM-4b):** the `L` passed into
   `FcmpPlusPlus::verify` is caller-trusted and NOT torsion-checked on the Rust verify path
   (`monero-oxide …/lib.rs:234`); `Point::key_image()` torsion gate
   (`ed25519/point.rs:186`) must run on the exact key image used for the `spent_keys` LMDB
   lookup (`blockchain.cpp:3876`). A small-order component could yield a distinct stored key
   image for the same output → double-spend.
3. **fast_check skip (SEAM-5):** `batch_verify_fcmp_pp_txs` (`blockchain.cpp:4643`) and the
   per-tx `check_tx_inputs` (`blockchain.cpp:4830`) sit under `#if PER_BLOCK_CHECKPOINT
   if(!fast_check)` — FCMP proofs are not cryptographically verified for checkpointed blocks
   during sync.
4. **Helper-data dependency (SEAM-1a ↔ SEAM-3e):** `fcmp_pp::verify` reads
   `fcmp_ver_helper_data.{tree_root,key_images}` populated only by expansion; an unexpanded
   FCMP tx reaching `verRctNonSemanticsSimple` would pass a null/zero tree_root to the FFI.
5. **Type-gate airtightness (SEAM-0 ↔ SEAM-7):** the ring-skip at `blockchain.cpp:3883`
   keys solely on `is_rct_fcmp`; `check_output_types` carrot↔FCMP cross-binding
   (`format_utils.cpp:1197-1201`) is the backstop, but exempts coinbase.
