# T-DS — Key-image torsion gate on the FCMP verify path

**Verdict: REFUTED — Phase-A static.** The Rust `FcmpPlusPlus::verify` trusting a caller-supplied
`L` (no torsion check) is fully backstopped: the unconditional C++ subgroup gate
`scalarmultKey(ki, curveOrder()) == identity` runs on **every novel-block spent_keys-insert path
before the insert**, on the **same bytes** that are stored and that the FCMP proof binds. A
torsion-free key image is unique per output, so the "add a small-order component → distinct stored
KI → double-spend" attack is impossible. Checkpoint-zone skip is delegated to **T-FAST**.

Pins: FORK `8ed2f78`, monero-oxide `0e438aed`.

---

## Risk hypothesis (from the plan)

`L` passed into `FcmpPlusPlus::verify` is caller-trusted; the Rust torsion gate
(`ed25519/src/point.rs` `key_image()`) is NOT called on the verify path. If a small-order component
can be added to `L` while SAL still verifies, the same output yields a *distinct* stored key image →
the unified `spent_keys` table misses it → double-spend. Kill criterion: show the `l·KI==identity`
subgroup check gates every consensus path that can insert into `spent_keys`, on the same bytes.

## The gate and its mathematical completeness

`core::check_tx_inputs_keyimages_domain` (`cryptonote_core.cpp:1109-1121`), for every `txin_to_key`:
- `:1115` reject if `ki2rct(k_image) == identity`;
- `:1117` reject if `scalarmultKey(ki2rct(k_image), curveOrder()) != identity`.

Ed25519 has group order `8·l` (`l` prime). Any point `P = Q + T` with `Q` in the prime-order
subgroup and `T` torsion (order | 8). Then `l·P = l·T` (since `l·Q = id`), and because `gcd(l,8)=1`,
`l·T` has the same order as `T`. So `l·P == identity ⇔ T == identity ⇔ P is torsion-free`. The gate
is therefore **exactly** the "KI ∈ prime-order subgroup" test — the complete torsion/subgroup
defense — and identity is rejected separately. A torsion-free curve point is the unique
prime-order representative; you cannot add a nonzero small-order component and remain torsion-free
(the sum carries `T`, caught by `:1117`). The distinct-KI-for-same-output attack is closed.

## Residual (a) — gate reached on every spent_keys-insert path, before insert

The gate lives in `check_tx_semantic` (`cryptonote_core.cpp:954`), which is invoked per-tx by
`ver_non_input_consensus` (`tx_verification_utils.cpp:382`). Call sites:
- **Main-chain block add** (`handle_block_to_main_chain`): `blockchain.cpp:4629`, under
  `#if PER_BLOCK_CHECKPOINT / if(!fast_check)`. Runs on `extra_block_txs` (all non-coinbase txs)
  **before** the block's txs are stored. Storage (`add_transaction` → `add_spent_key`,
  `blockchain_db.cpp:209`) happens later in the same routine ⇒ gate-before-insert.
- **Alt-chain block** (`handle_alternative_block`): `blockchain.cpp:2195`, **unconditional** (no
  fast_check guard).
- **Pool/relay**: `core::check_tx_semantic` is the pool semantic check; the pool does not write
  `spent_keys` (only block add does), so it is not itself an insert path — but it applies the same
  gate before relay.
- **Reorg re-add**: popped blocks are re-added through the same `handle_block_to_main_chain` path ⇒
  same gate.
- **Checkpoint zone (`fast_check==true`)**: gate AND the FCMP batch verify AND per-tx dedup are all
  skipped together under the identical `!fast_check` guard — but these are baked-checkpoint
  historical blocks whose content (incl. no-double-spend) was validated when the checkpoint was
  minted; this is the pre-existing fast-sync behavior. Delegated to **T-FAST** (already its own
  target); not a novel-block bypass because the tip is never in the checkpoint zone.

## Residual (b) — identical bytes across check / proof / store

- Gate reads `ki2rct(tokey_in.k_image)` — a reinterpret of `txin_to_key.k_image`.
- `add_spent_key(boost::get<txin_to_key>(tx_input).k_image)` (`blockchain_db.cpp:209`) stores the
  same field, no re-encode.
- `check_fcmp_pp_expanded_tx` (`tx_verification_utils.cpp:77-82`) asserts
  `memcmp(vin[n].k_image, fcmp_ver_helper_data.key_images[n], 32) == 0`, and the Rust verify binds
  `key_images` to the SAL/membership proof. So the proven KI == the gated KI == the stored KI — one
  32-byte string throughout.

## Conclusion

The "missing Rust torsion check" is harmless: C++ guarantees every accepted key image is in the
prime-order subgroup before the proof runs and before any `spent_keys` write, on the exact bytes
that are stored and proven. T-DS is killed. The only carved-out path (checkpoint fast_check) is
T-FAST. This verdict also absorbs the **T-ISOG `fe_msqrt2b`** residual: even if the torsion
*optimization* (`torsion_check_vartime`, node-side tree build) had a false-positive, the consensus
KI subgroup gate independently rejects any torsion-bearing key image at verify time.

## Anchors

- `src/cryptonote_core/cryptonote_core.cpp:954` (call), `:1109-1121` (gate).
- `src/cryptonote_core/tx_verification_utils.cpp:382` (`ver_non_input_consensus`→`check_tx_semantic`),
  `:77-82` (KI byte-binding in `check_fcmp_pp_expanded_tx`).
- `src/cryptonote_core/blockchain.cpp:2195` (alt-block), `:4629` (main-chain, fast_check-guarded),
  `:155`/`:3553`/`:3876` (`have_tx_keyimg_as_spent` dedup).
- `src/blockchain_db/blockchain_db.cpp:209` (`add_spent_key`).
- monero-oxide `ringct/fcmp++/src/lib.rs:234-267` (verify trusts `L`); `ed25519/src/point.rs`
  `key_image()` torsion gate — NOT on the verify path, but backstopped by the C++ gate above.
