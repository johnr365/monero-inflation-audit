---
component: multisig
path: src/multisig/
owned_paths: ["src/multisig/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "multisig_account.h::multisig_account::initialize_kex"
  - "multisig_account.h::multisig_account::kex_update"
  - "multisig_account_kex_impl.cpp::evaluate_multisig_kex_round_msgs"
  - "multisig_kex_msg.cpp::multisig_kex_msg::parse_and_validate_msg"
  - "multisig_clsag_context.h::signing::CLSAG_context_t::init"
  - "multisig_tx_builder_ringct.h::signing::tx_builder_ringct_t::init"
  - "multisig.h::generate_multisig_composite_key_image"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: low,  like: rare, conf: med}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: med,  like: poss, conf: med}
  privacy_leak:        {sev: low,  like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: low,  like: poss, conf: med}
---

## 1. Purpose

`src/multisig/` implements M-of-N multisignature account setup and signing for Monero. It provides the full lifecycle of a multisig participant: key exchange (kex) to produce a shared spend public key, composite key-image generation for spending, and a MuSig2-style CLSAG partial-signing pipeline for constructing multisig RingCT transactions. The design follows MRL-0009's DH-based key-sharing scheme, in which each private key share is held by exactly (N−M+1) co-signers, ensuring any M participants can sign. Account state evolves transactionally — the live account object is mutated only if an update succeeds (`multisig_account.cpp:176–193`).

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| `multisig_account.h` | `multisig_account` | Encapsulates participant state, kex rounds, spend/common keys | `multisig_account.h:94` |
| `multisig_account.h` | `multisig_account::initialize_kex` | Processes round-1 messages, sets threshold and signers | `multisig_account.h:177` |
| `multisig_account.h` | `multisig_account::kex_update` | Processes subsequent kex-round messages, transactionally | `multisig_account.h:194` |
| `multisig_account_kex_impl.cpp` | `evaluate_multisig_kex_round_msgs` | Validates messages: signer set, recommendation counts, subgroup membership | `multisig_account_kex_impl.cpp:416` |
| `multisig_account_kex_impl.cpp` | `multisig_kex_make_round_keys` | DH key derivation (×8 cofactor) from other signers' public keys | `multisig_account_kex_impl.cpp:262` |
| `multisig_account_kex_impl.cpp` | `generate_multisig_aggregate_key` | Aggregates final spend key using per-key coefficients (anti-cancellation) | `multisig_account_kex_impl.cpp:189` |
| `multisig_kex_msg.h` | `multisig_kex_msg` | Signed kex message container; parses and validates on construction | `multisig_kex_msg.h:50` |
| `multisig_kex_msg.cpp` | `multisig_kex_msg::parse_and_validate_msg` | Deserializes, subgroup-checks pubkeys, verifies Schnorr signature | `multisig_kex_msg.cpp:207` |
| `multisig_kex_msg.cpp` | `multisig_kex_msg::construct_msg` | Signs and serializes a kex message | `multisig_kex_msg.cpp:157` |
| `multisig_clsag_context.h` | `signing::CLSAG_context_t` | Holds precomputed CLSAG challenge state and MuSig2 nonce-combination factor | `multisig_clsag_context.h:47` |
| `multisig_tx_builder_ringct.h` | `signing::tx_builder_ringct_t` | Orchestrates multi-round partial CLSAG signing for RingCT transactions | `multisig_tx_builder_ringct.h:55` |
| `multisig.h` | `generate_multisig_composite_key_image` | Assembles composite key image from local and other participants' KI shares | `multisig.h:61` |
| `multisig.h` | `get_multisig_blinded_secret_key` | Domain-separated hash of a secret key; used to derive multisig private keys | `multisig.h:51` |
| `multisig_kex_msg_serialization.h` | `multisig_kex_msg_serializable_round1` | Wire format for round-1 message (contains shared view-key component) | `multisig_kex_msg_serialization.h:43` |
| `multisig_kex_msg_serialization.h` | `multisig_kex_msg_serializable_general` | Wire format for round-N message (contains DH-derived pubkeys) | `multisig_kex_msg_serialization.h:59` |

## 3. Public surface / entry points

- `multisig_account::initialize_kex(threshold, signers, expanded_msgs_rnd1)` — called once with round-1 messages to bootstrap the account (`multisig_account.h:177`; called from `wallet/wallet2.cpp:5982`).
- `multisig_account::kex_update(expanded_msgs, force_update_use_with_caution)` — called each subsequent round to advance kex state (`multisig_account.h:194`; called from `wallet/wallet2.cpp:6069`).
- `multisig_account::get_multisig_kex_round_booster(threshold, num_signers, expanded_msgs)` — produces a booster message to help a lagging co-signer (`multisig_account.h:216`; called from `wallet/wallet2.cpp:6183`).
- `multisig_kex_msg(std::string msg)` — constructor that parses and validates an incoming wire message; the primary ingestion point for attacker-supplied bytes (`multisig_kex_msg.h:66`, `multisig_kex_msg.cpp:102`).
- `signing::tx_builder_ringct_t::init(...)` — initialises the transaction builder with account keys and sources (`multisig_tx_builder_ringct.h:74`).
- `signing::tx_builder_ringct_t::first_partial_sign(...)` / `next_partial_sign(...)` / `finalize_tx(...)` — partial-signature pipeline (`multisig_tx_builder_ringct.h:89–115`).
- `generate_multisig_composite_key_image(keys, subaddresses, out_key, ...)` — assembles composite key image; called from wallet layer (`multisig.h:61`).
- Header-only public API: `multisig_account_status` struct (`multisig_account.h:43`); `multisig_kex_rounds_required` / `multisig_setup_rounds_required` free functions (`multisig_account.h:293–302`).

## 4. Inbound relations

| From component | Symbol called | Caller file:line |
|---|---|---|
| `wallet/wallet2.cpp` | `multisig_kex_msg(string)` (parse ctor) | `wallet/wallet2.cpp:5960`, `wallet/wallet2.cpp:6066`, `wallet/wallet2.cpp:6179` |
| `wallet/wallet2.cpp` | `multisig_account::initialize_kex` | `wallet/wallet2.cpp:5982` |
| `wallet/wallet2.cpp` | `multisig_account::kex_update` | `wallet/wallet2.cpp:6069` |
| `wallet/wallet2.cpp` | `multisig_account::get_multisig_kex_round_booster` | `wallet/wallet2.cpp:6183` |
| `wallet/wallet2.h` | `multisig_account` (member type) | `wallet/wallet2.h:53` (include) |
| `wallet/api/wallet.cpp` | `multisig_account_status` | `wallet/api/wallet.cpp:125,144,1451,2261` |
| `wallet/wallet_rpc_server.cpp` | `multisig_account_status` | `wallet/wallet_rpc_server.cpp:2293,4295,...` |
| `simplewallet/simplewallet.cpp` | `multisig_account_status`, `get_multisig_blinded_secret_key` | `simplewallet/simplewallet.cpp:73`, `891`, etc. |

## 5. Outbound relations

CMake `target_link_libraries` (`CMakeLists.txt:49–56`):
- `ringct` (PUBLIC) — `rctOps.h`, `rctTypes.h`, `rctSigs.h`, `bulletproofs_plus.h`
- `cryptonote_basic` (PUBLIC) — `account.h`, `cryptonote_format_utils.h`
- `cryptonote_core` (PUBLIC) — `cryptonote_tx_utils.h`
- `common` (PUBLIC) — `base58.h`, `memwipe`
- `cncrypto` (PUBLIC) — `crypto.h`, `crypto-ops.h`

Key `#include` dependencies within `.cpp` files:
- `multisig_kex_msg.cpp:34–43`: `crypto/crypto.h`, `crypto/crypto-ops.h`, `ringct/rctOps.h`, `serialization/binary_archive.h`, `common/base58.h`
- `multisig_account_kex_impl.cpp:31–38`: `multisig.h`, `multisig_kex_msg.h`, `ringct/rctOps.h`, `cryptonote_config.h`
- `multisig_tx_builder_ringct.cpp:30–43`: `multisig_clsag_context.h`, `ringct/rctSigs.h`, `ringct/bulletproofs_plus.h`, `cryptonote_core/cryptonote_tx_utils.h`

## 6. Key data structures

| Type | Owner file | Key fields | Notes |
|---|---|---|---|
| `multisig_account` | `multisig_account.h:94` | `m_threshold`, `m_signers`, `m_base_privkey`, `m_base_common_privkey`, `m_multisig_privkeys`, `m_common_privkey`, `m_multisig_pubkey`, `m_common_pubkey`, `m_kex_rounds_complete`, `m_kex_keys_to_origins_map`, `m_next_round_kex_message` | Full participant state; mutated transactionally |
| `multisig_account_status` | `multisig_account.h:43` | `multisig_is_active`, `kex_is_done`, `is_ready`, `threshold`, `total` | Exported status snapshot to wallet/RPC layers |
| `multisig_keyset_map_memsafe_t` | `multisig_account.h:91` | `unordered_map<public_key_memsafe, unordered_set<public_key>>` | Maps key shares to their co-signer origin sets |
| `multisig_kex_msg` | `multisig_kex_msg.h:50` | `m_kex_round`, `m_msg_pubkeys`, `m_msg_privkey`, `m_signing_pubkey`, `m_msg` | Wire message; validated on parse |
| `multisig_kex_msg_serializable_round1` | `multisig_kex_msg_serialization.h:43` | `msg_privkey`, `signing_pubkey`, `signature` | Round-1 wire struct (carries shared view-key share) |
| `multisig_kex_msg_serializable_general` | `multisig_kex_msg_serialization.h:59` | `kex_round`, `msg_pubkeys`, `signing_pubkey`, `signature` | Round-N wire struct |
| `signing::CLSAG_context_t` | `multisig_clsag_context.h:47` | `c_params`, `b_params`, `mu_P`, `mu_C`, `W_precomp`, `H_precomp`, `s`, `num_alpha_components` | Precomputed CLSAG challenge state for partial signing |
| `signing::tx_builder_ringct_t` | `multisig_tx_builder_ringct.h:55` | `initialized`, `reconstruction`, `cached_w`, `CLSAG_contexts` | Orchestrates multi-round partial signing |

## 7. Consensus reachability

Not consensus-reachable. The `multisig` component operates entirely in the wallet layer: it handles key exchange between co-signers and produces partially-signed transactions. The final signed transaction is submitted to the daemon via the wallet's broadcast path (not implemented here). No code in `src/multisig/` is called during block or transaction validation in `cryptonote_core`. Accordingly, the inflation, double_spend, and chain_split severity classes are capped at `none`/`low` by the reachability cap in the risk taxonomy.

## 8. Trust boundaries & untrusted inputs

**Primary trust boundary — kex message parsing from co-signers.**

A co-signer in a multisig group is a distinct (potentially malicious) party. Their kex messages arrive as arbitrary strings, parsed in:

- `multisig_kex_msg::multisig_kex_msg(std::string msg)` → `parse_and_validate_msg()` — `multisig_kex_msg.cpp:102–104`. This is the entry point for all externally supplied kex wire bytes.

Within `parse_and_validate_msg()` (`multisig_kex_msg.cpp:207`):
- Base58 decoding of the message body (`multisig_kex_msg.cpp:223`).
- Deserialization of `multisig_kex_msg_serializable_round1` or `multisig_kex_msg_serializable_general` from a `binary_archive` (`multisig_kex_msg.cpp:231–265`).
- Subgroup membership check on each deserialized pubkey via `rct::isInMainSubgroup` (`multisig_kex_msg.cpp:277–279`).
- Subgroup and non-identity check on the signing pubkey (`multisig_kex_msg.cpp:282–285`).
- Schnorr signature verification on the message content (`multisig_kex_msg.cpp:288–290`).

**Secondary trust boundary — wallet-layer message strings passed to `initialize_kex` / `kex_update`.**

The wallet at `wallet2.cpp:5953–5982` and `wallet2.cpp:6062–6069` collects string messages from peers and constructs `multisig_kex_msg` objects from them — each construction triggers `parse_and_validate_msg()`. A malicious co-signer can craft any message that passes the signature check (i.e., anything signed with their own key).

**Tertiary trust boundary — KI shares from co-signers in `generate_multisig_composite_key_image`.**

The `pkis` vector in `multisig.cpp:121` contains key-image partial contributions supplied by other participants; these are added to the composite key image without additional cryptographic verification beyond the deduplication set (`used`).

**No network-facing or RPC-facing code exists in `src/multisig/` itself.** All entry points are called from `wallet/` after the wallet has received data from users or peer co-signers.

## 9. Per-bug-class risk

### 9.1 inflation — none

`non_reachability:` This component does not produce or validate block emission, coinbase transactions, or commitment balancing. The CLSAG signing context (`multisig_clsag_context.h`) computes partial signatures for RingCT inputs already constrained by amount commitments, but balance verification is performed by `ringct/rctSigs.cpp` during transaction validation, which is outside this component and on the consensus path. No path exists from attacker-controlled kex messages or partial signatures to a supply-creation decision.

### 9.2 double_spend — low

`attacker_input:` The `pkis` argument to `generate_multisig_composite_key_image` at `multisig.cpp:121` is a vector of key-image partial contributions supplied by co-signers; each is added to the composite key image with no individual cryptographic binding to the one-time address beyond the local deduplication set.

`effect:` If a malicious co-signer provides a crafted or omitted KI partial contribution, the resulting composite key image (`ki` at `multisig.cpp:100`) could differ from the true key image derived from the aggregate spend key. A wrong key image would either fail to match the nullifier set on-chain (causing a rejected spend) or, in a theoretical construction, collide with an existing nullifier for a different output. Actual double-spend requires the forged key image to match a valid ring-member key image already in the nullifier set; the daemon's key-image-uniqueness check (`cryptonote_core`) provides the ultimate enforcing gate.

`enforcing_check:` Key-image uniqueness is enforced by the daemon (outside this component). Within this component, `used.insert(pki)` at `multisig.cpp:117,124` prevents the same KI partial from being added twice, but does not validate the KI partial against the output public key (`multisig.cpp:119–130`).

`boundary_condition:` Applies only when a co-signer is malicious and controls their partial KI contribution. The outer transaction must also pass daemon-side key-image validation before it can be confirmed in a block; n/a for HF gate.

### 9.3 chain_split — none

`non_reachability:` No code in `src/multisig/` participates in block or transaction validation. Chain-split bugs require divergent accept/reject decisions by different nodes; multisig code runs only in the wallet layer and cannot influence consensus. Reachability cap applies.

### 9.4 consensus_dos — none

`non_reachability:` Same as chain_split — no code here is on the block-accept path. Invalid kex messages throw locally inside the wallet process; they do not reach the P2P/validation layer.

### 9.5 theft_keycompromise — med

`attacker_input:` Kex messages from co-signers are parsed via `multisig_kex_msg(std::string msg)` at `multisig_kex_msg.cpp:102`. In round 1, a co-signer's message carries the local signer's `base_common_privkey` share (`multisig_kex_msg_serialization.h:46`). In intermediate rounds, messages carry DH-derived public keys. The local signer's `m_base_privkey` is used by `multisig_kex_make_round_keys` at `multisig_account_kex_impl.cpp:280–281` to perform DH exchanges with every pubkey in the incoming messages.

`effect:` If a malicious co-signer injects a crafted pubkey (one for which they know the discrete log), the local signer's DH derivation `D = 8 * base_privkey * attacker_pubkey` leaks information about `base_privkey` via the shared secret, or directly yields a key share they control. The comment at `multisig_account_kex_impl.cpp:273–275` notes the cofactor-8 multiplication is required precisely to prevent leaking whether `base_privkey` is a multiple of 8. The kex correctness guarantee (that the final aggregate spend key requires M co-signers) depends on all participants receiving honest DH pubkeys.

`enforcing_check:` `parse_and_validate_msg()` checks that every message pubkey is in the prime-order subgroup (`multisig_kex_msg.cpp:277–279`, `rct::isInMainSubgroup`) and is non-identity (`multisig_kex_msg.cpp:276`). `evaluate_multisig_kex_round_msgs` (`multisig_account_kex_impl.cpp:416`) verifies the signing pubkey is in the expected `signers` set (`multisig_account_kex_impl.cpp:531`) and that the number and origin of recommended pubkeys match expectations. However, a co-signer in the agreed signer set (i.e., an insider attacker) can provide any prime-order pubkey for which they know the secret key; the checks do not prevent this class of attacker.

`boundary_condition:` Applies only when a co-signer who was legitimately included in `m_signers` at `initialize_kex` time (`multisig_account.cpp:177`) is malicious. Threat model notes this explicitly at `multisig_account.h:185–192` (the `force_update_use_with_caution` warning).

### 9.6 privacy_leak — low

`attacker_input:` Co-signer kex messages (`multisig_kex_msg.cpp:102`) and co-signer KI partial contributions (`multisig.cpp:121`).

`effect:` If a malicious co-signer supplies a DH pubkey for which they know the discrete log (as permitted by subgroup checks), they can derive the same shared secret as the local signer (`D = 8 * base_privkey * K_attacker`). This reveals the local signer's key-share for that DH derivation. Since the key shares contribute to the final spend key, this may — in combination with the attacker's own shares — allow the attacker to reconstruct the full spend private key (violating the M-of-N privacy threshold). Additionally, the `multisig_kex_msg_serializable_round1.msg_privkey` (`multisig_kex_msg_serialization.h:46`) carries the local signer's `base_common_privkey` share in plaintext to other co-signers, which is intentional for constructing the shared view key but exposes this value to all co-signers.

`enforcing_check:` Subgroup checks at `multisig_kex_msg.cpp:277–279` prevent small-subgroup attacks on the DH step. The cofactor multiplication at `multisig_account_kex_impl.cpp:281` prevents cofactor leakage. No check prevents an insider co-signer from learning the shared secret.

`boundary_condition:` Applies when a co-signer is malicious and controls their kex pubkeys. `n/a` for HF gate.

### 9.7 rpc_wallet_rce_dos — low

`attacker_input:` Kex message strings parsed by `multisig_kex_msg(std::string msg)` at `multisig_kex_msg.cpp:102`, including base58 decoding at `multisig_kex_msg.cpp:223` and `binary_archive` deserialization at `multisig_kex_msg.cpp:225`.

`effect:` A malformed or oversized kex message causes `CHECK_AND_ASSERT_THROW_MES` to throw inside the wallet process, potentially aborting a signing session. This is a local denial-of-service for the wallet operation, not for the daemon. No heap-corruption or code-execution path was identified from code inspection alone; deserialization uses `binary_archive` which is not known to be memory-unsafe, but the full deserialization path was not deeply traced.

`enforcing_check:` `CHECK_AND_ASSERT_THROW_MES` throughout `parse_and_validate_msg()` (`multisig_kex_msg.cpp:207–291`) catches malformed messages and throws, which the wallet layer may or may not catch gracefully.

`boundary_condition:` Requires a co-signer to send a crafted message. The ultimate entry is through wallet2/simplewallet, not directly from the network daemon. `n/a` for HF gate.

## 10. Open questions / unverified

1. **KI partial binding**: `generate_multisig_composite_key_image` (`multisig.cpp:86–138`) adds co-signer KI partials with no cryptographic verification that each `pki` was computed from the correct one-time address and the claiming co-signer's actual multisig private key. Whether the wallet or a higher layer enforces this before broadcasting could not be confirmed from this component alone.

2. **DH insider attack scope**: The kex correctness argument (malicious insider produces a bad key derivation → "hostage" account) is stated in the `kex_update` docstring (`multisig_account.h:185–192`) but the exact conditions under which a malicious co-signer can reconstruct another signer's base private key from DH shared secrets were not traced through the full algebra.

3. **`binary_archive` deserialization safety**: The `multisig_kex_msg_serializable_general.msg_pubkeys` field is a variable-length vector deserialized from attacker-supplied bytes (`multisig_kex_msg.cpp:250–263`). Whether the serialization framework enforces a length cap on this vector was not confirmed from code in this component.

4. **`force_update_use_with_caution` call sites**: The flag is passed from `wallet2.cpp:6069`; whether any RPC or CLI path sets it to `true` with insufficient authorization was not traced.

5. **`generate_multisig_aggregate_key` duplicate detection**: The `adjacent_find` check at `multisig_account_kex_impl.cpp:214` catches duplicates in the sorted final key list, but depends on both local and remote keys being deduplicated before sorting; whether a malicious co-signer can arrange a collision was not traced.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: 1 (single read pass over all files in `src/multisig/` plus targeted grep of inbound callers in `src/wallet/` and `src/simplewallet/`)
- **Files read** (all under `hb-staging/monero/src/multisig/`):
  - `CMakeLists.txt`
  - `multisig.h`, `multisig.cpp`
  - `multisig_account.h`, `multisig_account.cpp`, `multisig_account_kex_impl.cpp`
  - `multisig_kex_msg.h`, `multisig_kex_msg.cpp`, `multisig_kex_msg_serialization.h`
  - `multisig_clsag_context.h`, `multisig_clsag_context.cpp` (header + first 80 lines of impl)
  - `multisig_tx_builder_ringct.h`, `multisig_tx_builder_ringct.cpp` (header + first 100 lines of impl)
- **Input templates read**: `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`, `inputs/DISCLOSURE-excerpt.md`
- **Attestation**: This page was produced by a blind page-build agent operating solely from source code and in-tree comments at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. The agent did NOT read any research artifacts: FINDINGS.md, audit/, ideas/, LOG.md, STATE.md, BLOCKERS.md, PLAN.md, TRIAGE-*, experiments/, repro/, gpt-5.5-retest/, research papers, or any *.tmp.md or gpt-* plan files.
