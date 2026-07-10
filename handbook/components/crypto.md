---
component: crypto
path: src/crypto/
owned_paths: ["src/crypto/**"]
depth: deep
consensus_critical: true
key_symbols:
  - "crypto.cpp::crypto_ops::generate_key_image"
  - "crypto.cpp::crypto_ops::check_ring_signature"
  - "crypto.cpp::crypto_ops::generate_ring_signature"
  - "crypto.cpp::hash_to_ec"
  - "crypto.cpp::crypto_ops::check_signature"
  - "crypto.cpp::crypto_ops::generate_key_derivation"
  - "crypto.cpp::crypto_ops::derive_public_key"
  - "crypto.cpp::crypto_ops::derive_subaddress_public_key"
  - "crypto.cpp::crypto_ops::derive_view_tag"
  - "crypto.cpp::crypto_ops::check_tx_proof"
  - "crypto.cpp::hash_to_scalar"
  - "crypto.cpp::random32_unbiased"
  - "crypto-ops.c::ge_frombytes_vartime"
  - "crypto-ops.c::ge_fromfe_frombytes_vartime"
  - "crypto-ops.c::sc_check"
  - "crypto-ops.c::sc_reduce32"
  - "crypto-ops.c::sc_isnonzero"
  - "crypto-ops.c::ge_scalarmult"
  - "crypto-ops.c::ge_scalarmult_base"
  - "keccak.c::keccak"
  - "generators.cpp::get_H_p3"
  - "random.c::generate_random_bytes_not_thread_safe"
  - "chacha.h::generate_chacha_key"
risk:
  inflation:           {sev: low,  like: rare,   conf: med}
  double_spend:        {sev: med,  like: rare,   conf: med}
  chain_split:         {sev: med,  like: rare,   conf: low}
  consensus_dos:       {sev: low,  like: rare,   conf: low}
  theft_keycompromise: {sev: high, like: rare,   conf: med}
  privacy_leak:        {sev: med,  like: poss,   conf: med}
  rpc_wallet_rce_dos:  {sev: low,  like: rare,   conf: low}
---

# crypto

## 1. Purpose

`src/crypto/` is Monero's low-level cryptographic primitive library (CMake target `cncrypto`,
`CMakeLists.txt:67`). It provides the ed25519 group/field arithmetic (`crypto-ops.c`), the
high-level CryptoNote primitives built on it — key generation, stealth-address key derivation,
key images, Schnorr signatures, the legacy CryptoNote ring signature, and tx proofs
(`crypto.cpp`) — plus the hash family (Keccak/`cn_fast_hash`, the CryptoNight `cn_slow_hash`
variants, RandomX wrapper, BLAKE/Groestl/JH/Skein for the PoW chain, tree hashing) and the
process RNG (`random.c`). The folded `crypto/wallet/` sub-subdir is a thin dispatch shim that
selects either the in-tree `cncrypto` ("cn") backend or an external optimized backend for two
wallet-side scanning operations (`wallet/crypto.h:38-55`). This component underpins
no-double-spend (key-image generation, `crypto.cpp:621`) and key/stealth-address security
(`crypto.cpp:190-262`).

## 2. Key files & symbols

| file | symbol | role | path:line |
|---|---|---|---|
| crypto.cpp | `crypto_ops::generate_key_image` | derive key image `I = x·Hp(P)` | crypto.cpp:621 |
| crypto.cpp | `hash_to_ec` | hash-to-point `Hp(P) = 8·fromfe(keccak(P))` | crypto.cpp:611 |
| crypto.cpp | `crypto_ops::check_ring_signature` | verify legacy CryptoNote ring sig | crypto.cpp:711 |
| crypto.cpp | `crypto_ops::generate_ring_signature` | create legacy CryptoNote ring sig | crypto.cpp:645 |
| crypto.cpp | `crypto_ops::check_signature` | verify basic Schnorr signature | crypto.cpp:319 |
| crypto.cpp | `crypto_ops::generate_signature` | create basic Schnorr signature | crypto.cpp:290 |
| crypto.cpp | `crypto_ops::generate_key_derivation` | ECDH shared secret `8·(b·A)` | crypto.cpp:190 |
| crypto.cpp | `crypto_ops::derivation_to_scalar` | `Hs(derivation‖output_index)` | crypto.cpp:205 |
| crypto.cpp | `crypto_ops::derive_public_key` | stealth output key | crypto.cpp:217 |
| crypto.cpp | `crypto_ops::derive_secret_key` | stealth output secret | crypto.cpp:237 |
| crypto.cpp | `crypto_ops::derive_subaddress_public_key` | subaddress recovery | crypto.cpp:245 |
| crypto.cpp | `crypto_ops::derive_view_tag` | 1-byte scan hint | crypto.cpp:753 |
| crypto.cpp | `crypto_ops::check_tx_proof` | verify In/Out proof v1/v2 | crypto.cpp:508 |
| crypto.cpp | `hash_to_scalar` | `sc_reduce32(keccak(x))` | crypto.cpp:143 |
| crypto.cpp | `random32_unbiased` | rejection-sampled scalar < l | crypto.cpp:123 |
| crypto.cpp | `check_key` | `ge_frombytes_vartime` wrapper | crypto.cpp:175 |
| crypto.cpp | `secret_key_to_public_key` | `sc_check`-gated pubkey derive | crypto.cpp:180 |
| crypto-ops.c | `ge_frombytes_vartime` | decompress + canonical-encoding check | crypto-ops.c:1333 |
| crypto-ops.c | `ge_fromfe_frombytes_vartime` | Elligator-style hash-to-point map | crypto-ops.c (decl crypto-ops.h:148) |
| crypto-ops.c | `sc_check` | scalar `< l` test | crypto-ops.c:3822 |
| crypto-ops.c | `sc_reduce32` | reduce 32-byte scalar mod l | crypto-ops.c:2432 |
| crypto-ops.c | `sc_isnonzero` | scalar ≠ 0 test | crypto-ops.c:3843 |
| crypto-ops.c | `ge_scalarmult` | variable-base scalar mult | crypto-ops.c:2037 |
| crypto-ops.c | `ge_scalarmult_base` | fixed-base (G) scalar mult | crypto-ops.c:1638 |
| crypto-ops.c | `ge_mul8` | multiply by cofactor 8 | crypto-ops.h:139 |
| crypto-ops.c | `ge_p3_is_point_at_infinity_vartime` | identity test | crypto-ops.c:3850 |
| crypto-ops-data.c | `ge_base`, `fe_d`, `fe_sqrtm1`, `ge_p3_H` | curve constants/tables | crypto-ops.h:81-147 |
| generators.cpp | `get_H_p3` / `get_H` | Pedersen value generator H | generators.cpp:157,168 |
| generators.cpp | `reproduce_generator_H` | debug self-check of H | generators.cpp:99 |
| keccak.c | `keccak` / `keccak1600` | Keccak-f[1600] sponge | keccak.c:119,169 |
| hash.c | `cn_fast_hash` | Keccak-256 alias used everywhere | hash.h:63 |
| slow-hash.c | `cn_slow_hash` | CryptoNight PoW (v0/v1/v2/v4) | hash.h:87 |
| rx-slow-hash.c | `rx_slow_hash` | RandomX PoW wrapper | hash.h:107 |
| tree-hash.c | `tree_hash` | block tx-merkle root | hash.h:94 |
| random.c | `generate_random_bytes_not_thread_safe` | Keccak-state CSPRNG | random.c:121 |
| chacha.h | `generate_chacha_key` | `cn_slow_hash`-based wallet KDF | chacha.h:72 |
| chacha.c | `chacha8` / `chacha20` | wallet keyfile stream cipher | chacha.h:48-49 |

## 3. Public surface / entry points

No RPC handlers, no CLI commands, no network sockets are defined here — this is a pure library.
Entry points are C++ free functions in `namespace crypto` (declared in `crypto.h:91-330`,
`hash.h`, `chacha.h`, `generators.h`) and C functions in `crypto-ops.h`, `hash-ops.h`,
`random.h`. The externally-callable surface most relevant to consensus/security:

- Key/derivation: `generate_keys` (crypto.h:193), `check_key` (crypto.h:199),
  `secret_key_to_public_key` (crypto.h:205), `generate_key_derivation` (crypto.h:215),
  `derive_public_key`/`derive_secret_key`/`derivation_to_scalar` (crypto.h:218-228),
  `derive_subaddress_public_key` (crypto.h:229), `derive_view_tag` (crypto.h:295).
- Signatures/ring: `generate_signature`/`check_signature` (crypto.h:235-240),
  `generate_key_image` (crypto.h:262), `generate_ring_signature`/`check_ring_signature`
  (crypto.h:265-289), `generate_tx_proof`/`check_tx_proof` (crypto.h:246-254).
- Hashing: `cn_fast_hash` (hash.h:63), `cn_slow_hash` (hash.h:80), `tree_hash` (hash.h:90),
  `rx_slow_hash` (hash-ops.h:107).
- RNG: `rand<T>()` / `rand(N,bytes)` (crypto.h:150-163), `generate_random_bytes_thread_safe`
  (crypto.h:145), `random_device`/`rand_range`/`rand_idx` (crypto.h:167-189).
- Generators: `get_G`/`get_H`/`get_H_p3`/`get_G_cached` etc. (generators.h:40-45).
- Wallet shim: `crypto::wallet::generate_key_derivation` / `derive_subaddress_public_key`
  (wallet/crypto.h:40,46) — selected at compile time via `wallet/ops.h`.

## 4. Inbound relations

Citations are representative call sites found in the source tree (paths relative to `src/`):

- `cryptonote_core → crypto::check_ring_signature` — `cryptonote_core/tx_verification_utils.cpp:198`
  (`verify_tx_ring_signatures_semantics`, the pre-RingCT consensus tx-verify path).
- `cryptonote_basic → generate_key_image` (via hwdev) — `cryptonote_basic/cryptonote_format_utils.cpp:373`
  (`generate_key_image_helper_precomp`).
- `cryptonote_basic → crypto::check_key` — `cryptonote_basic/cryptonote_basic_impl.cpp:248`
  (address validation).
- `cryptonote_core → crypto::derive_public_key` — `cryptonote_core/cryptonote_tx_utils.cpp:187`
  (miner-tx / output construction).
- `ringct → ge_frombytes_vartime` — `ringct/rctOps.cpp:246` (`toPointCheckOrder`).
- `ringct → sc_check / sc_reduce32` — `ringct/rctSigs.cpp:479`, `ringct/rctOps.cpp` (scalar
  validation/reduction in CLSAG/Bulletproof verification).
- `cryptonote_basic → cn_fast_hash` — `cryptonote_basic/cryptonote_format_utils.cpp:1105`
  (`get_blob_hash` / tx & block hashing); `cryptonote_core/blockchain.cpp:4829`.
- `cryptonote_core → key-image uniqueness` consumers — `cryptonote_core/tx_pool.cpp:209`
  (`have_tx_keyimges_as_spent`), `cryptonote_core/blockchain.h:287,310`
  (`have_tx_keyimg_as_spent`) consume `crypto::key_image` produced here.
- `wallet → crypto::generate_key_derivation / derive_public_key / check_ring_signature /
  check_tx_proof / check_signature` — `wallet/wallet2.cpp:12034,12046,12144,12413,12721`.
- `wallet → chacha / generate_chacha_key` — `wallet/wallet2.cpp:4614`,
  `wallet/message_store.cpp:750,758` (keyfile/MMS encryption).

(Inbound edges were located by an external source-only search; verify exact lines in the
cross-walk. The `crypto` component itself does not import them.)

## 5. Outbound relations

CMake (`CMakeLists.txt:71-78`): `cncrypto` links `PUBLIC epee`, `randomx`,
`${Boost_SYSTEM_LIBRARY}`, `${sodium_LIBRARIES}`; `PRIVATE ${EXTRA_LIBRARIES}`. The
`wallet/` subdir builds `wallet-crypto`, aliased to `cncrypto` for the "cn" backend or wrapping
an external backend's objects (`wallet/CMakeLists.txt:53-61`).

In-tree `#include` edges of note:
- `crypto.cpp:41` → `common/varint.h` (`tools::write_varint` for derivation/view-tag domain
  separation, crypto.cpp:212,765); `crypto.cpp:46` → `cryptonote_config.h`
  (`config::HASH_KEY_TXPROOF_V2`, used at crypto.cpp:476,596).
- `crypto.cpp:70-71` / `crypto.h:50` → `crypto-ops.h`, `random.h` (the C primitives).
- `crypto.h:40-45` → `common/pod-class.h`, `memwipe.h`, `mlocker.h` (secret-key memory locking
  + scrubbing), `generic-ops.h`, `hex.h`, `hash.h`.
- `chacha.h:41-43` → `memwipe.h`, `mlocker.h`, `hash.h`; `generate_chacha_key` calls
  `cn_slow_hash` (chacha.h:75).
- `rx-slow-hash.c` → RandomX (`include_directories(${RANDOMX_INCLUDE})`, CMakeLists.txt:59).
- `generators.cpp:31-36` → `crypto.h`, `crypto-ops.h`, `hash.h`.

## 6. Key data structures

All POD, fixed-size, `#pragma pack(1)`, with a compile-time `static_assert` size guard
(crypto.h:94-97):

- `ec_point` / `ec_scalar` — 32-byte opaque buffers (crypto.h:54-60). Raw byte container; no
  invariant enforced by the type itself.
- `public_key : ec_point`, `key_derivation : ec_point`, `key_image : ec_point` (crypto.h:62-79).
  A `key_image` is a compressed curve point; its consensus role (one per spent output) is
  enforced by *consumers*, not by this type.
- `secret_key = epee::mlocked<tools::scrubbed<ec_scalar>>` (crypto.h:71) — mlock'd + scrubbed
  on destruction; `public_key_memsafe` likewise (crypto.h:66).
- `signature { ec_scalar c, r }` — 64 bytes (crypto.h:81-84); CryptoNote ring signature is an
  array of these (one per ring member).
- `view_tag { char data }` — 1 byte (crypto.h:86-88).
- `hash` (32 B, hash.h:48), `hash8` (8 B, hash.h:51), `hash_state` union (200 B Keccak state,
  hash-ops.h:69-72).
- `ge_p2/ge_p3/ge_p1p1/ge_precomp/ge_cached` — internal ed25519 point reps
  (crypto-ops.h:41-72); `ge_dsmp` precomputation table (crypto-ops.h:80).
- Generators `G` (4/5 y-coord) and `H` (8·toPoint(keccak(G))) are compile-time constants
  (generators.cpp:66-70) with debug reproducibility self-checks (generators.cpp:81-147).
- `chacha_key` (mlock'd 32 B) / `chacha_iv` (8 B) (chacha.h:53-59).

Field-level consensus relevance: a `key_image` byte string must decompress to a valid,
prime-order curve point for the no-double-spend property to hold; the canonical-encoding half
of that is enforced by `ge_frombytes_vartime` (crypto-ops.c:1362-1367), but the prime-order
(torsion-free) half is NOT enforced inside this component (see §9 double_spend, §10).

## 7. Consensus reachability

Consensus-reachable, indirectly. The shortest attacker-bytes → accept/reject path through this
component, for a pre-RingCT (legacy) tx:

1. Wire tx blob deserialized in `cryptonote_basic` (txin `k_image`, ring `signatures`).
2. `cryptonote_core/tx_verification_utils.cpp:198` calls
   `crypto::check_ring_signature(tx_prefix_hash, k_image, output_keys, sigs)`.
3. `check_ring_signature` (crypto.cpp:711) decompresses the key image
   (`ge_frombytes_vartime`, crypto.cpp:726), runs the per-ring-member challenge recomputation
   (crypto.cpp:732-748), and returns the accept/reject bit (crypto.cpp:750).

For RingCT txs the signature math (CLSAG/MLSAG, range proofs) lives in `ringct`, but it calls
*this* component's field/scalar/point primitives (`ge_frombytes_vartime`, `sc_check`,
`ge_scalarmult*`, `cn_fast_hash`) — see §4. PoW validation calls `cn_slow_hash` /
`rx_slow_hash` / `tree_hash` from here to decide block validity. Thus a defect in the
primitives (a bad decompression check, a non-injective hash-to-point, a `sc_check` that admits
non-canonical scalars) would be reachable by a consensus accept/reject decision in callers.
The component is a *primitive provider*: it performs local algebraic checks but holds no chain
state and makes no standalone accept/reject decision.

## 8. Trust boundaries & untrusted inputs

This library has no I/O of its own; untrusted bytes arrive as function arguments from callers.
The attacker-controlled inputs that flow in (and the local checks applied):

- **Ring-signature verify**: `prefix_hash`, `key_image`, `pubs[]`, `sig[]` reach
  `check_ring_signature` (crypto.cpp:711) from a P2P/RPC tx blob via
  `tx_verification_utils.cpp:198`. Local checks: `sc_check` on each `sig.c`,`sig.r`
  (crypto.cpp:735), `ge_frombytes_vartime` on image and each pubkey (crypto.cpp:726,738).
- **Basic Schnorr verify**: `check_signature` (crypto.cpp:319) checks `ge_frombytes_vartime`
  on `pub` (crypto.cpp:327), `sc_check` on `sig.c`/`sig.r` + `sig.c ≠ 0` (crypto.cpp:330), and
  rejects an infinity commitment (crypto.cpp:335-337).
- **Tx-proof verify**: `check_tx_proof` (crypto.cpp:508) — `ge_frombytes_vartime` on R,A,B,D
  (crypto.cpp:514-517) and `sc_check` on sig (crypto.cpp:518); used only by wallet tooling.
- **Public keys for derivation/address checks**: `generate_key_derivation` (crypto.cpp:190)
  and `check_key` (crypto.cpp:175) gate on `ge_frombytes_vartime`.
- **Hash inputs**: arbitrary-length attacker bytes reach `cn_fast_hash`/`keccak`
  (keccak.c:119) and `cn_slow_hash` (slow-hash.c); `keccak` has explicit length-sanity
  `local_abort` guards (keccak.c:126-128,146-149,162-165). `cn_variant1_check` (hash.h:73-78)
  rejects variant-1 inputs `< 43` bytes.
- **Wallet seed/password** (local, not network): reaches `generate_chacha_key`
  (chacha.h:72) → `cn_slow_hash`. Trust boundary is the wallet file/CLI, not P2P.
- **System entropy**: `/dev/urandom` (random.c:70-94) / `CryptGenRandom` (random.c:54) seeds
  the Keccak-state RNG (random.c:112-119). Not attacker-controlled in normal operation.

## 9. Per-bug-class risk

### inflation — sev: low, like: rare, conf: med
This component provides the algebra but makes no emission/supply decision and holds no amount
commitments (those live in `ringct`). The supply-relevant primitive it owns is the Pedersen
value generator `H` (generators.cpp:69,99-121); a wrong `H` (e.g. one whose discrete log w.r.t.
`G` is known) would let amounts be forged, but `H` is a hard-coded constant
(generators.cpp:69) with a compile-/run-time reproducibility self-check
(`reproduce_generator_H`, generators.cpp:99-147; asserted in `init_gens`, generators.cpp:147).
- `attacker_input:` none found — `H`/`G` are compile-time constants, not attacker-supplied
  (generators.cpp:66-70); no inflation-bearing value enters this component from the wire.
- `effect:` n/a — no emission or commitment-sum logic here; supply checks live in
  `ringct`/`cryptonote_core`.
- `enforcing_check:` generator integrity self-check `reproduce_generator_H()` / `_G()`
  asserted at init (generators.cpp:146-147); `static_assert` on first byte (generators.cpp:131-132).
- `boundary_condition:` n/a (no HF/auth gate; constants compiled in).

### double_spend — sev: med, like: rare, conf: med
The no-double-spend property rests on key-image uniqueness: `I = x·Hp(P)` must be a
deterministic, collision-resistant, torsion-free function of the spent output's secret. This
component computes `I` (`generate_key_image`, crypto.cpp:621) and verifies the legacy ring
signature that binds `I` to the ring (`check_ring_signature`, crypto.cpp:711).
- `attacker_input:` `key_image` and ring `signatures` from a tx blob reach
  `check_ring_signature` (crypto.cpp:711) via `tx_verification_utils.cpp:198`.
- `effect:` if a key image could be decompressed/accepted that does not equal the canonical
  `x·Hp(P)` for the spent output, the same output could be spent under a second key image
  (de-facto inflation); the binding is recomputed at crypto.cpp:744-748 and compared at
  crypto.cpp:750.
- `enforcing_check:` `ge_frombytes_vartime` on the image enforces *canonical encoding*
  (crypto.cpp:726; canonical test crypto-ops.c:1362-1367) and the challenge-sum equality
  (crypto.cpp:749-750) binds the image to the ring. **`none found`** for an in-component
  *prime-order / cofactor (torsion-free) check on the key image*: `check_ring_signature` does
  NOT multiply the image by `l` or reject small-subgroup components; the torsion/main-subgroup
  check (`isInMainSubgroup`, `ringct/rctOps.cpp:428`; key-image validity gating) is performed
  by callers in `ringct`/`cryptonote_core`, not here. This is a boundary-of-responsibility
  note, not a demonstrated bypass — I could not, from `src/crypto/` alone, trace a concrete
  accept of a non-prime-order image to a doubled spend (the consensus gate is in another
  component). Flagged for the cross-walk (§10).
- `boundary_condition:` legacy CryptoNote ring signatures apply pre-RingCT inputs; RingCT
  inputs use CLSAG in `ringct`. No HF gate inside this component (crypto.cpp has no version
  branch on the ring path).

### chain_split — sev: med, like: rare, conf: low
A divergence between this implementation and another node's would split the chain. Surfaces:
non-canonical-encoding handling (`ge_frombytes_vartime` canonical reject, crypto-ops.c:1362),
the hash-to-point map (`ge_fromfe_frombytes_vartime`), and the `wallet/` backend selection
(an external optimized backend, `wallet/crypto.h:38-51`, must produce bit-identical results to
"cn"; however that shim only covers *wallet* derivation/subaddress ops, not the consensus
verify path).
- `attacker_input:` a crafted point/scalar encoding in a tx blob reaching
  `ge_frombytes_vartime` / `sc_check` via the verify paths (crypto.cpp:726, crypto.cpp:735;
  `ringct/rctSigs.cpp:479`).
- `effect:` if two implementations disagreed on accept/reject for the same encoding, nodes
  would diverge on tx/block validity (a split); the decision bit is returned at crypto.cpp:750
  / crypto.cpp:340.
- `enforcing_check:` deterministic, branch-uniform canonical check (crypto-ops.c:1362-1367)
  and `sc_check` range test (crypto-ops.c:3822-3840) — single C implementation shared by all
  in-tree consensus callers, so intra-codebase divergence is not expected. `none found` for a
  cross-implementation conformance test inside this component.
- `boundary_condition:` n/a for the consensus verify path (single implementation). For the
  wallet shim, gated by the `MONERO_WALLET_CRYPTO_LIBRARY` build option
  (wallet/CMakeLists.txt:33-47) — but that path is wallet-scanning, not consensus.

### consensus_dos — sev: low, like: rare, conf: low
- `attacker_input:` arbitrary-length / malformed hash inputs to `keccak` (keccak.c:119) and
  ring buffers sized by attacker `pubs_count` (`rs_comm_size`, crypto.cpp:641; `malloc` at
  crypto.cpp:718).
- `effect:` `keccak` length-sanity violations call `local_abort` → `_exit(1)`/`abort`
  (keccak.c:126-128,146-149) which would halt the process; a failed `malloc` in
  `check_ring_signature` returns `false` (crypto.cpp:719-720) rather than crashing.
- `enforcing_check:` the `keccak` guards are defensive on internal mdlen/rsiz invariants, not
  reached by ordinary `cn_fast_hash(data,len)` calls (mdlen fixed to 32); ring count is bounded
  upstream by tx-weight/relay limits in `cryptonote_core` (not in this component — `none found`
  here). Negative `ge_frombytes`/`sc_check` results return cleanly (false) rather than abort.
- `boundary_condition:` n/a — no HF gate; the abort paths are reachable only on internally
  inconsistent state, not normal attacker bytes.

### theft_keycompromise — sev: high, like: rare, conf: med
This component generates and stores key material; a weak RNG, a non-uniform scalar, or a
secret-key leak through logs/memory would let an attacker recover spend keys.
- `attacker_input:` not directly attacker-controlled — secrets come from
  `random32_unbiased` (crypto.cpp:123) seeded by system entropy (random.c:112-119). The
  exposure is to RNG quality / side channels rather than injected bytes. `none found` for an
  attacker *input* hop in normal operation.
- `effect:` a predictable secret key or signing nonce `k` (`random_scalar`, crypto.cpp:139,307)
  would let an attacker forge signatures / recover the spend key — i.e. spend another party's
  output (crypto.cpp:313 derives `r = k − c·sec`; a known `k` reveals `sec`).
- `enforcing_check:` rejection sampling to remove modular bias (`random32_unbiased`,
  crypto.cpp:123-137), nonce non-zero retry (crypto.cpp:311-315), `memwipe` of nonces/secrets
  (crypto.cpp:316,504,708), `secret_key` mlock+scrub type (crypto.h:71), and a deliberate ban
  on `operator<<` for `secret_key` to prevent accidental logging (crypto.h:302-310). The RNG
  is a Keccak-permutation DRBG re-seeded from `/dev/urandom`/`CryptGenRandom`
  (random.c:70-119); per-call forward state via `hash_permutation` (random.c:134).
- `boundary_condition:` n/a — applies to all key operations regardless of HF/auth.

### privacy_leak — sev: med, like: poss, conf: med
Stealth-address unlinkability and ring privacy depend on these derivations. The view tag
(`derive_view_tag`, crypto.cpp:753) is a deliberate 1-byte side-channel that trades a tiny
amount of privacy (1/256 false-positive scan rate, crypto.h:291-294) for scan speed.
- `attacker_input:` tx public key `R` and the per-output `view_tag` are published on-chain;
  an observer runs `generate_key_derivation`(A_view? — requires the view key) / `derive_view_tag`
  (crypto.cpp:753). The view tag itself leaks no secret but narrows the candidate set for a
  party holding the view key.
- `effect:` view tag matching links outputs to a wallet only for someone already holding the
  view key (crypto.h:291-294); for outsiders it is a 1-byte hash with no decryption value. The
  ECDH derivation `8·(b·A)` (crypto.cpp:198-201) and `Hs(derivation‖i)` (crypto.cpp:205-215)
  are the unlinkability primitives; a flaw (non-uniform output, reuse) would deanonymize.
- `enforcing_check:` cofactor clearing `ge_mul8` removes small-subgroup leakage in the shared
  secret (crypto.cpp:199); domain separation via `output_index` varint (crypto.cpp:212) and the
  `"view_tag"` salt (crypto.cpp:763) prevents cross-context collisions. `none found` for any
  check that would hide the view-tag side channel — it is intentional and documented.
- `boundary_condition:` view tags are a post-fork output format (consumed by wallet scanning,
  not consensus); gating lives in `cryptonote_basic`/`wallet`, not here (n/a in-component).

### rpc_wallet_rce_dos — sev: low, like: rare, conf: low
- `attacker_input:` wallet keyfile / MMS ciphertext bytes reach `chacha8`/`chacha20`
  (chacha.h:48-49) and the `cn_slow_hash` KDF (chacha.h:75) via
  `wallet/wallet2.cpp:4614` / `message_store.cpp:750`.
- `effect:` a memory-safety defect in the stream cipher or hash on attacker-influenced
  ciphertext could in principle be a wallet-side DoS/RCE vector; the routines operate on
  caller-sized buffers (`chacha.c`).
- `enforcing_check:` `none found` inside this component for ciphertext-length validation
  (the cipher trusts the caller's `length`); buffer sizing/auth is the wallet's responsibility
  (`wallet/`). The KDF is iterated `cn_slow_hash` (chacha.h:76-77) which is memory-hard but not
  a bounds check.
- `boundary_condition:` wallet-local input (keyfile/MMS), not a network/RPC path in this
  component; no daemon RPC surface is defined here. n/a for HF gate.

## 10. Open questions / unverified

- **Key-image torsion gate location**: `check_ring_signature`/`generate_key_image` apply no
  prime-order (cofactor) check on the key image; only canonical encoding is enforced here
  (crypto.cpp:726). The main-subgroup check (`isInMainSubgroup`, `ringct/rctOps.cpp:428`) and
  whatever consensus rule rejects small-subgroup/duplicate-under-torsion key images live
  *outside* `src/crypto/`. Cross-walk must confirm a consensus caller enforces torsion-freeness
  for BOTH legacy ring-sig inputs and RingCT inputs, since this component does not. (Not a
  demonstrated bug — a coverage gap to resolve against `cryptonote_core`/`ringct` pages.)
- **`ge_fromfe_frombytes_vartime` properties**: the hash-to-point map underlying `hash_to_ec`
  (crypto.cpp:611-619) is the basis of key-image determinism; its surjectivity/output
  distribution were not analyzable from the byte-level C alone within blind scope. Note
  `hash_to_ec` clears cofactor with `ge_mul8` (crypto.cpp:617), so the output lands in the
  prime-order subgroup by construction — but whether every *attacker-chosen P* yields a unique
  `Hp(P)` is a cryptographic claim out of scope here (deny-read on research papers).
- **Wallet backend equivalence**: when `MONERO_WALLET_CRYPTO_LIBRARY != "cn"`, an external
  backend supplies `generate_key_derivation`/`derive_subaddress_public_key`
  (wallet/crypto.h:40-51). Bit-for-bit equivalence with the "cn" implementation is assumed but
  the external code is not in-tree; out of scope for this map (wallet scanning, not consensus).
- **`sc_check` vs RingCT scalars**: this component's `sc_check` (crypto-ops.c:3822) is the
  canonical-scalar gate reused by `ringct`; whether every consensus scalar field is actually
  `sc_check`-gated before use is a `ringct`/`cryptonote_core` cross-walk question.
- Inbound `file:line` citations in §4 were produced by an external source-only search and
  should be line-verified during the cross-walk.

## 11. Provenance

- **Model**: Claude Opus 4.8 (1M context), single blind page-build pass.
- **Passes**: one authoring pass over the isolated source at pin
  `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
- **Files read (full or targeted)**: `crypto/crypto.cpp`, `crypto/crypto.h`,
  `crypto/crypto-ops.h`, `crypto/crypto-ops.c` (targeted: `ge_frombytes_vartime`,
  `ge_scalarmult`, `sc_check`, `sc_isnonzero`, `ge_p3_is_point_at_infinity_vartime`),
  `crypto/hash.h`, `crypto/hash-ops.h`, `crypto/keccak.c`, `crypto/random.c`,
  `crypto/random.h`, `crypto/generators.cpp`, `crypto/generators.h`, `crypto/chacha.h`,
  `crypto/CMakeLists.txt`, `crypto/wallet/crypto.h`, `crypto/wallet/CMakeLists.txt`. Directory
  listing of `src/crypto/`. Inbound call sites were located via an isolated source-only search
  agent restricted to the monero tree (representative `file:line`, to be verified in cross-walk).
- **Attestation**: Derived EVERYTHING from source code + in-tree comments at the pin. I did
  NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/
  experiments/repro/gpt-5.5-retest/research papers). No live inflation/double-spend candidate
  was confirmed; the key-image torsion observation in §9/§10 is a coverage-boundary note (the
  enforcing check lives in another component), not a code-grounded bypass — so the
  DISCLOSURE-excerpt stop condition was not triggered.
