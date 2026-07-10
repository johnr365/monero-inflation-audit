---
component: cryptonote_basic
path: src/cryptonote_basic/
owned_paths: ["src/cryptonote_basic/**"]
depth: deep
consensus_critical: true
key_symbols:
  - "cryptonote_basic.h::transaction_prefix"
  - "cryptonote_basic.h::transaction"
  - "cryptonote_basic.h::block"
  - "cryptonote_basic_impl.cpp::get_block_reward"
  - "cryptonote_format_utils.cpp::parse_and_validate_tx_from_blob"
  - "cryptonote_format_utils.cpp::parse_and_validate_block_from_blob"
  - "cryptonote_format_utils.cpp::expand_transaction_1"
  - "cryptonote_format_utils.cpp::check_outs_valid"
  - "cryptonote_format_utils.cpp::check_inputs_overflow"
  - "cryptonote_format_utils.cpp::check_outs_overflow"
  - "cryptonote_format_utils.cpp::check_output_types"
  - "cryptonote_format_utils.cpp::check_inputs_types_supported"
  - "cryptonote_format_utils.cpp::parse_tx_extra"
  - "cryptonote_format_utils.cpp::is_valid_decomposed_amount"
  - "cryptonote_format_utils.cpp::get_transaction_hash"
  - "cryptonote_format_utils.cpp::calculate_block_hash"
  - "cryptonote_format_utils.cpp::get_block_longhash"
  - "cryptonote_format_utils.cpp::get_inputs_money_amount"
  - "cryptonote_format_utils.cpp::get_outs_money_amount"
  - "merge_mining.cpp::encode_mm_depth"
risk:
  inflation:           {sev: med,  like: rare, conf: med}
  double_spend:        {sev: low,  like: rare, conf: med}
  chain_split:         {sev: med,  like: poss, conf: med}
  consensus_dos:       {sev: med,  like: poss, conf: med}
  theft_keycompromise: {sev: low,  like: rare, conf: low}
  privacy_leak:        {sev: low,  like: rare, conf: low}
  rpc_wallet_rce_dos:  {sev: low,  like: rare, conf: low}
---

# cryptonote_basic

## 1. Purpose
`cryptonote_basic` defines Monero's core consensus data types — the on-wire `transaction`/`transaction_prefix`, `block`/`block_header`, input/output variant types, and `tx_extra` fields — together with the (de)serialization that turns untrusted blobs into those types and a library of format/validation helpers (`cryptonote_format_utils.cpp`). It also owns the emission formula (`get_block_reward`), block/tx hashing, difficulty arithmetic, the hard-fork voting table, the miner, and address parsing. It is the format and arithmetic substrate that `cryptonote_core` calls into to decide whether a block or tx is valid; it largely does *structural* checks (well-formedness, type, overflow), while the cryptographic and accounting *consensus* checks live in `cryptonote_core`/`ringct`.

## 2. Key files & symbols
| file | symbol | role | path:line |
|---|---|---|---|
| cryptonote_basic.h | `transaction_prefix` | tx version/unlock_time/vin/vout/extra; rejects version 0 or > CURRENT_TRANSACTION_VERSION at parse | cryptonote_basic.h:170, :183-190 |
| cryptonote_basic.h | `transaction` | full tx incl. `signatures` / `rct_signatures`; serialize logic & pruning | cryptonote_basic.h:204, :244-319 |
| cryptonote_basic.h | `block` | block_header + miner_tx + tx_hashes; rejects > CRYPTONOTE_MAX_TX_PER_BLOCK | cryptonote_basic.h:501, :564-573 |
| cryptonote_basic.h | `txin_to_key` | spend input: amount, key_offsets, key_image | cryptonote_basic.h:138-149 |
| cryptonote_basic.h | `txin_gen` | coinbase input carrying `height` | cryptonote_basic.h:101-108 |
| cryptonote_basic.h | `txout_to_key`/`txout_to_tagged_key` | output target variants (pre/post view-tags) | cryptonote_basic.h:78-97 |
| cryptonote_basic_impl.cpp | `get_block_reward` | emission/subsidy formula + reward-zone penalty | cryptonote_basic_impl.cpp:83-128 |
| cryptonote_basic_impl.cpp | `is_coinbase` | vin.size()==1 && vin[0] is txin_gen | cryptonote_basic_impl.cpp:175-184 |
| cryptonote_format_utils.cpp | `parse_and_validate_tx_from_blob` | blob → transaction (+ expand) | cryptonote_format_utils.cpp:201, :230, :243 |
| cryptonote_format_utils.cpp | `parse_and_validate_block_from_blob` | blob → block | cryptonote_format_utils.cpp:1540 |
| cryptonote_format_utils.cpp | `expand_transaction_1` | rebuild rct `outPk.dest` / BP `V` commitments from parsed data | cryptonote_format_utils.cpp:121-199 |
| cryptonote_format_utils.cpp | `check_outs_valid` | non-zero v1 amount + valid output pubkey | cryptonote_format_utils.cpp:853-870 |
| cryptonote_format_utils.cpp | `check_inputs_overflow`/`check_outs_overflow` | per-tx amount sum overflow guard | cryptonote_format_utils.cpp:877-900 |
| cryptonote_format_utils.cpp | `check_output_types` | HF-gated output-type rule (view tags) | cryptonote_format_utils.cpp:961-991 |
| cryptonote_format_utils.cpp | `check_inputs_types_supported` | inputs must all be txin_to_key | cryptonote_format_utils.cpp:841-851 |
| cryptonote_format_utils.cpp | `parse_tx_extra` | tx_extra byte-stream → variant fields | cryptonote_format_utils.cpp:544-563 |
| cryptonote_format_utils.cpp | `is_valid_decomposed_amount` | single-significant-digit amount check (v1/ringct mix) | cryptonote_format_utils.cpp:1638-1648 |
| cryptonote_format_utils.cpp | `get_transaction_hash`/`calculate_transaction_hash` | tx id (v1 whole-blob; v2 3-part) | cryptonote_format_utils.cpp:1260-1438 |
| cryptonote_format_utils.cpp | `calculate_block_hash` | block id incl. block-202612 exception | cryptonote_format_utils.cpp:1449-1492 |
| cryptonote_format_utils.cpp | `get_block_longhash` | PoW hash dispatch (RandomX / CN) | cryptonote_format_utils.cpp:1611-1636 |
| cryptonote_format_utils.cpp | `get_inputs_money_amount`/`get_outs_money_amount` | sum vin / vout amounts | cryptonote_format_utils.cpp:823-832, :902-908 |
| cryptonote_format_utils.cpp | `relative_output_offsets_to_absolute` | ring member offset decode | cryptonote_format_utils.cpp:1520-1526 |
| difficulty.cpp | `check_hash_64`/`next_difficulty_64` | PoW threshold check + retarget | difficulty.cpp:105, (next_difficulty in file) |
| hardfork.cpp | `HardFork` | HF version voting/threshold table | hardfork.cpp:57 |
| merge_mining.cpp | `encode_mm_depth`/`decode_mm_depth`/`get_aux_slot` | merge-mining merkle path encoding | merge_mining.cpp:47-93 |
| tx_extra.h | `tx_extra_field` variant | padding/pubkey/nonce/mm-tag/additional-pubkeys | tx_extra.h:58-191 |
| miner.cpp | `miner` | local block-template hashing / nonce search | miner.cpp (whole file) |

## 3. Public surface / entry points
No RPC handlers or CLI commands are owned here — this is a library linked by `cryptonote_core`, wallet, daemon, and tools. Externally callable surface (headers `cryptonote_format_utils.h`, `cryptonote_basic_impl.h`):
- Blob parsers: `parse_and_validate_tx_from_blob`, `parse_and_validate_tx_base_from_blob`, `parse_and_validate_tx_prefix_from_blob`, `parse_and_validate_block_from_blob` (cryptonote_format_utils.h:55-59,127-129).
- Emission/format: `get_block_reward` (cryptonote_basic_impl.h:82), `get_min_block_weight`, `get_max_tx_size`, `get_block_height`.
- Structural validators: `check_outs_valid`, `check_inputs_types_supported`, `check_money_overflow`/`check_inputs_overflow`/`check_outs_overflow`, `check_output_types`, `is_valid_decomposed_amount` (cryptonote_format_utils.h:134-143,268).
- Hashing: `get_transaction_hash`, `get_transaction_prefix_hash`, `get_block_hash`, `calculate_block_hash`, `get_block_longhash`, `get_tx_tree_hash` (cryptonote_format_utils.h:114-129,261-267).
- tx_extra: `parse_tx_extra`, `get_tx_pub_key_from_extra`, `get_additional_tx_pub_keys_from_extra`, `add_*` (cryptonote_format_utils.h:74-91).
- Wallet/address helpers: `get_account_address_from_str`, `generate_key_image_helper`, `is_out_to_acc*`, `lookup_acc_outs` (cryptonote_format_utils.h:95-107). The `serialization` BEGIN_SERIALIZE blocks on each type are the real attacker entry points (invoked by the parsers above).

## 4. Inbound relations
All consensus reach is via `cryptonote_core`. Representative callers (cited by the inbound search over `src/cryptonote_core/`):
- `cryptonote_core → parse_and_validate_block_from_blob` — blockchain.cpp:875 (process_block), cryptonote_core.cpp:1433 (handle_incoming_block).
- `cryptonote_core → parse_and_validate_tx_from_blob` — cryptonote_core.cpp:799 (handle_incoming_tx), tx_pool.cpp:573.
- `cryptonote_core → get_block_reward` — blockchain.cpp:1408 / :3599 (validate_miner_tx / reward calc), cryptonote_tx_utils.cpp:133 (construct_miner_tx).
- `cryptonote_core → check_outs_valid` — cryptonote_core.cpp:851.
- `cryptonote_core → check_money_overflow / check_outs_overflow` — cryptonote_core.cpp:869, blockchain.cpp:1367 (miner tx).
- `cryptonote_core → check_output_types` — cryptonote_core.cpp:918, blockchain.cpp:1373/:3205.
- `cryptonote_core → check_inputs_types_supported` — cryptonote_core.cpp:843.
- `cryptonote_core → is_valid_decomposed_amount` — blockchain.cpp:1390 (miner outs), :3072 (tx outs).
- `cryptonote_core → get_outs_money_amount / get_inputs_money_amount` — cryptonote_core.cpp:880-881, :1021 (block reward verify).
- `cryptonote_core → get_block_longhash / get_block_hash` — blockchain.cpp:2016 (PoW), :1197.
(Caller line numbers are the inbound-search agent's; treat as approximate locators, not exact-verified by me.)

## 5. Outbound relations
From `CMakeLists.txt:67-83`, `cryptonote_basic` links: `common`, `cncrypto`, `checkpoints`, `cryptonote_format_utils_basic`, `device`, `ringct_basic`, plus Boost. Key `#include`s:
- `ringct/rctTypes.h` for `rct::rctSig` embedded in `transaction` (cryptonote_basic.h:50,214).
- `crypto/crypto.h`, `crypto/hash.h` for keys/hashes/`check_key`/`cn_fast_hash`/RandomX (cryptonote_basic.h:47-48; cryptonote_format_utils.cpp uses `crypto::rx_slow_hash`, `cn_slow_hash` at :1625-1632).
- `cryptonote_config.h` for emission constants `MONEY_SUPPLY`, `EMISSION_SPEED_FACTOR_PER_MINUTE`, `FINAL_SUBSIDY_PER_MINUTE`, `CURRENT_TRANSACTION_VERSION`, `HF_VERSION_VIEW_TAGS` (cryptonote_basic.h:46; basic_impl.cpp:38).
- `device/device.hpp` — hashing/derivation delegated to `hw::device` (e.g. `get_transaction_prefix_hash` at cryptonote_format_utils.cpp:108-110).
- `serialization/*` archives — the binary_archive that decodes blobs.
- `common/base58.h`, `common/dns_utils.h` for address strings (basic_impl.cpp:40,43).
- hardfork.cpp additionally includes `blockchain_db/blockchain_db.h` (hardfork.cpp:33).

## 6. Key data structures
- `transaction_prefix` (cryptonote_basic.h:170): `version`, `unlock_time`, `vin` (`txin_v`), `vout` (`tx_out`), `extra`. Parse-time gate: `version==0 || version>CURRENT_TRANSACTION_VERSION → reject` (cryptonote_basic.h:185; `CURRENT_TRANSACTION_VERSION==2`, cryptonote_config.h:45).
- `txin_to_key` (cryptonote_basic.h:138): `amount`, `key_offsets` (relative ring offsets), `k_image` (double-spend tag). `key_offsets` are decoded to absolute via `relative_output_offsets_to_absolute` (cryptonote_format_utils.cpp:1520).
- `txin_gen` (cryptonote_basic.h:101): coinbase `height`; consumed by `get_block_height` (cryptonote_format_utils.cpp:834) and the block-202612 hash exception (cryptonote_format_utils.cpp:1464-1469).
- `tx_out` (cryptonote_basic.h:157): `amount` (cleartext for v1, must be 0 for ringct outputs by core rule), `target` variant. In ringct, `expand_transaction_1` copies the parsed output pubkey into `rv.outPk[n].dest` (cryptonote_format_utils.cpp:141) — the commitment binding used downstream.
- `block`/`block_header` (cryptonote_basic.h:484-574): `major_version`/`minor_version` (HF + vote), `timestamp`, `prev_id`, `nonce`, `miner_tx`, `tx_hashes`. Parse gate: `tx_hashes.size() > CRYPTONOTE_MAX_TX_PER_BLOCK → reject` (cryptonote_basic.h:571; constant `0x10000000`).
- `rct::rctSig rct_signatures` is embedded but owned/validated by `ringct`; `cryptonote_basic` only routes it through serialization and `expand_transaction_1` reconstruction.
- `tx_extra_field` variant (tx_extra.h:190): bounded by `TX_EXTRA_PADDING_MAX_COUNT`/`TX_EXTRA_NONCE_MAX_COUNT` (255) in their serialize bodies.

## 7. Consensus reachability
Directly reachable, but not the final arbiter. Shortest path: P2P/RPC block or tx blob → `cryptonote_core` → `parse_and_validate_{block,tx}_from_blob` (cryptonote_format_utils.cpp:201/1540) → type/overflow/decomposed-amount/output-type checks here → result feeds `Blockchain`'s accept/reject. The serialization gates (`version` bound at cryptonote_basic.h:185, `tx_hashes` bound at :571, tx_extra count bounds) and the structural validators (`check_outs_valid`, `check_*_overflow`, `check_output_types`) are *invoked as part of* the consensus accept/reject decision. Emission correctness flows through `get_block_reward` (basic_impl.cpp:83), whose output `cryptonote_core` compares against the miner tx outputs to bound coinbase. So a defect here (wrong reward, an accepted-but-invalid structure, a hash collision between distinct blobs) can change which chain nodes accept — i.e. it is consensus-reachable. The cryptographic value-conservation (range proofs, signature/commitment checks) is enforced in `ringct`/`cryptonote_core`, not here; that placement caps several severities below.

## 8. Trust boundaries & untrusted inputs
Attacker-controlled bytes enter exclusively through the deserializers, all reachable from untrusted P2P/RPC blobs:
- Transaction blob → `transaction::BEGIN_SERIALIZE_OBJECT` (cryptonote_basic.h:244) via `parse_and_validate_tx_from_blob` (cryptonote_format_utils.cpp:203). Sub-fields `vin`/`vout`/`extra`, `signatures`, `rct_signatures` all attacker-set.
- Block blob → `block::BEGIN_SERIALIZE_OBJECT` (cryptonote_basic.h:564) via `parse_and_validate_block_from_blob` (cryptonote_format_utils.cpp:1542).
- `tx_extra` bytes → `parse_tx_extra` (cryptonote_format_utils.cpp:551) and the per-field bodies in tx_extra.h (e.g. `tx_extra_padding::member_do_serialize` tx_extra.h:64, merge-mining nested archive tx_extra.h:140-150).
- Address strings (RPC/CLI/wallet, lower trust) → `get_account_address_from_str` (basic_impl.cpp:186), including a nested `parse_binary` of integrated-address data (basic_impl.cpp:231).
- `tx_pub_key`/derivations passed to `generate_key_image_helper` / `is_out_to_acc` come from tx bytes but operate with *local* secret keys (wallet boundary).
PoW seed/nonce (`block_header.nonce`, height) feed `get_block_longhash` (cryptonote_format_utils.cpp:1611) and `check_hash_64` (difficulty.cpp:105).

## 9. Per-bug-class risk

### inflation — sev: med, like: rare, conf: med
- `attacker_input:` block blob whose miner tx output amounts are attacker-chosen, parsed via `parse_and_validate_block_from_blob` (cryptonote_format_utils.cpp:1542); emission ceiling computed by `get_block_reward` (cryptonote_basic_impl.cpp:83-128) from `already_generated_coins`.
- `effect:` if `get_block_reward` returned a too-large `base_reward`, or `get_outs_money_amount` (cryptonote_format_utils.cpp:902) miscounted coinbase outputs, a block could mint XMR above schedule — supply break. The reward math uses `mul128`/`div128_64` with an explicit BUGFIX note for 32-bit saturation (basic_impl.cpp:112-122) and `assert(reward_lo < base_reward)`.
- `enforcing_check:` the actual coinbase-vs-reward comparison is NOT in this component — it lives in `cryptonote_core` (validate_miner_tx, caller blockchain.cpp:~1408/:3599). Within this component the guards are the overflow checks `check_outs_overflow` (cryptonote_format_utils.cpp:890) and the `> 2*median_weight` rejection in `get_block_reward` (basic_impl.cpp:107-110). `none found` for full value-conservation here (it is intentionally elsewhere).
- `boundary_condition:` emission constants are HF-versioned via the `version` arg (`DIFFICULTY_TARGET_V1/V2`, reward-zone selection at basic_impl.cpp:69-76,85). Severity capped at med (not crit) because the binding accept/reject of coinbase amount is in `cryptonote_core`; the counterfactual "if this enforcing check were absent" applies to the *core* check, not to code owned here.

### double_spend — sev: low, like: rare, conf: med
- `attacker_input:` `txin_to_key.k_image` and `key_offsets` are attacker bytes parsed at cryptonote_basic.h:144-148; offsets decoded by `relative_output_offsets_to_absolute` (cryptonote_format_utils.cpp:1520).
- `effect:` if a key image were not tracked/compared, the same output could be spent twice. This component only *carries* and *decodes* the key image; it never checks it against a spent set.
- `enforcing_check:` key-image uniqueness / spent tracking is enforced in `cryptonote_core`/`blockchain_db`, `none found` in this component. `relative_output_offsets_to_absolute` performs unchecked running addition (no overflow guard at cryptonote_format_utils.cpp:1523), but the resulting absolute offsets are validated against the output set by the DB layer, not here.
- `boundary_condition:` n/a (no gate in-component). Severity low: not consensus-reachable to a double-spend decision from code owned here.

### chain_split — sev: med, like: poss, conf: med
- `attacker_input:` any block/tx blob whose serialized form is ambiguous, or that hashes identically to a different logical object — entering via the parsers (cryptonote_format_utils.cpp:1542) and hashers (`calculate_transaction_hash` :1352, `calculate_block_hash` :1449).
- `effect:` if two distinct valid-looking blobs produced the same `get_transaction_hash`/`get_block_hash`, or if `parse_*` accepted a blob one node rejects, nodes could disagree on chain validity — a split. The v2 tx hash splits prefix/unprunable/prunable by `prefix_size`/`unprunable_size` set during parse (cryptonote_format_utils.cpp:1370-1375), and a consistency assert guards size relations (:1374).
- `enforcing_check:` parse-time structural gates — tx `version` bound (cryptonote_basic.h:185), `tx_hashes` count bound (cryptonote_basic.h:571), tx_extra count bounds (tx_extra.h:80,116), and `check_stream_state` (cryptonote_format_utils.cpp:560) requiring full consumption of tx_extra. The block-202612 hash exceptions (cryptonote_format_utils.cpp:1471-1490, :1618-1622) are hard-coded historical carve-outs. No additional canonical-encoding check beyond these is found in-component.
- `boundary_condition:` HF version gates output-type rules (`check_output_types`, HF_VERSION_VIEW_TAGS==15, cryptonote_format_utils.cpp:965-981) — a node on the wrong rule for a height would split. Severity med, likelihood poss: serialization/hash divergence is the classic split vector and a lot of attacker surface flows through these functions, but no concrete divergence is demonstrated from source alone.

### consensus_dos — sev: med, like: poss, conf: med
- `attacker_input:` malformed/oversized blobs and pathological tx_extra reaching the deserializers (cryptonote_format_utils.cpp:551; tx_extra.h:64-165) and arithmetic helpers.
- `effect:` a parser that loops/over-allocates, an unchecked vector size, or an assert/throw on attacker input could wedge or crash validation (liveness). Examples to weigh: `get_transaction_weight` throws on overflow (cryptonote_format_utils.cpp:434), several `CHECK_AND_ASSERT_THROW_MES` paths (e.g. :509, :1604), the merge-mining nested archive (tx_extra.h:147), and `power_integral`'s unbounded loop (cryptonote_format_utils.cpp:377-385, only used by `parse_amount`).
- `enforcing_check:` count bounds on tx_extra padding/nonce (tx_extra.h:80,116), `tx_hashes` bound (cryptonote_basic.h:571), `CRYPTONOTE_MAX_TX_SIZE` via `get_max_tx_size` (basic_impl.cpp:78), and `check_stream_state` requiring clean EOF (cryptonote_format_utils.cpp:560). Whether every parse path is bounded against allocation-amplification is NOT fully provable from source here — flagged as `none found` for a general size-amplification guard.
- `boundary_condition:` n/a (parsing happens pre-HF-gate). Severity med because liveness bugs in parsers are plausible and reachable, but no specific wedge is demonstrated.

### theft_keycompromise — sev: low, like: rare, conf: low
- `attacker_input:` tx public keys / additional pubkeys from tx bytes fed to `generate_key_image_helper` (cryptonote_format_utils.cpp:267) and `is_out_to_acc` (cryptonote_format_utils.cpp:1018), operating against the *local* wallet's `m_view_secret_key`/`m_spend_secret_key`.
- `effect:` a flaw deriving in_ephemeral keys or key images could in principle mis-spend or weaken a key; `encrypt_key`/`decrypt_key` (cryptonote_format_utils.cpp:1658-1672) protect wallet key material with a passphrase-derived hash.
- `enforcing_check:` `generate_key_image_helper_precomp` asserts the derived pubkey matches the output pubkey (`in_ephemeral.pub == out_key`, cryptonote_format_utils.cpp:369) before producing a key image; key derivation is delegated to `hw::device`.
- `boundary_condition:` wallet-side, not a consensus path (`n/a` for HF gate). Severity low / conf low: secret-key handling is here but the cryptographic strength lives in `crypto`/`device`, outside this map's scope.

### privacy_leak — sev: low, like: rare, conf: low
- `attacker_input:` n/a as an attacker *input*; relevant surface is data this component derives/exposes — the k-anonymity helpers `compare_hash32_reversed_nbits` / `make_hash32_loose_template` (cryptonote_basic_impl.cpp:314-358) used for masked LMDB fetches, and view-tag handling (`get_output_view_tag` cryptonote_format_utils.cpp:927, `out_can_be_to_acc` :993).
- `effect:` an incorrect loose-template or view-tag computation could narrow anonymity or aid linking; view tags are an intentional scan-time optimization that reveals a probabilistic match byte.
- `enforcing_check:` `none found` (this is a design property, not a guarded check). The helpers are documented in cryptonote_basic_impl.h:120-149.
- `boundary_condition:` view tags gated by `HF_VERSION_VIEW_TAGS` (cryptonote_format_utils.cpp:965). Severity low: privacy strength of these primitives is a cryptographic question deferred to the audit, not derivable from connectivity.

### rpc_wallet_rce_dos — sev: low, like: rare, conf: low
- `attacker_input:` address strings via `get_account_address_from_str` (cryptonote_basic_impl.cpp:186) including base58 decode and a nested `serialization::parse_binary` (basic_impl.cpp:231,241), reachable from RPC/CLI/wallet input. The legacy fixed-size path does a `reinterpret_cast` of a length-checked buffer (basic_impl.cpp:261-267).
- `effect:` a parser flaw could crash a wallet/daemon process consuming these strings (DoS); no direct code-exec path is visible from source.
- `enforcing_check:` length check `buff.size()!=sizeof(public_address_outer_blob)` before the cast (basic_impl.cpp:261), prefix/checksum validation (basic_impl.cpp:270-280), and `check_key` on both address keys (basic_impl.cpp:248).
- `boundary_condition:` not consensus-gated; this is a local-input surface (`n/a` for HF). Severity low: bounded parsing with length/checksum guards, no RCE primitive found.

## 10. Open questions / unverified
- Does `relative_output_offsets_to_absolute` (cryptonote_format_utils.cpp:1520) need an in-component overflow guard, or is the running-sum overflow always caught by the DB offset-range check in `blockchain_db`? (Cross-walk to blockchain_db/cryptonote_core.)
- Is full canonical-encoding (no two distinct blobs → same parsed object → same hash) enforced anywhere, or only the partial gates listed in §9 chain_split? Needs cross-walk to `serialization` and `cryptonote_core` re-serialize-and-compare logic.
- The coinbase amount ↔ `get_block_reward` comparison is asserted to be in `cryptonote_core` (blockchain.cpp ~1408/3599); exact enforcing line not verified here. Cross-walk to cryptonote_core inflation labelling.
- `is_valid_decomposed_amount` (cryptonote_format_utils.cpp:1638) — confirm which HF/tx-version the decomposed-amount rule is enforced under by `cryptonote_core` (blockchain.cpp:1390/:3072) and whether ringct outputs (amount 0) are exempt.
- tx_extra DoS: whether any parse path (esp. nested merge-mining archive, tx_extra.h:147) can amplify allocation beyond the 255-count field caps. Needs the `serialization` archive component's bounds.
- Inbound caller line numbers in §4 come from a sub-agent search and were not individually re-opened by me; treat as locators.

## 11. Provenance
- Model: Claude Opus 4.8 (1M context). Single authoring pass with one delegated Explore sub-agent for inbound-caller locations.
- Files read in full or part (all under `$STAGING/monero/src/cryptonote_basic/` unless noted): `cryptonote_basic.h`, `cryptonote_basic_impl.cpp`, `cryptonote_basic_impl.h`, `cryptonote_format_utils.h`, `cryptonote_format_utils.cpp` (functions across :105-1672), `tx_extra.h`, `verification_context.h`, `merge_mining.cpp`, `hardfork.cpp` (head), `difficulty.cpp` (head + fn index), `CMakeLists.txt`; plus `../cryptonote_config.h` (emission/version constants). Inbound callers located via Explore over `src/cryptonote_core/`.
- Pin: 101e607139dd26e1b58006ac1d4b9c86b8c7c418.
- Attestation: I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims derive from source code + in-tree comments only. No live inflation/double-spend candidate was identified that warranted the DISCLOSURE stop-procedure; the labels above reflect a coverage map, not a proof of correctness.
