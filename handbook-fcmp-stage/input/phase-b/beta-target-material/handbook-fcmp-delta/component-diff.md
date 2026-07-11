# component-diff.md — BASE..FORK delta mapped onto handbook components

**Scope.** Monero FCMP++ delta. Diff base (merge-base) `230de379` → FCMP++ target
v0.19.0.0-beta.2.0 `8ed2f782` (repo: `$REPO/monero`).
Off-tree Rust proof crypto: monero-oxide @ `0e438aed` (`$STAGING/monero-oxide`).
Fork worktree for full-file reads: `$STAGING/monero-fcmp`.

**Purpose.** Per-component table of changed / added / removed / **MOVED** / behaviorally-rerouted
code, each changed file mapped to a legacy handbook component (`handbook/index.md` heatmap) or
marked **NEW-SURFACE**, with `cons` (consensus-relevant) and `seam` (legacy↔FCMP++ boundary or a
consensus accept/reject decision point) flags. A dedicated **Moves** subsection and a
**New-component surface** subsection follow. The Carrot scope bound (address derivation, output
scanning, view-tags, Janus, privacy mechanics = OUT-OF-CHARTER for inflation; in-charter only where
amounts/balance/spend-authorization are touched) is applied throughout and marked `OOC`.

**How to read flags.** `cons`=consensus accept/reject path. `seam`=legacy↔FCMP++ junction or a
type/version/accept gate. `legacy-sev` = handbook inflation/double-spend severity of the owning
legacy component (heatmap `infl`/`dblsp` columns). **Rank = legacy-sev × seam-proximity** (RANKING
FUNCTION); delta SIZE is noted as effort only, never as rank. Anchors are `file:line` against the
FORK unless stated; re-anchor vs BASE/FORK at read time (341-commit drift, no consensus RULE changed
per `diff-base.md`).

Legacy heatmap (infl / dblsp) for owning components, from `handbook/index.md`:
`cryptonote_core` high/high · `ringct` high/med · `cryptonote_basic` med/low · `crypto` low/med ·
`blockchain_db` low/med · `serialization` low/low · `hardforks` ·/· (split high) · `wallet`/`rpc`/`p2p`/
`cryptonote_protocol`/`device*` shallow non-consensus.

---

## 1. ringct  (legacy `ringct`, infl=HIGH dblsp=med · in-charter: YES)

Owning page: `handbook/components/ringct.md`. All files in `src/ringct/`. This is the component that
hosts the **balance equality** check and the **range-proof** path; FCMP++ is wired to ride the
`bulletproof_plus` dispatch.

| file | chg | comp | cons | seam | rank | what changed |
|---|---|---|---|---|---|---|
| `src/ringct/rctTypes.h` | M | ringct | Y | Y | **HIGH** | `RCTTypeFcmpPlusPlus=7`; `rctSigPrunable` gains `reference_block,n_tree_layers,fcmp_pp`(bytes),`fcmp_ver_helper_data`(non-serialized: tree_root+key_images); `is_rct_short_amount()`/`is_rct_fcmp()` decl. **Critical**: `is_rct_bulletproof_plus()` returns true for FCMP++ → rides BP+ path in `verRctSemanticsSimple`. FCMP++ serialize bounds: inputs∈(0,`FCMP_PLUS_PLUS_MAX_INPUTS`], `n_tree_layers`∈(0,`FCMP_PLUS_PLUS_MAX_LAYERS`], `fcmp_pp.size()==fcmp_pp_proof_len(...)`. |
| `src/ringct/rctTypes.cpp` | M | ringct | Y | Y | HIGH | `is_rct_bulletproof_plus()` true for FCMP++; `is_rct_bulletproof()`/`is_rct_clsag()` NOT; new `is_rct_short_amount()` (incl FCMP++), `is_rct_fcmp()`. Switches exhaustive w/ `CHECK_AND_ASSERT_THROW` default (stronger than old string compares). |
| `src/ringct/rctSigs.cpp` | M | ringct | Y | Y | **HIGH** | 7 changes. (1) `get_pre_mlsag_hash`: FCMP++ `goto done` (~L630-634) → prehash = `H(message,H(rctsig_base))`, range proofs **not** committed in FCMP++ signing hash by design. (2) `verRctSemanticsSimple`: FCMP++ enters via `is_rct_bulletproof_plus`; **balance equality `sumPseudoOuts==sumOutPks+fee*H` runs unconditionally** incl FCMP++ (~L1438-1444); BP+ range proofs batch-verified. (3) `verRctNonSemanticsSimple` (~L1522-1542): FCMP++ early-return → `fcmp_pp::verify(message,proof,n_tree_layers,tree_root,pseudo_outs,key_images)` instead of CLSAG. (4) `genRctSimple` guard rejects FCMP++ from old path. (5) `ecdhEncode/Decode` via `is_rct_short_amount()`. (6) new `verPointsForTorsion()` (~L1675). (7) new `batchVerifyFcmpPpProofs()`. |
| `src/ringct/rctSigs.h` | M | ringct | Y | Y | med | `make_dummy_bulletproof[_plus]`,`make_dummy_clsag` **MOVED** anon-ns → `rct::` (public API); adds `verPointsForTorsion()`,`batchVerifyFcmpPpProofs()`,`limitMaxMemArenas()` decls. |
| `src/ringct/rctOps.h` | M | ringct | N | N | low | `zeroCommit()`→`zeroCommitVartime()` (signals non-CT); adds `pt2rct`/`rct2pt` casts (`ec_point`↔`rct::key`). |
| `src/ringct/rctOps.cpp` | M | ringct | Y* | N | low | `zeroCommit`→`zeroCommitVartime` reimpl via precomputed `H_TABLE` (64-bit bit-scan); all callers updated. *Consensus-relevant via balance/leaf commitment value: must equal `1*G+amount*H` for all 64-bit amounts (cf. removed-checks-pass finding). |
| `src/ringct/CMakeLists.txt` | M | ringct | N | N | — | links `ringct_basic`/`ringct` against `fcmp_pp`. |

**ringct rank drivers (Rank=HIGH ∩ seam):**
- **rctSigs.cpp:1382-1383 / 1438-1444** — balance pass-through for FCMP++ via `is_rct_bulletproof_plus`.
  `outPk.mask`↔BP+ `V`-vector binding (V[i]==scalarmult8(outPk.mask[i])) is the **only** thing
  preventing output inflation without failing the sum check. *Confirm `verBulletproofPlus` enforces
  V-binding for FCMP++.* (HIGH — primary FCMP++ balance seam; **TARGET #2**.)
- **rctSigs.cpp:630-634** — range proof excluded from FCMP++ signing hash. Safe only if BP+
  V-binding always applied. (MEDIUM, design.)
- **rctSigs.cpp:1522-1542** — `fcmp_pp::verify` consumes `fcmp_ver_helper_data.{tree_root,key_images}`
  which are NOT serialized, populated by `expand_fcmp_pp_tx()`. If expansion skipped, `tree_root`
  may be null into the Rust FFI. *Confirm `fcmp_pp::verify` rejects null tree_root.* (MEDIUM.)

---

## 2. cryptonote_core  (legacy `cryptonote_core`, infl=HIGH dblsp=HIGH · in-charter: YES)

Owning page: `handbook/components/cryptonote_core.md`. Blockchain admission, double-spend check, HF
gating, miner-reward validation, new FCMP++ input-verification pipeline. **Highest-severity legacy
component**; all changed files in `src/cryptonote_core/`.

| file | chg | comp | cons | seam | rank | what changed |
|---|---|---|---|---|---|---|
| `blockchain.cpp` | M | cryptonote_core | Y | Y | **HIGH** | `get_fcmp_tx_tree_root()`, `batch_verify_fcmp_pp_txs()`, `handle_fcmp_tree()`. `check_tx_inputs()` skips ring validation for FCMP via `continue` **after** key-image dedup. `expand_transaction_2()` gains tree_root. `validate_miner_transaction()` gains `transparent_amount_commitments` (torsion). HF type gates in `check_tx_outputs()`. `pop_block_from_blockchain` computes FCMP verID. `batched_fcmp_valid_input_verification_id_by_txid` short-circuit. Emission check `base_reward+fee < money_in_use` **unchanged**. |
| `tx_verification_utils.cpp` | M | cryptonote_core | Y | Y | **HIGH** | FCMP pipeline: `check_fcmp_pp_expanded_tx()`, `expand_fcmp_pp_tx()`, `is_canonical_fcmp_plus_plus_layout()`, `collect_fcmp_pp_tx_verify_input()`, `ver_input_proofs_fcmps()`, `batch_ver_fcmp_pp_consensus()`, `make_input_verification_id()` (ec_point). `ver_non_input_consensus_templated()` gains `transparent_amount_commitments` + torsion (Rule 8). `collect_transparent_amount_commitments()` = `zeroCommitVartime(amount)` for v1/coinbase. Balance for FCMP enforced inside `verRctSemanticsSimple` via `ver_mixed_rct_semantics`. |
| `tx_verification_utils.h` | M | cryptonote_core | Y | N | med | decls for FCMP verify fns, torsion collectors, transparent-commitment collectors, output-pubkey-order check; `ver_non_input_consensus` sig +commitments; `MAX_HF_VERSION` static_assert (L569). |
| `tx_pool.cpp` | M | cryptonote_core | Y | N | med | `expect_invalid_tx_inputs()` FCMP verID staleness (relay only). `max_used_block_height = reference_block` for FCMP. **NIC reorder**: `ver_non_input_consensus` now AFTER fee check (functionally equiv). Double-spend offense sets `m_no_drop_offense`. |
| `tx_pool.h` | M | cryptonote_core | N | N | low | `check_pool_capacity()`; `get_transactions_info`/`get_complement` sigs; miner-data FCMP tree root params. |
| `cryptonote_core.cpp` | M | cryptonote_core | N | N | low | plumbing: txid out-params, relay vectors, miner-data FCMP params, pool-info limits; ZMQ notify uses `tvc.m_relay`; `rct::limitMaxMemArenas()` at startup. |
| `cryptonote_core.h` | M | cryptonote_core | N | N | low | sig updates; `get_network_type_from_args()`. |
| `cryptonote_tx_utils.cpp` | M | cryptonote_core | N* | Y | low | coinbase branches on `HF_VERSION_CARROT` → `carrot::make_single_enote_carrot_coinbase_transaction_v1()`; `sanity_check_change_address()`; guards FCMP++ out of legacy `construct_tx_with_tx_key()`. *Generation path, not verification.* |
| `cryptonote_tx_utils.h` | M | cryptonote_core | N | N | low | `handle_fcmp_tree()`,`get_outs_by_last_locked_block()` fwd decls. |
| `blockchain.h` | M | cryptonote_core | Y | N | med | `validate_miner_transaction`+commitments; `expand_transaction_2`+tree_root; `get_miner_data`+FCMP layers/root; `find_blockchain_supplement`+excl flag; `get_recent_locked_outputs()`. |
| `CMakeLists.txt` | M | cryptonote_core | N | N | — | links `carrot_core`,`carrot_impl`,`fcmp_pp`. |

**cryptonote_core rank drivers (HIGH × seam):**
- **blockchain.cpp:3921** — `if (is_rct_fcmp(type)) continue;` skips ring-member resolution +
  `check_tx_input()`; single type-classification gate. Double-spend guard preserved because
  `have_tx_keyimg_as_spent()` runs **before** the `continue` (unified cross-scheme spent set,
  consistent with `cross-scheme-spent-set.md` TARGET #1 = CLOSED). Inflation vector requires
  bypassing the type gate (`check_output_types` + `is_canonical_fcmp_plus_plus_layout`). (HIGH.)
- **blockchain.cpp:~4639-4649** — `batch_verify_fcmp_pp_txs()` (+ individual `check_tx_inputs` FCMP
  path) wrapped in `#if PER_BLOCK_CHECKPOINT … if(!fast_check)`. **Under fast_check all FCMP++ input
  proofs are skipped.** Maps to handbook invariant **I3** (input proof required before acceptance).
  (HIGH — scope depends on checkpoint trust; flagged for I3 cross-check.)
- **tx_verification_utils.cpp:310-419** — confirm `verRctSemanticsSimple` sum check (rctSigs
  ~L1428-1445) **fires** for `RCTTypeFcmpPlusPlus` (it does, via `is_rct_bulletproof_plus`/
  `is_rct_simple`) and/or balance is redundantly enforced in `fcmp_pp::verify`. (HIGH — **TARGET #2**.)
- **blockchain.cpp:92-124** — `get_fcmp_tx_tree_root` height bound uses `CHECK_AND_NO_ASSERT_MES_L1`
  (soft). (LOW — DoS/ban policy, no rule bypass.)
- **tx_verification_utils.cpp:506-524** — `collect_transparent_amount_commitments` keyed by raw
  uint64 amount (no collision); `get_commitment` v2-noncoinbase uses `outPk.mask`. (MEDIUM —
  coinbase/version classification must be right; Carrot coinbase path to confirm.)

---

## 3. cryptonote_basic  (legacy `cryptonote_basic`, infl=med dblsp=low · in-charter: PARTIAL)

Owning page: `handbook/components/cryptonote_basic.md`. Output-type/block-header/commitment routing.
Carrot address/view-tag/Janus comment changes are **OOC**.

| file | chg | comp | cons | seam | rank | what changed |
|---|---|---|---|---|---|---|
| `cryptonote_basic.h` | M | cryptonote_basic | Y | Y | **HIGH** | `txout_to_script`→`txout_to_carrot_v1`(key+view_tag+enc_janus_anchor); block gains `fcmp_pp_n_tree_layers`+`fcmp_pp_tree_root` w/ `FCMP_PLUS_PLUS_MAX_LAYERS` bound in `block::serialize`; rctsig prunable ring-size param=0 for FCMP++; `output_pubkey_cref()` visitor; variant tags updated. Removes dead `txout_to_script`/`txout_to_scripthash` targets (narrows accepted set). |
| `cryptonote_format_utils.cpp` | M | cryptonote_basic | Y | Y | **HIGH** | `check_output_types()` supports `txout_to_carrot_v1` at HF17 w/ grace (both tagged_key+BP+ and carrot+FCMP++; cross-type enforced non-coinbase only). `get_tx_tree_hash(block)`→**`get_block_content_hash()`** (hashes miner_tx\|n_tree_layers\|tree_root\|tx_hashes). New `get_commitment()` (v2-noncoinbase=`outPk.mask`; v1/coinbase=`transparent_amount_commitments` map). `to_output_pair()` seam → `fcmp_pp::OutputPair`. `get_outs_by_last_locked_block()`+timelock helpers (hardcoded HF15 anchors). `get_fcmp_pp_transaction_weight_v1()` (hardcoded `fake_n_tree_layers=7`). clawback treats FCMP++ as 'plus'. |
| `cryptonote_format_utils.h` | M | cryptonote_basic | Y | Y | med | `expand_transaction_1()` decl; `get_pruned_transaction_hash()` **return type crypto::hash(throw)→bool+out-param** (latent footgun if bool unchecked); `get_commitment`,`get_block_content_hash`,`to_output_pair`,`output_checked_for_torsion`,`get_fcmp_pp_*_weight_v1`,`get_outs_by_last_locked_block`,timelock helpers,span `is_out_to_acc_precomp`. |
| `cryptonote_boost_serialization.h` | M | cryptonote_basic | Y | N | med | rctSig[Prunable] Boost ver 2→3; FCMP++ fields at ver≥3; FCMP++ in type-gate whitelist; block FCMP fields under HF guard; empties `txin_to_scripthash`; `txout_to_script`→`txout_to_carrot_v1`. |
| `cryptonote_basic_impl.cpp` | M | cryptonote_basic | Y | N | med | `HF_VERSION_2026_SCALING` branch in `get_block_granted_full_reward_zone()`: returns `..._V17` (625000) for v≥17 vs V5 (300000). Affects block weight limit → miner reward at HF17. |
| `tx_extra.h` | M | cryptonote_basic | N | N | OOC | comments: pub keys hold X25519 in Carrot txs. No structural change. |
| `account.cpp` | M | cryptonote_basic | N | N | — | restore-height sentinel date change. No consensus impact. |
| `connection_context.h` | M | cryptonote_basic | N | N | OOC | `get_max_bytes()`→constexpr free fn; new NOTIFY_TX_POOL_HASH cases; FLUFFY_BLOCK 4MB→128MB. Networking. |
| `connection_context.cpp` | M | cryptonote_basic | N | N | OOC | moves `get_max_bytes` body to header. Networking. |

**cryptonote_basic rank drivers (med × seam → elevated where coinbase/leaf):**
- **cryptonote_format_utils.cpp:1113-1131** — `get_commitment` MIXED-COMMITMENT ROUTING: v2-coinbase
  (miner tx is v2 post-HF4) hits `outPk.mask` branch but coinbase `outPk` unpopulated → zero/garbage
  commitment into FCMP++ leaf. (HIGH — seam, miner-tx, direct leaf input.)
- **cryptonote_format_utils.cpp:1186-1202** — grace-period output-type/proof-type mismatch for
  coinbase carrot outputs (no explicit coinbase proof-type assert). (MEDIUM.)
- **cryptonote_format_utils.cpp:1827-1851** — `get_block_content_hash` memcpy's `fcmp_pp_tree_root`
  raw into a `crypto::hash` slot; no point-validity/torsion check at this layer (bounds on layers
  only). (MEDIUM — relies on FCMP++ verifier rejecting bad root.)
- **cryptonote_format_utils.cpp:509-570** — `get_last_locked_block_index` time→block conversion uses
  120s `DIFFICULTY_TARGET_V2` w/ hardcoded HF15 anchor; pre-HF15 60s blocks underestimated →
  time-locked outputs could enter tree (spendable) early. (MEDIUM — TODO acknowledged in code.)
- **get_pruned_transaction_hash sig change** — silent zero-hash if bool unchecked. (LOW.)

---

## 4. blockchain_db  (legacy `blockchain_db`, infl=low dblsp=med · in-charter: PARTIAL)

Owning page: `handbook/components/blockchain_db.md`. Curve-tree storage determines which outputs are
eligible membership-proof leaves (gates spend authorization) → in-charter. Carrot-only paths absent.

| file | chg | comp | cons | seam | rank | what changed |
|---|---|---|---|---|---|---|
| `blockchain_db.h` | M | blockchain_db | Y | Y | med | `outkey`/`pre_rct_outkey` now carry `unified_id`; `get_output_tx_and_index_from_global`→`from_unified`; `num_outputs()`,`get_tx_output_data()`; new pure-virtual curve-tree methods (advance/grow/trim/get_last_path/get_path_by_unified_id/add_locked_outs/audit_tree/get_tree_root_at_blk_idx…); `add_block`/`add_transaction`+`transparent_amount_commitments`; `pop_block_fast`; `db_txn_guard`→`db_rtxn_guard`/`db_wtxn_guard`; `m_curve_trees` shared_ptr in base. |
| `blockchain_db.cpp` | M | blockchain_db | Y | Y | **HIGH** | (1) `add_transaction` uses `transparent_amount_commitments` map for miner-tx commitment (throws if missing) instead of inline `zeroCommit`; (2) `add_block` return `prev_height`→`++prev_height` (new height); (3) ~300 LOC curve-tree lifecycle in base class. |
| `lmdb/db_lmdb.h` | M | blockchain_db | Y | Y | med | 6 new MDB_dbi (locked_outputs,leaves,layers,tree_edges,tree_meta,timelocked_outputs)+cursors; overrides; `pop_block_fast`,`compare_uint8`,`audit_tree`; ctor takes `CurveTreesV1` ptr; `num_outputs()` public. |
| `lmdb/db_lmdb.cpp` | M | blockchain_db | Y | Y | med | DB VERSION 5→6 → `migrate_5_6`. `output_id`→`unified_id`. `get_output_key`→returns `outkey`. `from_unified` rename. `remove_block`→`trim_block` (tree rollback). `remove_output` rolls back locked/timelocked. `add_output` writes `unified_id`. New DUPSORT+DUPFIXED tables. commitment via `zeroCommitVartime` (cached). `migrate_5_6` builds initial curve-tree via `advance_tree`. `MDB_NEXT_MULTIPLE` off-by-one skip guards. |
| `testdb.h` | M | blockchain_db | N | N | — | stub updated to new interface. |

**blockchain_db rank drivers:**
- **blockchain_db.cpp:233-244** (`add_transaction`) — MINER-TX COMMITMENT LOOKUP: caller-supplied
  `transparent_amount_commitments` is a **new trust boundary**; an inflated/wrong commitment for an
  amount stored in DB feeds the curve-tree leaf. Audit population site `blockchain.cpp::handle_fcmp_tree`.
  (HIGH — miner-tx commitment storage path; new caller-controlled boundary.)
- **db_lmdb.cpp `get_outs_at_last_locked_block_idx`** (~L2412) — `MDB_NEXT_MULTIPLE` first-entry skip
  (`outs.size()==1`) fragile vs DUPFIXED multi-page; missed leaf = denial-of-spend, not inflation. (MEDIUM.)
- **blockchain_db.cpp:307** (`add_block` return semantics) — off-by-one block-height attribution to
  `advance_tree` if any caller relied on old convention → outputs unlock early/late. blockchain.cpp
  callers updated; verify external/test callers. (MEDIUM.)
- **migrate_5_6** (~L7300) — `MDB_NODUPDATA` dedup gap requires hash collision. (LOW.)

---

## 5. crypto  (legacy `crypto`, infl=low dblsp=med theft=HIGH · in-charter: PARTIAL)

Owning page: `handbook/components/crypto.md`. Hash-to-ec split + key-image generator dispatch +
generators T/U/V + field-element primitives = in-charter (they decide the EC point producing key
images and the FCMP++ leaf-hash/balance arithmetic). Edwards↔Weierstrass/`ge_p3_to_x25519` Carrot
coord helpers = **OOC**.

| file | chg | comp | cons | seam | rank | what changed |
|---|---|---|---|---|---|---|
| `crypto.cpp` | M | crypto | Y | Y | **HIGH** | `hash_to_ec`→`biased_hash_to_ec`; new `unbiased_hash_to_ec` (BLAKE2b-512, two-map Elligator2+cofactor-clear sum, L619-652); `derive_key_image_generator(pub,biased,ki_gen)` dispatcher. Legacy ring-sig keeps biased; FCMP++ uses unbiased. |
| `crypto.h` | M | crypto | Y | Y | med | `ec_coord` type; exposes `derive_key_image_generator`,`unbiased_hash_to_ec`; `EC_I={1,0…}` (Edwards identity), `EC_INV_EIGHT` (1/8 cofactor-clear scalar); `CRYPTO_MAKE_HASHABLE` for ec_point. |
| `generators.cpp` | M | crypto | Y | Y | **HIGH** | Adds FCMP++ Pedersen generators **T** (output-commitment blind), **U** (key-image binding), **V** (amount blind) as byte constants via `unbiased_hash_to_ec(keccak(seed))`; reproduced+asserted at init; `get_T/U/V[_p3/_cached]`. |
| `generators.h` | M | crypto | Y | N | med | decls for `get_T/U/V` + ge_p3/ge_cached variants. |
| `crypto-ops.c` | M | crypto | Y | Y | med | promotes `fe_1,fe_copy,fe_isnegative,fe_neg,fe_sq,fe_sub` to extern; factors `fe_frombytes_vartime`; adds `fe_equals`,`fe_batch_invert`(Montgomery),`ge_p3_to_x25519`,`edwards_bytes_to_x25519_vartime`,`fe_ed_derivatives_to_wei_x_y`,`fe_reduce`,`fe_dbl`,`sc_1`,`fe_pow22523`,`ge_p3_dbl`. `fe_batch_invert`/`fe_pow22523` consumed by curve_trees leaf-hash/FCMP++ sqrt. |
| `crypto-ops.h` | M | crypto | Y | N | med | exposes new fe/ge primitives + constants `fe_a_sub_d,fe_a0,fe_ap,fe_msqrt2b,fe_a_inv_3,fe_c,fe_one,fe_m1,fe_inv2`. |
| `crypto-ops-data.c` | M | crypto | Y | N | **HIGH** | 6 new fe constants for FCMP++ isogeny arithmetic; **`TODO: double check these consts`** on `fe_a_sub_d…fe_msqrt2b` is UNRESOLVED. |
| `hash.h` | M | crypto | N | N | — | `to_bytes(crypto::hash)` overloads. |
| `blake2b.c` | M | crypto | N | N | — | dead-code removal (load32/store48/rotr32). No algo change. |
| `rx-slow-hash.c` | M | crypto | N | N | — | `void` params for strict C protos. Cosmetic. |
| `CMakeLists.txt` | M | crypto | N | N | — | `MX25519_INCLUDE`. |
| `CryptonightR_JIT.c` | M | crypto | N | N | — | preprocessor guard fix. |

**crypto rank drivers:**
- **crypto-ops-data.c:42-46** consumed by `fcmp_pp_crypto.cpp:150,162,186,212,279` — four `TODO`
  isogeny constants UNAUDITED. A wrong const maps leaf inputs to wrong curve points → valid FCMP++
  membership proof for a leaf with no real on-chain commitment → **spend of non-existent output =
  direct inflation**; balance check cannot catch it; silent at verify if isogeny still bijective over
  wrong domain. (HIGH — leaf encoding, not catchable by balance.)
- **crypto.cpp:621-652 unbiased + fcmp_pp_types.cpp:365-376 dispatch** — biased/unbiased H_p(O)
  selection by output type; misclassification → key-image generator mismatch vs `txin_to_key.k_image`
  → possible double-spend under two key images. Seam: `curve_trees.cpp:140`,
  `key_image_device_composed.cpp:150`. (MEDIUM-HIGH — single visitor, audit end-to-end.)
- **crypto-ops.c:341-371 `fe_batch_invert`** — aliasing forbidden only via NDEBUG assert; release
  alias → corrupted leaf hashes → membership forgery. Current callers use distinct buffers. (LOW-MED.)

---

## 6. serialization  (legacy `serialization`, infl=low dblsp=low · in-charter: PARTIAL)

Owning page: `handbook/components/serialization.md`. Binary framing of new block/tx/output types =
in-charter (correct framing of amount commitments, proof fields, type-gates). Carrot offchain fields
= **OOC**. NOTE per Map: the FCMP++ type-gate serialize logic lives **inline in `ringct/rctTypes.h`**,
not here.

| file | chg | comp | cons | seam | rank | what changed |
|---|---|---|---|---|---|---|
| `container.h` | M | serialization | Y | N | low | `do_reserve()` bounded by `remaining_bytes()` (OOM-amplification guard); sig (C&,N)→(C&,N,B) w/ overflow-safe `min(N,B*ratio)`. |
| `crypto.h` | M | serialization | Y | Y | med | `BLOB_SERIALIZER` for `crypto::ec_point` (= `fcmp_pp_tree_root` in block header, consensus-visible) and `mx25519_pubkey` (Carrot DH, OOC). |
| `json_object.cpp` | M | serialization | Y | Y | low | (1) block FCMP fields gated on `major_version>=HF17` (major read first → safe); (2) `txout_to_script`→`txout_to_carrot_v1`; (3) `txin_to_scripthash` body emptied; (4) tx_out dispatch `to_script`→`to_carrot_v1`. **JSON is RPC, not the binary consensus codec.** Asymmetry: throw-on-missing vs ignore-extra; legacy `to_script` key has no fallback. |
| `json_object.h` | M | serialization | N | N | — | decl updates matching .cpp. |
| `optional.h` | A | NEW-SURFACE | N | N | OOC | new `std::optional<T>` framing ([0]/[1,x], has_value>1 malleability guard); only used by carrot offchain. |
| `serialization.h` | M | serialization | N | N | — | `BEGIN_SERIALIZE_OBJECT_FN` variadic extra param; `DECLARE_SERIALIZE_OBJECT`. Wallet-only. |
| `variant.h` | M | serialization | Y | Y | low | adds `std::variant<>` support (trait/type-map/SFINAE/`DISABLE_DEFAULT_VARIANT_SERIALIZATION`); read path unified; `variant_write_visitor` no longer extends `boost::static_visitor<bool>`. **Consensus types (`txout_target_v`,`txin_v`) stay boost::variant → codec unchanged.** |

**serialization rank drivers (all LOW for inflation):** JSON codec ≠ binary consensus codec; binary
block serialization (`cryptonote_basic.h`) has its own HF gate + `FCMP_PLUS_PLUS_MAX_LAYERS` bound.
JSON `to_script` mis-decode bounded to RPC ingestion — cross-check `handle_incoming_txs` from JSON RPC
re-serializes before binary validation. `std::variant` refactor behavior-preserving for consensus types.

---

## 7. consensus_misc  (HF schedule / config / checkpoints · in-charter: PARTIAL)

Owning pages: `handbook/components/hardforks.md` (split=HIGH), `checkpoints.md`, `_src-root.md`,
`blocks.md`. HF17/18 schedule + REJECT_ gates + `HASH_KEY_TXHASH_AND_TREE_ROOT` = in-charter.
Block-weight/fee renames + P2P constants = **OOC**.

| file | chg | comp | cons | seam | rank | what changed |
|---|---|---|---|---|---|---|
| `src/hardforks/hardforks.cpp` | M | hardforks | Y | Y | med | HF17/HF18 in all 3 net tables. **Mainnet HF17/18 = 'Mock values for tests'** at 2689609/2689610 (1-2 blocks after HF16=2689608); mainnet is at ~3.66M → HF17 would activate immediately if run on mainnet. Testnet HF17=3012000, HF18=3012720. **Stagenet has NO HF17/18.** |
| `src/checkpoints/checkpoints.cpp` | M | checkpoints | Y | N | low | top mainnet checkpoint 3609000→3661900 (below any HF17 point; pre-FCMP++ chain segment). |
| `src/cryptonote_config.h` | M | _src-root | Y | Y | med | `HF_VERSION_FCMP_PLUS_PLUS=17`,`HF_VERSION_CARROT=17`,`HF_VERSION_REJECT_{UNLOCK_TIME,LARGE_EXTRA,UNMIXABLE_V1,MANY_MINER_OUTPUTS}=17`,`HF_VERSION_2026_SCALING=17`,`MAX_HF_VERSION=18`. `FCMP_PLUS_PLUS_MAX_{INPUTS=128,OUTPUTS=16,MINER_OUTPUTS=10000,TX_WEIGHT=178063,LAYERS=12}`. `..._FULL_REWARD_ZONE_V17=625000`. Surge factor rename +`_V17=8` (was 50). Fee ref weight rename +`_V17=12500`. `HASH_KEY_TXHASH_AND_TREE_ROOT`. P2P constants (OOC). |
| `src/blocks/checkpoints.dat` | M | blocks | Y | N | — | compiled checkpoint data for 3661900. No structural change. |

**consensus_misc rank drivers:**
- **hardforks.cpp:77-79** — mainnet HF17/18 MOCK heights → **premature HF activation** surface if beta
  binary connected to mainnet/mainnet-fork (checkpoint 3661900 exists but no FCMP tree built). Not a
  crypto bypass; deployment gating. (MEDIUM.)
- **cryptonote_config.h:299 / tx_verification_utils.cpp:740** — `HASH_KEY_TXHASH_AND_TREE_ROOT` for
  FCMP++ input-verification-ID binding. If it collides with / is a prefix of
  `HASH_KEY_TXHASH_AND_MIXRING`, cross-scheme verification-ID aliasing → a spend proof could satisfy
  another tx's check (double-spend class, proof-binding layer; relative of TARGET #1). Cross-check the
  two hash keys are distinct, neither a prefix. (MEDIUM.)
- **cryptonote_config.h:232-235** — fixed `FCMP_PLUS_PLUS_MAX_TX_WEIGHT=178063` cap vs actual proof
  size(inputs,layers); 10000-output coinbase vs surge `_V17=8`. (LOW-MED — DoS/proof-size, not emission.)

---

## 8. peripheral  (wallet / rpc / p2p / cryptonote_protocol / device* / utilities · in-charter: PARTIAL)

Owning pages: `handbook/components/{wallet,rpc,p2p,cryptonote_protocol,device,device_trezor,daemon,
blockchain_utilities,common,simplewallet}.md` (all shallow / non-consensus). In-charter touchpoints:
wallet FCMP++ tx-builder, scanning commitment verification, key-image derivation, blockchain_import
tree maintenance. Bulk is **OOC** (network/display/cold-signing plumbing).

**In-charter / consensus-relevant peripheral files:**

| file | chg | comp | cons | seam | rank | what changed |
|---|---|---|---|---|---|---|
| `src/wallet/wallet2.cpp` | M | wallet | Y* | Y | med | `do_carrot_tx_construction` via tx_builder; scan/decodeRct → scanning_tools; key-image → `carrot::key_image_device_composed`; FCMP++ unlock-time check; **removed wallet guards** (see Moves/removed). `sanity_check()` NOT reached for Carrot `create_transactions_2` (early return ~L10697). *Wallet-side; node backstops.* |
| `src/wallet/tx_builder.cpp` | A | NEW-SURFACE | Y* | Y | med | FCMP++ wallet builder: BP+ range proof; `make_carrot_rerandomized_outputs_nonrefundable`; spend_device SAL signing; post-signing self-check `ver_non_input_consensus`+`verRctNonSemanticsSimple` (~L1119-1141). `input_amount_total()` = fee+sum(outputs). |
| `src/wallet/tx_builder.h` | A | NEW-SURFACE | Y* | Y | low | `pending_tx` (construction_data = `std::variant<PreCarrot…,CarrotTransactionProposalV1>`). |
| `src/wallet/scanning_tools.cpp` | A | NEW-SURFACE | Y* | Y | low | incoming scan; `view_incoming_scan_pre_carrot_enote` checks `C'=zG+aH` vs `outPk.mask` (commitment verification preserved); Carrot → carrot_core. |
| `src/wallet/scanning_tools.h` | A | NEW-SURFACE | Y* | Y | low | `enote_view_incoming_scan_info_t` (amount, blinding factor, `use_biased_hash_to_point`). |
| `src/wallet/wallet2.h` | M | wallet | Y* | Y | low | types **MOVED** to `wallet2_basic::`; `pending_tx.construction_data`=variant; FCMP tree-cache members `m_curve_trees`,`m_tree_cache`. |
| `src/wallet/wallet2_basic/wallet2_types.h` | A | NEW-SURFACE | Y* | N | low | canonical `transfer_details`; `amount_commitment()`=`rct::commit`/`zeroCommitVartime`. |
| `src/rpc/core_rpc_server.cpp` | M | rpc | Y* | Y | low | `on_get_path_by_unified_id_bin`; `set_init_tree_sync_data` (locked outputs+last-path for wallet tree seeding). Wrong locked-output delivery → wallet builds proofs vs wrong tree (availability, not inflation). |
| `src/rpc/core_rpc_server_commands_defs.h` | M | rpc | Y* | Y | low | `init_tree_sync_data_t`; `GET_PATH_BY_UNIFIED_ID_BIN`; block FCMP fields. |
| `src/blockchain_utilities/blockchain_import.cpp` | M | blockchain_utilities | Y | Y | med | adds `collect_transparent_amount_commitments`+`handle_fcmp_tree` to offline import; wrong transparent commitments → offline tree diverges from live tree. |

**OOC peripheral (catalogued, not deep-audited):** `src/wallet/{hot_cold.*,hot_cold_serialization.h,
wallet2_basic/wallet2_{boost,cocobo}_serialization.h, wallet2_basic/CMakeLists.txt,
tx_builder_serialization.h, fee_algorithm.h, fee_priority.h(M)/.cpp(D), node_rpc_proxy.*,
wallet_errors.h, wallet_rpc_server.cpp, api/wallet.cpp, api/pending_transaction.cpp, CMakeLists.txt}`;
`src/rpc/{core_rpc_server.h, daemon_handler.cpp, zmq_pub.*}`;
`src/cryptonote_protocol/{cryptonote_protocol_handler.inl, cryptonote_protocol_defs.h,
request_manager.cpp/.h (A), txrequestqueue.h (A), cryptonote_protocol_handler[.h,_common.h],
levin_notify.*, block_queue.cpp}`; `src/p2p/{net_node.cpp/.h/.inl, net_node_common.h, CMakeLists.txt}`;
`src/device/{device_ledger.cpp, device_cold.hpp, device_io_hid.hpp}`;
`src/device_trezor/*` (namespace migration to `wallet2_basic::`, no logic);
`src/daemon/{main.cpp, command_line_args.h, rpc_command_executor.cpp}`;
`src/blockchain_utilities/{ancestry,blackball,depth,export,prune,prune_known_spent_data,stats,usage}.cpp`;
`src/common/{merge_sorted_vectors.h (A), container_helpers.h, perf_timer.h}`;
`src/simplewallet/simplewallet.cpp`.

**peripheral rank drivers (wallet-defense gaps; node backstops with `verRctNonSemanticsSimple` +
`ver_non_input_consensus`):**
- **wallet2.cpp:10678-10697 / 11376** — Carrot `create_transactions_2` skips `sanity_check()`
  (pre-Carrot calls it at 11376). Wallet-side double-payment/loss risk if carrot_impl proposal
  fee/change accounting is wrong; node enforces commitment balance at acceptance. (MEDIUM — wallet
  defense gap, not node-level inflation.)
- **wallet2.cpp:2536/2543** — removed overflow guard on `tx_money_got_in_outs` accumulation (now
  `@TODO`). Wallet balance accounting, not consensus. (LOW.)
- **core_rpc_server.cpp:632-715** — `set_init_tree_sync_data` wrong tree seeding → membership proofs
  rejected by node (denial-of-spend, not inflation). (LOW-for-inflation / MED-for-availability.)

---

## Moves (relocations, renames, behavioral reroutes — load-bearing)

Catalogued separately because a move can silently change which check fires. Direction matters:
**narrowing** moves (added gates / stronger asserts) vs **rerouting** moves (verification taken off
one path onto another).

**A. Verification rerouted from legacy proof path → FCMP++ path (highest scrutiny):**
- **CLSAG → `fcmp_pp::verify`.** For `RCTTypeFcmpPlusPlus`, spend-authorization (SAL) + membership +
  key-image linkage moved out of `verRctNonSemanticsSimple`'s CLSAG branch into
  `fcmp_pp::verify(...)` (rctSigs.cpp ~L1532/1774). Key-image binding + tree-root check are
  **delegated to `fcmp_pp::`, not enforced in ringct**. Pairs with `ver_input_proofs_fcmps`
  (tx_verification_utils.cpp:686). RISK pairing: every FCMP accept path must ALSO run
  `verRctSemanticsSimple`/`ver_mixed_rct_semantics` (balance+range), else FCMP membership alone passes
  while balance is skipped → malformed-commitment inflation (removed-checks-pass finding, rank HIGH).
- **Balance equality reroute.** `sumPseudoOuts==sumOutPks+fee` runs inside `verRctSemanticsSimple`
  via `ver_mixed_rct_semantics` ← `ver_non_input_consensus_templated`. In BASE this only ran for
  simple/bulletproof; in FORK FCMP++ reaches it via `is_rct_bulletproof_plus()==true`, so the Pedersen
  balance check now fires in the **non-input** consensus path (earlier, before batch FCMP++ proof
  verify). Correct only if FCMP++ is classified simple-style. (TARGET #2 anchor.)
- **`verRctNonSemanticsSimple`/`verRct` call site moved** from deleted `tx_verification_utils.cpp`
  helpers `expand_tx_and_ver_rct_non_sem`/`…_full…` into `ver_input_proofs_rings` (still per-tx in
  `check_tx_inputs`).
- **Key-image (L) well-formedness SPLIT across two proofs (monero-oxide).** Legacy CLSAG enforced
  `L=x*Hp(O)` inline; now **SAL binds `L=x*I_tilde` only** (sal/mod.rs:391-402) and **FCMP `first_layer`
  separately binds `I_tilde→I→Hp(O)`** into the leaf tuple (circuit.rs:83-149). Neither proof alone
  closes `L→Hp(O)`; soundness is their conjunction. (Analog of legacy I3.)
- **Amount/commitment binding moved OUT of spend-auth.** SAL does **not** constrain `C_tilde`
  (transcripted only); `C_tilde` bound solely by FCMP membership (C in leaf) + C++ commitment-sum.
  Balance is NOT proven in monero-oxide. (TARGET #2 — top active hunt.)

**B. Key-image generation formula moved.** Legacy `L=k_s*Hp(Ko)` → FCMP++ `L=k_gi*Hp(Ko)` with
`k_gi=H_n[s_gp](K_ps)`; canonical interface `carrot_core/device.h:generate_image_scalar_mult_hash_to_point`
with `use_biased` flag (legacy biased vs FCMP++ unbiased Hp). Wrong dispatch → wrong key image.

**C. Block Merkle-root semantics moved.** `get_tx_tree_hash(block)` → `get_block_content_hash(block)`;
for HF≥17 includes `fcmp_pp_n_tree_layers` + `fcmp_pp_tree_root` as fixed slots (2,3) before tx
hashes. Old symbol retained as legacy decl, implementation gone. **Consensus-critical**: a non-upgraded
node computes a different HF17+ block hash.

**D. Output-type allowlist moved + strengthened.** View-tag output-type allowlist + same-type-in-tx
rule DELETED from `cryptonote_format_utils.cpp::check_outs_valid`, RELOCATED into `check_output_types`
(blockchain.cpp dispatch), extended for `txout_to_carrot_v1` per `HF_VERSION_CARROT`, **adds new
binding**: carrot output ↔ `RCTTypeFcmpPlusPlus`, tagged_key ↔ `RCTTypeBulletproofPlus`. Narrowing.

**E. Tx min/max version gate moved** from inline `check_tx_inputs`/`ver_non_input_consensus_templated`
into shared `get_minimum_transaction_version()`/`get_maximum_transaction_version()` (now also enforces
a MIN). Equivalent thresholds.

**F. Key-image double-spend guard preserved across the reroute (CLOSED — TARGET #1).**
`have_tx_keyimg_as_spent()` (core) runs for EVERY input incl FCMP++ **before** the FCMP `continue`
(blockchain.cpp:3921). DB-level `add_spent_key`/`remove_spent_key` MOVED within `db_lmdb.cpp` but the
`MDB_NODUPDATA`+`MDB_KEYEXIST→KEY_IMAGE_EXISTS` guard is byte-for-byte preserved. Unified cross-scheme
spent set (consistent with `cross-scheme-spent-set.md`).

**G. NIC reorder.** `ver_non_input_consensus` moved AFTER fee check in `tx_pool.cpp::add_tx`
(functionally equivalent; no check dropped).

**H. C++ API exposures (anon-ns → public).** `make_dummy_bulletproof[_plus]`,`make_dummy_clsag`
(rctSigs.cpp → `rct::`). `pre_rct_output_data_t`,`pre_rct_outkey`,`outkey` (db_lmdb.cpp anon-ns →
`blockchain_db.h`; `outkey` now carries `unified_id`). `fe_pow22523`,`fe_frombytes_vartime`
(inlined-static → exported in crypto-ops.c; now shared by legacy Elligator AND FCMP++ sqrt — a bug
propagates to both).

**I. Curve-tree lifecycle placed in BASE class** `blockchain_db.cpp` (not LMDB subclass) → tree-management
policy not overridable per-backend.

**J. Wallet type relocations.** `wallet2::transfer_details`→`wallet2_basic::`; `wallet2::pending_tx`→
`tools::wallet::pending_tx` (construction_data → `std::variant`); `wallet2::hashchain`→`wallet2_basic::`
(`trim()`→`pop_oldest()`, +`set_top_block()`). Legacy `scan_output`+`decodeRct`+overflow guards →
`scanning_tools.cpp::view_incoming_scan_pre_carrot_enote` (commitment `C'==C` preserved; overflow guard
NOT carried over, `@TODO` wallet2.cpp:2543).

---

## New-component surface

Entirely-new trees with **no legacy handbook equivalent**. Mapped here so future audit anchors them
explicitly rather than to a legacy component.

### fcmp_pp  (`src/fcmp_pp/`, 22 files A · in-charter: YES)
C++ prove/verify layer + curve-tree construction + Rust FFI bridge. The **consensus accept/reject
gate** for FCMP++ inputs replacing CLSAG/MLSAG.
- **`prove.cpp` / `prove.h`** (cons,seam): `fcmp_pp::verify()` = new accept gate (called rctSigs.cpp
  1532/1774); `make_balanced_rerandomized_output_set` (prover-side balance enforcer, prove.cpp:113-179);
  rerandomize/prove/verify SAL+membership.
- **`fcmp_pp_types.cpp` / `.h`** (cons,seam): proof (de)serialization — **`C_tilde` deliberately
  EXCLUDED from serialized proof bytes** (fcmp_pp_types.cpp:258-259) and **re-injected from
  `pseudo_outs` at deserialize** (L315). `OutputPair` variant (LegacyOutputPair vs CarrotOutputPairV1)
  + `use_biased_hash_to_point` dispatch (biased=Legacy, unbiased=CarrotV1). Proof-length helpers
  checked in `verRctSemanticsSimple`.
- **`fcmp_pp_crypto.cpp` / `.h`** (cons): torsion clearing/check; `torsion_check_vartime` **self-labeled
  WARNING: unvetted, needs academic review** (L261-264); point→Weierstrass; `scalarmult_and_add`.
- **`curve_trees.cpp` / `.h`** (cons,seam): leaf-tuple `{O_x,O_y,I_x,I_y,C_x,C_y}` (amount commitment C
  embedded → tree root commits all input commitments); `output_to_tuple` derives `I=Hp(O)` from
  **original** output_pubkey before torsion-clearing (L140); chunk widths SELENE=38/HELIOS=18 (consensus
  constants).
- **`tower_cycle.cpp` / `.h`** (cons,seam): Selene/Helios curve classes; `hash_grow`→Rust FFI;
  `point_to_cycle_scalar` cross-cycle bridge.
- **`fcmp_pp_rust/src/lib.rs`** (cons,seam): FFI prove/verify SAL+membership; batch verifiers;
  `ScalarDecomposition::new`→None for zero scalar → returns -2 (prove failure, not silent zero blind).
- **`fcmp_pp_rust/fcmp++.h`** (cons,seam): `FcmpInputCompressed{O~,I~,R,C~}` (4×32, static_assert no
  pad); `FCMP_PP_SAL_PROOF_SIZE_V1=12*32`, `FCMP_PP_INPUT_TUPLE_SIZE_V1=3*32`.
- **`fcmp_pp_serialization.h`** (cons): variant tags LegacyOutputPair 0x70 / CarrotOutputPairV1 0x71.
- Wallet-side / build-only (not consensus): `tree_cache.{h,cpp}`, `tree_sync.h`, `CMakeLists.txt`,
  `fcmp_pp_rust/{CMakeLists.txt,Cargo.toml,Cargo.lock,.gitignore}`, `ffi_api_c_compat.c`.

**fcmp_pp top finding:** `fcmp_pp_types.cpp:258-259,315` **C_tilde split** — C_tilde omitted from proof
bytes, sourced from `pseudo_outs` at verify; membership proof must bind C~ to leaf C in the Rust
`fcmps` layer (`Input::new(O~,I~,R,C~)`+`Fcmp::verify`). If that binding is incomplete an attacker
substitutes a different pseudo_out and membership still verifies → inflation (TARGET #2, rank HIGH).
Confirm byte-identity: C++ balance summation `pseudoOuts` == Rust `Input.C_tilde`.

### carrot_core  (`src/carrot_core/`, ~30 files A · in-charter: PARTIAL)
Amount-commitment construction + key hierarchy + spend-auth device interface in-charter; address
derivation / scanning / view-tags / Janus = **OOC**.
- **In-charter:** `carrot_enote_types.h` (`CarrotEnoteV1.amount_commitment` → `outPk[i].mask` seam;
  `CarrotCoinbaseEnoteV1` PLAINTEXT amount, no C_a); `enote_utils.{h,cpp}` (amount blinding factor
  `k_a=H_n[s^ctx_sr](a,K^j_s,enote_type)`; `C_a=rct::commit(amount,k_a)`; `try_get_carrot_amount` tries
  PAYMENT then CHANGE); `payment_proposal.{h,cpp}` (`get_output_proposal_parts` L125-171 builds C_a;
  **coinbase k_a=1** `sc_1` L141; `@TODO` missing internal-selfsend sanity L419);
  `device.h` (`generate_image_scalar_mult_hash_to_point` L204, `use_biased` flag — key-image primitive);
  `account_secrets.{h,cpp}` (`K_s=k_gi*G+k_ps*T`; `k_gi=H_n[s_gp](K_ps)`).
- **OOC:** `scan.{h,cpp}`, `scan_unsafe.{h,cpp}`, `address_utils.*`, `destination.*`, `core_types.h`,
  `hash_functions.*`, `config.h`, `device_ram_borrowed.*`, `device.cpp`, `exceptions.h`,
  `transcript_fixed.h`, `output_set_finalization.*` (wallet construction guards — bypassable by a
  malicious builder, NOT consensus), `CMakeLists.txt`.

**carrot_core top finding:** `device.h:204` `use_biased` flag — wrong dispatch → key image computed
with wrong Hp variant vs leaf-committed → potential double-spend (rank HIGH; trace carrot_impl call
sites). Plus `carrot_enote_types.h:70-84` coinbase has no C_a; insert side uses `zeroCommitVartime(amount)`
while proposal builds `k_a=1` commitment — confirm same formula both sides (rank MED).

### carrot_impl  (`src/carrot_impl/`, 38 files A · in-charter: PARTIAL)
Wallet tx-building. Three narrow in-charter seams; majority address-derivation = **OOC**.
- **In-charter seams:** `output_opening_types.{h,cpp}` (`amount_commitment_ref`/`to_output_pair` —
  reconstructs the commitment fed into the FCMP++ leaf: legacy=`rct::commit`, Carrot=on-chain C_a,
  coinbase=`zeroCommitVartime`=commit(amount,1); both CarrotV1/V2 → `CarrotOutputPairV1`);
  `key_image_device.h` + `key_image_device_composed.{h,cpp}` (`derive_key_image`=`x*Hp(O)`; burning-bug/
  Janus responsibility shifted to caller; legacy-k_s vs Carrot-k_gi dispatch via AddressDeriveType);
  `key_image_device_precomputed.{h,cpp}` (lookup-only); `spend_device.h` + `spend_device_ram_borrowed.{h,
  cpp}` (SAL signing; KI consistency cross-check `ki==p.first`); `tx_builder_inputs.{h,cpp}`
  (**`make_carrot_rerandomized_outputs_nonrefundable`** supplies blinding-factor sums to
  `fcmp_pp::make_balanced_rerandomized_output_set`; `verify_rerandomized_output_basic` recompute+memcmp;
  perf bug L144 reserve-on-self, data still correct); `format_utils.{h,cpp}` (`store_carrot_to_transaction_v1`
  sets `rct_type=RCTTypeFcmpPlusPlus`; bridges to cryptonote_basic).
- **OOC:** `tx_builder_outputs.*`, `tx_proposal.h`, `tx_proposal_utils.*` (128-bit balance sanity —
  wallet-side), `multi_tx_proposal_utils.*`, `input_selection.{h,inl,cpp}`, `carrot_chain_serialization.h`,
  `carrot_offchain_serialization.h`, `address_device*.{h,cpp}`, `address_utils.*`, `subaddress_index.h`,
  `subaddress_map*.{h,cpp}`, `CMakeLists.txt`.

**carrot_impl top finding:** `output_opening_types.cpp:226,329-330` coinbase commitment reconstruction
(`zeroCommitVartime`, blinding factor `rct::I`=1) must match what the curve-tree insert side stores —
cross-check the coinbase→leaf path in `cryptonote_core/blockchain` (rank MED). Burning-bug/Janus
responsibility shift (key_image_device.h:49-51) is wallet-side only; consensus KI dedup unaffected.

### monero-oxide-rust  (`$STAGING/monero-oxide`, @0e438aed · in-charter: YES)
Off-tree Rust proof crypto behind the FFI. SAL key-image binding, FCMP leaf-tuple (O,I,C) binding,
GBP balance/range soundness — all directly inflation-relevant.
- **`monero-oxide/ringct/fcmp++/src/sal/mod.rs`** (cons,seam): SAL proof; `L=x*I_tilde-U*(r_i*x)`
  (L247); 4 GSP statements into Ed25519 BatchVerifier; L-statement binds L to I_tilde via s_alpha, U via
  s_z (L391-402; analog I3). **SAL binds L only to I_tilde, not on-chain I=Hp(O); C_tilde transcripted
  but NEVER constrained** — balance deferred to FCMP membership + C++ summation.
- **`crypto/fcmps/src/circuit.rs`** (cons,seam): `first_layer` (L83-149) proves
  `O~=O+o_blind*T, I~=I+i_blind*U, R=i_blind*V+i_blind_blind*T, C~=C+c_blind*G` via `incomplete_add_pub`,
  then `tuple_member_of_list` over [O.x,O.y,I.x,I.y,C.x,C.y] (L148). Binds the FULL (O,I,C) leaf tuple
  (analog A13/A14). `i_blind_u.dlog==i_blind_v.dlog` cross-binding ties I's U-blind/V-blind to same i_blind.
- **`crypto/fcmps/src/gadgets/interactive.rs`** (cons): `tuple_member_of_list` (L13-57) — 6 coords w/
  per-coord Fiat-Shamir challenges sampled after commitments, then `member_of_list`.
- **`crypto/fcmps/src/gadgets/mod.rs`** (cons): `member_of_list` = product-of-differences==0;
  `incomplete_add_pub` completeness gap (equal-x) probe point.
- **`crypto/fcmps/ec-gadgets/src/dlog.rs`** (cons): divisor-based dlog gadget (membership soundness
  heart). **dlog 'bits' NOT constrained to bits** (L357-362, 537-540) — soundness rests entirely on
  divisor argument (analog A19/A34).
- **`crypto/fcmps/src/lib.rs`** (cons,seam): `Fcmp::verify` (L762-988) — **trusts caller-supplied
  `layers`** (doc L749-754 warns caller MUST check claimed==actual); root_blind PoK (L892-935); two GBP
  statements (Selene/Helios); `Output::new`/`Input::new` reject identity O/I/C; transcript binds tree
  root+all input tuples.
- **`monero-oxide/ringct/fcmp++/src/lib.rs`** (cons,seam): FFI `verify` (L234-267) requires
  `inputs.len()==key_images.len()`; per input SAL.verify + rebuild `fcmps::Input`; one `Fcmp.verify`.
  **key_image (L) torsion/identity NOT checked here — trusted from C++ caller** (Point::key_image gate
  in ed25519/point.rs not invoked on this path).
- **`crypto/generalized-bulletproofs/src/arithmetic_circuit_proof.rs`** (cons): GBP AC proof — soundness
  backbone (analog A19). Prover witness-consistency checks are `cfg(debug_assertions)` only (release
  prover may emit garbage — prover-side, not a verifier gap).
- **`crypto/generalized-bulletproofs/src/inner_product.rs`** (cons): IPA (Protocol 2); `t_caret=<l,r>`.
- **`crypto/generalized-bulletproofs/src/transcript.rs`** (cons): Blake2b512 FS; `challenge()` asserts
  non-zero; read_point/read_scalar enforce canonical encoding. **Commitment vector LENGTHS not
  transcripted** (L179) — wrong layer count is where transcript binding could diverge.
- **`crypto/fcmps/src/tape.rs`** (cons): witness→Pedersen vector commitments; layout determines which
  committed scalars constraints reference (prove/verify share append order).
- **`crypto/helioselene/src/point.rs`** (cons): Helios/Selene prime-order (cofactor 1) point arith;
  canonical from_bytes; no torsion concern.
- **`monero-oxide/ed25519/src/point.rs`** (cons,seam): Ed25519 Point; **`key_image()` (L186-196) rejects
  identity + non-torsion-free** — the torsion gate that **must be invoked by the C++/FFI caller** before
  passing key_images into verify (NOT called within SAL/FCMP path).
- **`monero-oxide/ed25519/src/scalar.rs`** (cons): scalar read rejects unreduced/non-canonical → SAL
  responses can't be malleated.
- **`crypto/divisors/src/ec.rs`** (cons): prover-side divisor construction; verifier re-evaluates →
  completeness surface.

**monero-oxide top findings:**
- `fcmp++/src/lib.rs:234` + `ed25519/point.rs:186` — **key image L trusted, NOT torsion-checked on the
  verify path**; small-order component could yield a distinct stored key image for the same output →
  double-spend. Confirm the C++ seam invokes the torsion check at the exact point used for the
  `spent_keys` LMDB lookup. (HIGH — double-spend, legacy I3/B-series.)
- `sal/mod.rs` vs C_tilde — SAL imposes NO algebraic constraint on C_tilde; only FCMP first_layer +
  C++ sum tie it to a real amount. If C++ balance reads C_tilde from a different field than the bytes
  fed to `fcmps::Input::new` (lib.rs:261-263), inflation. (HIGH — TARGET #2.)
- `ec-gadgets/dlog.rs:537-540` + circuit.rs i_blind_u==i_blind_v — if any path constructs the two
  i_blind claims from independent committed vars (tape append-order refactor / batched challenge reuse),
  key image decouples from proven I=Hp(O) → key-image forgery. Audit verifier tape (lib.rs:818-854)
  clones i_blind_v.dlog from i_blind_u.dlog. (MED-HIGH.)
- `fcmps/lib.rs:762` trusts `layers`; transcript.rs:179 doesn't bind vector lengths — if C++ passes a
  `layers` from attacker proof framing rather than canonical tree height, a proof over a forged sub-tree
  could verify → membership bypass / inflation. Confirm C++ pins `layers`=on-chain tree height and
  `tree`=consensus root for the spending block. (MED.)

---

## Cross-component inflation seam roll-up (rank-ordered, for the inspection plan)

| rank | seam (component / anchor) | class | one-line |
|---|---|---|---|
| HIGH | ringct rctSigs.cpp:1438-1444 ↔ fcmp_pp / monero-oxide | TARGET#2 balance | FCMP++ balance via BP+ path; outPk.mask↔BP+ V binding is the only inflation guard. |
| HIGH | fcmp_pp_types.cpp:315 ↔ rctSigs pseudoOuts ↔ oxide Input.C_tilde | TARGET#2 | C_tilde split: byte-identity of balance pseudoOut vs membership-bound C must hold. |
| HIGH | cryptonote_core blockchain.cpp:~4639 fast_check | I3 input-proof | FCMP++ proofs skipped under PER_BLOCK_CHECKPOINT fast_check. |
| HIGH | cryptonote_core tx_verification_utils ver_input_proofs_fcmps ∥ verRctSemanticsSimple | balance pairing | Every FCMP accept path must pair membership-verify with balance/range; verID cache must not skip semantics. |
| HIGH | oxide ed25519/point.rs:186 ↔ C++ spent_keys lookup | double-spend | key image torsion gate not invoked on verify path; confirm C++ invokes it at the dedup point. |
| HIGH | crypto-ops-data.c:42-46 isogeny consts (TODO) ↔ fcmp_pp_crypto.cpp | leaf forgery | unaudited isogeny constants → membership proof for non-existent output. |
| HIGH | cryptonote_basic get_commitment:1113 ↔ FCMP++ leaf (coinbase) | leaf commitment | v2-coinbase outPk.mask branch → garbage commitment into leaf. |
| HIGH | blockchain_db.cpp:233 add_transaction transparent_amount_commitments | leaf commitment | caller-controlled commitment map = new trust boundary for miner-tx leaf. |
| MED-HIGH | crypto.cpp unbiased ↔ fcmp_pp_types dispatch / carrot device use_biased | key-image | biased/unbiased Hp misdispatch → key-image mismatch / double-spend. |
| MED-HIGH | oxide dlog.rs / circuit.rs i_blind_u==i_blind_v | key-image forgery | shared-dlog binding only via honest tape construction. |
| MED | consensus_misc HASH_KEY_TXHASH_AND_TREE_ROOT vs …_MIXRING | verID aliasing | confirm domain strings distinct, neither a prefix (proof-binding double-spend). |
| MED | oxide fcmps/lib.rs:762 caller `layers` | membership bypass | C++ must pin layers=tree height, tree=consensus root. |
| MED | cryptonote_basic get_block_content_hash:1827 tree_root | tree integrity | raw ec_point root, no validity check at this layer. |
| MED | cryptonote_basic timelock conversion:509 / blockchain_db add_block off-by-one | early unlock | time→block + height attribution → premature spend eligibility. |
| LOW | rctOps zeroCommitVartime H_TABLE | leaf commitment | must equal 1*G+amount*H for all 64-bit amounts. |
| LOW | serialization JSON to_script / variant.h | RPC mis-decode | JSON≠binary consensus codec; bounded to RPC ingestion. |

**Carrot scope reminder:** every `OOC` item above (address derivation, scanning, view-tags, Janus,
wallet privacy guards, P2P/RPC/display/cold-signing plumbing) is catalogued for completeness only and
is OUT-OF-CHARTER for inflation; it is in-charter solely where it touches amount commitments, balance,
or spend authorization (the in-charter rows of carrot_core/carrot_impl above).
