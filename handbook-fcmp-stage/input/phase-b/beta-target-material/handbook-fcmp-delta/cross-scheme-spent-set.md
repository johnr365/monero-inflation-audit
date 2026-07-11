# cross-scheme-spent-set.md — Action #2 result (the inspection-target-#1 gate)

**Question (HANDOFF action #2 / plan target #1):** How is the FCMP++ double-spend linking tag derived,
and **is the spent-set unified across the legacy → FCMP++ transition** — i.e. can an output already spent
under legacy ring-sig (key image recorded) be **re-spent under FCMP++** with a tag the legacy spent-set does
not recognize (or the converse)? This single answer decides whether inspection target #1 (cross-scheme
spent-set replay) is a live hunting ground or designed-out.

**Verdict: DESIGNED-OUT / CLOSED.** The FCMP++ linking tag *is* the legacy key image — same field, same
formula, same unified spent-set table, and the spent check runs *before* the RCT-type branch. The "same
output ⇒ same key image across both schemes" clause (the one thing that could have left a replay seam) is
**enforced by a complete binding chain**: the hash-to-point variant is bound to the output's immutable
on-chain target type, the key-image generator `I = Hp(O)` is committed in the consensus curve-tree leaf and
bound by the membership proof, and the verifier never recomputes `Hp(O)`. Chain verified end-to-end in both
the C++ tree (fork beta.2.0) and the Rust proof crate (monero-oxide @ `0e438aed`). See "R1 — resolved".

One genuinely separate target remains OPEN (not a replay seam): **mixed-tx balance summation across
schemes** (target #2) — tracked below, not part of this gate.

Method: static reads of the fork worktree at `$STAGING/monero-fcmp` (tag
`v0.19.0.0-beta.2.0`, commit `8ed2f782…`). No build, no network execution. Two independent Explore passes
(linking-tag derivation; spent-set check) plus direct reads of the decisive functions.

---

## Finding 1 — the FCMP++ linking tag IS the legacy key image (same field & formula)

- FCMP++ txs reuse the **legacy input struct** `txin_to_key`, carrying `crypto::key_image k_image`
  ("double spending protection") — **no new `txin_fcmp`/linking-tag input type**.
  `src/cryptonote_basic/cryptonote_basic.h:136-147`.
- Derivation is the **legacy key-image formula** `L = x · Hp(O)` (x = output one-time secret scalar,
  O = one-time output pubkey). The FFI verify entry documents it verbatim: *"L = x Hp(O), AKA key image"*.
  `src/fcmp_pp/fcmp_pp_rust/fcmp++.h:334-344` (verify), `:285-303` (prove emits `key_image_out[32]`).
  Generator side: `src/fcmp_pp/prove.cpp:86-88` → `crypto::derive_key_image_generator(onetime_address,
  use_biased_hash_to_point, I)` with `I = Hp(O)`.
- The proof itself (in `rctSigPrunable`) does not carry a *separate* tag: `reference_block`,
  `n_tree_layers`, `FcmpPpProof fcmp_pp` (opaque byte buffer), `FcmpVerifyHelperData fcmp_ver_helper_data`
  (tree root + `std::vector<crypto::key_image> key_images`, reconstructed at verify time, not serialized).
  `src/ringct/rctTypes.h:419-430`; `src/fcmp_pp/fcmp_pp_types.h:79,416-420`.

## Finding 2 — the spent-set is UNIFIED (one table, one check, checked before the type branch)

- Block/tx admission calls the **same** `have_tx_keyimg_as_spent(in_to_key.k_image)` for every input,
  and this runs **before** any FCMP++-specific handling. `src/cryptonote_core/blockchain.cpp:3876`
  (the FCMP++ branch is later, ~`:3883`; comment at `:3890`: *"continue so that key image spend check still
  executes for all key images"*).
- FCMP++ inputs feed that same check: key images are pulled straight from `txin_to_key.k_image`
  into the verify-helper, `blockchain.cpp:3652-3664`, and `tx_verification_utils.cpp:74-82` asserts the
  helper's key images equal the inputs' `k_image` byte-for-byte (no divergent tag path).
- DB layer: a **single** LMDB table `spent_keys`; `add_spent_key(k_image)` is called for **every**
  `txin_to_key` input regardless of RCT type. `src/blockchain_db/lmdb/db_lmdb.cpp:241,1337-1360`;
  `src/blockchain_db/blockchain_db.cpp:205-221`.
- Mempool: `tx_memory_pool::have_tx_keyimges_as_spent` iterates `txin_to_key` inputs into one
  `m_spent_key_images` map, type-agnostic. `src/cryptonote_core/tx_pool.cpp:1461-1487`.
- No `linking_tag` / `nullifier` / `spent_linking_tags` entry point or second table exists in
  blockchain.cpp / tx_pool.cpp / db_lmdb.cpp / blockchain_db.h.

**Consequence:** legacy and FCMP++ spends compete for the *same* uniqueness namespace. A replay is only
possible if the *same output* can be made to produce a *different* `k_image` under FCMP++ than it did (or
would) under legacy — which is exactly the biased/unbiased question below.

## Finding 3 — biased vs unbiased hash-to-point: legacy outputs keep the legacy hash (key images coincide)

There are now **two** hash-to-point functions and the key-image generator dispatches between them:
- `biased_hash_to_ec` = the classic Monero `cn_fast_hash` + `ge_fromfe_frombytes_vartime` + `mul8`
  — this is what legacy `generate_key_image` uses. `src/crypto/crypto.cpp:612-620,667-674`.
- `unbiased_hash_to_ec` = new BLAKE2b-512 → two `ge_fromfe` points summed. `crypto.cpp:622-648`.
- `derive_key_image_generator(pub, biased, ki_gen)` picks one. `crypto.cpp:660-665`.

The selector is **keyed on the output's opening-hint type**, and **legacy outputs select the biased
(legacy) hash**:
```
bool use_biased_hash_to_point(const OutputOpeningHintVariant &h):
    LegacyOutputOpeningHintV1   -> true    // biased = legacy hash
    CarrotOutputOpeningHintV1/V2 -> false  // unbiased (new outputs only)
    CarrotCoinbaseOutputOpeningHintV1 -> false
```
`src/carrot_impl/output_opening_types.cpp:353-368`.

So a **pre-fork (legacy) output spent under FCMP++** uses `LegacyOutputOpeningHintV1` → biased hash →
`Hp_biased(O)` → **identical key image** `L = x · Hp_biased(O)` to the one legacy `generate_key_image`
would produce. The unified `spent_keys` table therefore catches the cross-scheme replay **by design**.
New Carrot outputs use the unbiased hash, but they never existed pre-fork, so there is no legacy key image
for them to collide with — no replay surface there.

---

## R1 — resolved: the key image is invariant across schemes (the binding chain)

The one way target #1 could have stayed alive: `use_biased_hash_to_point` is selected **prover-side** on
the spend (the hint the spender supplies), so *if* the verifier let a prover freely choose `I =
Hp_unbiased(O)` for a *legacy* output, that output could be re-spent under FCMP++ with `L' ≠ legacy key
image` and the unified `spent_keys` check would miss it. Tracing the binding end-to-end shows the prover has
**no such freedom** — `L` is forced to the consensus value:

1. **Output target type is immutable on-chain data.** `to_output_pair(txout_target_v, C)` maps the output's
   *target variant* to the scheme: `txout_to_key`/`txout_to_tagged_key`/`txout_to_scripthash` →
   `LegacyOutputPair`; `txout_to_carrot_v1` → `CarrotOutputPairV1`.
   `src/cryptonote_basic/cryptonote_format_utils.cpp:2011-2031`. A pre-fork output is
   `txout_to_key`/`tagged_key`, fixed when it was created — a spender cannot reclassify it as carrot.
2. **The node fixes `I = Hp(O)` per that type when building the curve tree** (consensus, node-side):
   `derive_key_image_generator(O, use_biased_hash_to_point(output_pair), I)` with
   `use_biased_hash_to_point(OutputPair)` = `LegacyOutputPair→true (biased)`, `CarrotOutputPairV1→false`.
   `src/fcmp_pp/curve_trees.cpp:136-146`; `src/fcmp_pp/fcmp_pp_types.cpp:365-376`. This matches the legacy
   `generate_key_image` hash exactly (biased), so a legacy leaf's `I` = the legacy key-image generator.
3. **The leaf `(O, I, C)` — including `I` — is committed in the tree, and the tree root is in the block
   header** (`fcmp_pp_tree_root`, consensus). `crypto/fcmps/src/lib.rs:72-84` (`Output { O, I, C }`).
4. **The membership proof binds the spent (rerandomized) `(O~, I~, C~)` to a real leaf** — so `I~` derives
   from the committed `I`, not from anything the prover picks. `monero-oxide/ringct/fcmp++/src/sal/mod.rs:31-62`
   (`RerandomizedOutput{ O_tilde, I_tilde, ... }` built from the leaf `Output`).
5. **The SAL proof binds `L` to that `I`** (`L = x·Hp(O)`, the key image). `src/fcmp_pp/fcmp_pp_rust/fcmp++.h:334-344`.
   The verifier **never recomputes `Hp(O)`** — it relies on the consensus tree commitment.

⇒ For any pre-fork (legacy) output, `L = x · Hp_biased(O)` = its exact legacy key image, regardless of how
it is spent. Combined with the unified `spent_keys` table (Finding 2), cross-scheme replay is impossible by
construction. New Carrot outputs use the unbiased hash but have no legacy key image to collide with. **∎**

(Note on the spend scalar `x`: a valid SAL proof requires knowledge of `x,y` s.t. `O = xG + yT`; for a
legacy output that `x` is the legacy one-time secret, so even the scalar side of `L` matches.
`carrot_impl/key_image_device_composed.cpp:117-154`.)

---

## Provenance correction (affects diff-base.md & HANDOFF) — the proof crypto is monero-oxide, not the submodule

`diff-base.md:37-39,97-98` and `HANDOFF.md:70` state the core FCMP++ proof crypto is the git submodule
`external/fcmp-plus-plus → github.com/kayabaNerve/fcmp-plus-plus.git`, to be recursed into. **At
`v0.19.0.0-beta.2.0` this is inaccurate:**

- The fork tree has **no gitlink** for `external/fcmp-plus-plus` (gitlinks present: gtest, mx25519,
  randomx, rapidjson, supercop — `git ls-tree v0.19.0.0-beta.2.0 external/`). The `.gitmodules` entry for
  it is **vestigial** (declared, never instantiated at this tag) — which is why
  `git submodule update --init external/fcmp-plus-plus` fails with "did not match any file(s)".
- The actual proof crypto is pulled by the C++ FFI crate `src/fcmp_pp/fcmp_pp_rust/` as **Cargo git
  dependencies** from **`https://github.com/monero-oxide/monero-oxide` @ rev
  `0e438aed2cce5c0ab8a935916c1a89bb0077f97f`** (pinned in `Cargo.toml` and `Cargo.lock`). Relevant crates:
  `monero-fcmp-plus-plus`, `monero-fcmp-plus-plus-generators`, `full-chain-membership-proofs`,
  `generalized-bulletproofs`, `helioselene`, `ec-divisors`, `monero-ed25519`. (kayabaNerve's FCMP++ work
  appears folded into the monero-oxide monorepo.) `mx25519` remains a real submodule (→ jeffro256).
- **Action for the delta:** "recurse into the submodule" = **fetch `monero-oxide` @ `0e438aed…` and read
  those crates** (public source — zero-risk to clone; no execution). This is the source for Residual R1.

---

## Bottom line for the ranking

- **Target #1 (cross-scheme spent-set replay): CLOSED / designed-out.** The key image is invariant across
  schemes (binding chain above) and the spent-set is one unified table checked before the type branch. Drop
  from the active hunt; keep a one-line regression assertion in `invariant-regression.md` (the legacy
  double-spend elements `I1/I2`, `A6–A9`, `B5/B6` STILL-HOLD under nullifier semantics because the nullifier
  *is* the key image).
- **Target #2 (mixed-tx) is tightened, not closed.** Both schemes share one key-image namespace, so a mixed
  legacy+FCMP++ tx cannot double-spend an output across its two inputs — but **balance/commitment summation
  across the two schemes in a single tx/block remains a separate, still-open target** and is now the
  highest-ranked live item from this analysis.
- **Re-validation caveat:** beta.2.0 consensus is not frozen and the monero-oxide proof crate is pinned by a
  Cargo rev that can move; re-confirm steps 2–5 of the binding chain against the release/RC tag before any
  final sign-off.
