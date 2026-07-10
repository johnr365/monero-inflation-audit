---
component: wallet
path: src/wallet/
owned_paths: ["src/wallet/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "wallet2.cpp::wallet2::process_new_transaction"
  - "wallet2.cpp::wallet2::scan_output"
  - "wallet2.cpp::wallet2::refresh"
  - "wallet2.cpp::wallet2::pull_blocks"
  - "wallet2.cpp::wallet2::get_outs"
  - "wallet2.cpp::wallet2::transfer_selected_rct"
  - "wallet2.cpp::wallet2::create_transactions_2"
  - "wallet2.cpp::wallet2::load_keys_buf"
  - "wallet2.cpp::wallet2::store_to"
  - "wallet_rpc_server.cpp::wallet_rpc_server::on_query_key"
  - "wallet_rpc_server.cpp::wallet_rpc_server::on_transfer"
  - "wallet_rpc_server.cpp::wallet_rpc_server::on_open_wallet"
  - "wallet_rpc_server.cpp::wallet_rpc_server::on_relay_tx"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: high, like: poss, conf: med}
  privacy_leak:        {sev: med,  like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: med,  like: poss, conf: med}
---

## 1. Purpose

`src/wallet/` implements the Monero user-side wallet: block scanning, output detection via view-key
derivation, key-image generation, ring-CT transaction construction, and a JSON-RPC server
(`wallet_rpc_server`) for programmatic access. It connects to a daemon via HTTP RPCs to fetch
blocks, outputs, and fee data; it does NOT validate transactions for block acceptance and makes no
consensus decisions. The wallet's trust model is explicit: it distinguishes between a "trusted
daemon" and an "untrusted daemon", and applies different checks accordingly
(`wallet2.cpp:1379`, `wallet2.cpp:1395`, `wallet2.cpp:9588–9603`).

## 2. Key files & symbols

| file | symbol | role | path:line |
|------|--------|------|-----------|
| wallet2.cpp | `wallet2::pull_blocks` | fetches raw blocks from daemon via `/getblocks.bin` | wallet2.cpp:3173 |
| wallet2.cpp | `wallet2::process_new_blockchain_entry` | dispatches each block's miner tx + txs to `process_new_transaction` | wallet2.cpp:3015 |
| wallet2.cpp | `wallet2::process_new_transaction` | scans a single tx for owned outputs, handles key image tracking | wallet2.cpp:2313 |
| wallet2.cpp | `wallet2::scan_output` | per-output: computes key image via `generate_key_image_helper_precomp`, decodes RCT amount via `decodeRct` | wallet2.cpp:2209 |
| wallet2.cpp | `wallet2::cache_tx_data` | extracts tx public keys from `tx.extra` for later scan | wallet2.cpp:2263 |
| wallet2.cpp | `wallet2::get_outs` | requests decoy outputs from daemon (`/get_outs.bin`); verifies real output is included in response | wallet2.cpp:9056 |
| wallet2.cpp | `gamma_picker::pick` | picks decoy output indices using gamma distribution | wallet2.cpp:1059 |
| wallet2.cpp | `wallet2::transfer_selected_rct` | builds RCT tx source entries, calls `construct_tx_and_get_tx_key` | wallet2.cpp:9862 |
| wallet2.cpp | `wallet2::create_transactions_2` | high-level send path: selects inputs, calls `get_outs`, then `transfer_selected_rct` | wallet2.cpp:10304 |
| wallet2.cpp | `wallet2::load_keys_buf` | decrypts and deserializes wallet keys file (chacha20/8); detects background-wallet format | wallet2.cpp:4982 |
| wallet2.cpp | `wallet2::store_to` | serializes and encrypts wallet cache to disk | wallet2.cpp:6833 |
| wallet2.cpp | `wallet2::sign_tx` | offline signing path for cold wallets: deserializes unsigned_tx_set, calls `construct_tx_and_get_tx_key` | wallet2.cpp:7799 |
| wallet_rpc_server.cpp | `wallet_rpc_server::on_transfer` | JSON-RPC handler for `transfer`; restricted-mode gated | wallet_rpc_server.cpp:1234 |
| wallet_rpc_server.cpp | `wallet_rpc_server::on_query_key` | exposes mnemonic, view key, or spend key over RPC; restricted-mode gated | wallet_rpc_server.cpp:2280 |
| wallet_rpc_server.cpp | `wallet_rpc_server::on_open_wallet` | opens a wallet file by name from `wallet-dir`; path traversal blocked | wallet_rpc_server.cpp:3662 |
| wallet_rpc_server.cpp | `wallet_rpc_server::on_relay_tx` | deserializes a hex blob as `pending_tx` and calls `commit_tx`; restricted-mode gated | wallet_rpc_server.cpp:1927 |
| node_rpc_proxy.cpp | `node_rpc_proxy` | caches daemon metadata (height, fees, hard forks) to reduce RPC round-trips | node_rpc_proxy.cpp:1 |
| ringdb.cpp | `ringdb` | LMDB store for used ring members to avoid ring reuse across sessions | ringdb.cpp:1 |

## 3. Public surface / entry points

**wallet2 (library)**
- `wallet2::refresh(bool trusted_daemon, ...)` — main scan loop; called from CLI/GUI and wallet-rpc auto-refresh (wallet2.h:853–856)
- `wallet2::create_transactions_2(...)` — primary send path (wallet2.h:909)
- `wallet2::transfer_selected_rct(...)` / `wallet2::transfer_selected(...)` — low-level tx builder (wallet2.h:885)
- `wallet2::sign_tx(unsigned_tx_set&, ...)` — cold-wallet offline signing (wallet2.h:902)
- `wallet2::load(...)` / `wallet2::store(...)` / `wallet2::store_to(...)` — wallet file I/O (wallet2.h:724–741)
- `wallet2::load_keys_buf(...)` — key decryption (wallet2.cpp:4982)
- `wallet2::commit_tx(pending_tx&)` — sends signed tx blob to daemon (wallet2.h:889)
- `wallet2::get_seed(...)` / `wallet2::get_account()` — key/seed export for CLI (wallet2.h:812, 769)

**wallet_rpc_server (executable `monero-wallet-rpc`)**
- HTTP JSON-RPC endpoint `/json_rpc` — ~70 mapped methods (wallet_rpc_server.h:69–168)
- Notable: `transfer`, `sweep_all`, `sign_transfer`, `submit_transfer`, `query_key`, `open_wallet`, `create_wallet`, `restore_deterministic_wallet`, `relay_tx`, `import_key_images`, `export_key_images`, `setup_background_sync`

## 4. Inbound relations

| from-component | symbol | caller file:line |
|----------------|--------|-----------------|
| simplewallet (src/simplewallet/) | `wallet2::refresh`, `wallet2::create_transactions_2`, `wallet2::sign_tx` | calls through CLI loop |
| wallet_rpc_server.cpp | `wallet2::refresh` | wallet_rpc_server.cpp:244 (auto-refresh loop) |
| wallet_rpc_server.cpp | `wallet2::commit_tx` | wallet_rpc_server.cpp:1215, 1966 |
| wallet_api (src/wallet/api/) | `wallet2` methods via `WalletImpl` wrapper | api/ subdirectory |

## 5. Outbound relations

**CMake `target_link_libraries` (wallet library, CMakeLists.txt:49–65)**
- `rpc_base`, `multisig`, `common`, `cryptonote_core`, `mnemonics`, `device_trezor`, `net`, `LMDB`, Boost (serialization, filesystem, system, thread, regex)

**Key `#include` (wallet2.cpp:54–97)**
- `cryptonote_core/cryptonote_tx_utils.h` — `construct_tx_and_get_tx_key`
- `ringct/rctSigs.h` — `decodeRct`, CLSAG/MLSAG prove/verify
- `multisig/multisig_tx_builder_ringct.h` — multisig tx construction
- `cryptonote_core/tx_sanity_check.h` — ring sanity check called after `get_outs` (wallet2.cpp:9040)
- `hardforks/hardforks.h` — hard-fork version used to select RCT type / CLSAG threshold (wallet2.cpp:892)
- `device/device_cold.hpp`, `device_trezor/device_trezor.hpp` — hardware wallet integration

## 6. Key data structures

| type | owner | relevant fields |
|------|-------|-----------------|
| `wallet2::keys_file_data` | wallet2.h:511 | `iv` (chacha IV), `account_data` (encrypted blob) |
| `wallet2::cache_file_data` | wallet2.h:522 | `iv`, `cache_data` (encrypted blob holding `m_transfers`, `m_payments`, `m_key_images`) |
| `wallet2::transfer_details` (via wallet2_basic) | wallet2.h:263 | `m_key_image`, `m_key_image_known`, `m_spent`, `m_global_output_index`, `m_amount`, `m_mask` — all cross trust boundary from daemon response |
| `wallet2::tx_scan_info_t` | wallet2.h:251 | `in_ephemeral` (pub/sec keypair), `ki` (key image), `mask`, `amount`, `money_transfered`, `received` |
| `wallet2::tx_construction_data` | wallet2.h:318 | `sources` (tx_source_entry), `splitted_dsts`, `rct_config`, `use_rct`, `use_view_tags` |
| `wallet2::pending_tx` | wallet2.h:413 | `tx` (cryptonote::transaction), `dust`, `fee`, `tx_key`, `selected_transfers` |
| `wallet2::unsigned_tx_set` | wallet2.h:454 | `txes` (vector<tx_construction_data>), `new_transfers` — crosses cold-wallet trust boundary |
| `wallet2::get_outs_entry` | wallet2.h:558 | `(global_output_index, public_key, rct::key mask)` — sourced from daemon `/get_outs.bin` response |
| `gamma_picker` | wallet2.h:84 | `rct_offsets` (from daemon), `gamma` distribution — drives decoy selection |

## 7. Consensus reachability

**Not consensus-reachable.** The wallet does not participate in block or transaction validation for
the purpose of deciding whether a block is accepted into any node's chain. It fetches blocks and
transactions from the daemon purely to scan for owned outputs and to construct new transactions for
submission. All block-accept/reject decisions are made by `cryptonote_core` on the daemon side.
The wallet's `process_new_transaction` (wallet2.cpp:2313) and `process_new_blockchain_entry`
(wallet2.cpp:3015) update local wallet state (balance, key images) but have no feedback path into
any node's consensus engine.

Reachability cap applies: `inflation`, `double_spend`, `chain_split` are capped at `none` (no
demonstrated indirect path to a block-accept decision).

## 8. Trust boundaries & untrusted inputs

| boundary | where attacker bytes enter | file:line |
|----------|---------------------------|-----------|
| **Daemon RPC — block data** | `/getblocks.bin` response deserialized in `pull_blocks`; blocks and output-index arrays accepted as-is | wallet2.cpp:3191–3200 |
| **Daemon RPC — output data** | `/get_outs.bin` response used to build ring members in `get_outs`; real-output presence check at lines 9592–9603, but daemon-supplied key and mask for decoys are used without further cryptographic verification at the wallet level | wallet2.cpp:9548–9656 |
| **Daemon RPC — fee/height metadata** | `node_rpc_proxy` caches fee estimates, block weight limit, hard-fork version, chain height from daemon; used to drive tx-construction parameters | node_rpc_proxy.cpp, wallet2.cpp:8498, 8560, 9066 |
| **Wallet keys file** | `load_keys_buf` deserializes chacha-encrypted blob from local filesystem; on-disk format assumed trusted but corrupt/malicious file could mis-set wallet flags | wallet2.cpp:4982–5050 |
| **Wallet cache file** | `store_to`/`load` reads chacha-encrypted cache containing `m_transfers`, `m_key_images`, `m_payments`; a modified cache could inject false transfer records | wallet2.cpp:6833 |
| **wallet-rpc JSON body** | HTTP request body parsed by epee's JSON-RPC framework; dispatched to `on_*` handlers; gated by optional HTTP digest auth and `m_restricted` flag | wallet_rpc_server.h:67–168, wallet_rpc_server.cpp:317–388 |
| **`relay_tx` hex blob** | Caller-supplied hex deserializes directly into `pending_tx` via `binary_archive`; no signature re-verification before `commit_tx` | wallet_rpc_server.cpp:1938–1966 |
| **`open_wallet` filename** | Caller-supplied filename from RPC; path separator (`/`, `\`, `:`) check blocks directory traversal, but confined to `m_wallet_dir` | wallet_rpc_server.cpp:3679–3704 |
| **Mnemonic/seed on restore** | `on_restore_deterministic_wallet` accepts caller-supplied mnemonic seed string; interpreted to reconstruct spend/view keys | wallet_rpc_server.cpp:3921 |

## 9. Per-bug-class risk

### 9.1 inflation
**Label: `{sev: none, like: rare, conf: high}`**

`non_reachability:` The wallet makes no block-accept decision; it cannot inject outputs into the
chain or alter emission. Inflation requires the daemon or cryptonote_core to accept an invalid
transaction, which is outside this component.

### 9.2 double_spend
**Label: `{sev: none, like: rare, conf: high}`**

`non_reachability:` Key-image tracking (spent detection) is a local wallet convenience feature
(`m_key_images` map); it does not prevent a double-spend at the network level. The daemon's
key-image set is the authoritative guard; this component submits signed transactions and trusts the
daemon to reject replays.

### 9.3 chain_split
**Label: `{sev: none, like: rare, conf: high}`**

`non_reachability:` The wallet has no block validation logic and no role in peer-to-peer block
propagation. It cannot cause consensus divergence between nodes.

### 9.4 consensus_dos
**Label: `{sev: none, like: rare, conf: high}`**

`non_reachability:` The wallet does not run any block-validation loop that could be wedged by
attacker input. Daemon RPC errors cause wallet exceptions (logged and surfaced to the user) but do
not affect daemon operation.

### 9.5 theft_keycompromise
**Label: `{sev: high, like: poss, conf: med}`**

- `attacker_input:` An attacker with access to the wallet-rpc HTTP endpoint (when authentication is
  disabled via `--disable-rpc-login` or credentials are stolen from the login file) can call the
  `query_key` JSON-RPC method. The method accepts a `key_type` string parameter over JSON.
  wallet_rpc_server.cpp:2280, wallet_rpc_server.cpp:141.
- `effect:` If `key_type == "spend_key"`, the raw spend secret key is returned in plaintext JSON
  response at wallet_rpc_server.cpp:2348: `m_wallet->get_account().get_keys().m_spend_secret_key`.
  If `key_type == "mnemonic"`, the full mnemonic seed phrase is returned at wallet_rpc_server.cpp:2332.
  Possession of the spend key allows complete theft of all funds.
- `enforcing_check:` `m_restricted` flag blocks the call when `--restricted-rpc` is set
  (wallet_rpc_server.cpp:2282–2287). When unrestricted, no additional auth check exists beyond the
  HTTP digest auth layer.
- `boundary_condition:` HTTP authentication is auto-generated and written to a local file when no
  `--rpc-login` is specified (wallet_rpc_server.cpp:356–380); `--disable-rpc-login` removes
  all HTTP auth. Authentication is enforced by the epee HTTP server layer, not by wallet2 itself.
  No hard-fork or version gate. `n/a`.

### 9.6 privacy_leak
**Label: `{sev: med, like: poss, conf: med}`**

- `attacker_input:` A malicious or compromised daemon can manipulate the `/get_outs.bin` response
  to return crafted output lists for decoy selection. The daemon supplies the `rct_offsets`
  distribution (wallet2.cpp:9083) and the candidate output set (wallet2.cpp:9548), which drive
  `gamma_picker::pick()` (wallet2.cpp:9214) and the final ring member list.
- `effect:` If the daemon supplies all-dummy outputs for decoy slots while knowing the real output
  (wallet2.cpp:9588–9591 comment explicitly names this attack vector), the attacker can identify
  the real spend among ring members, deanonymizing the sender.
- `enforcing_check:` A real-output presence check exists: the wallet verifies that the response
  includes the real output's index, public key, and commitment mask
  (wallet2.cpp:9592–9603). This check only validates the real output's presence, not the
  integrity of the decoy keys. A daemon that supplies valid-looking but attacker-chosen decoy
  keys can still reduce the anonymity set.
- `boundary_condition:` The attack requires a man-in-the-middle or malicious daemon. No HF gate.
  When `m_trusted_daemon == false`, the wallet applies the `tx_sanity_check` on the resulting ring
  (wallet2.cpp:9040), which provides some additional guard but does not fully prevent a crafted
  decoy set from a responsive adversarial daemon.

### 9.7 rpc_wallet_rce_dos
**Label: `{sev: med, like: poss, conf: med}`**

- `attacker_input:` An attacker with access to the wallet-rpc HTTP endpoint can send a
  `relay_tx` request containing an arbitrary hex blob. The blob is deserialized via
  `binary_archive` into a `pending_tx` struct (wallet_rpc_server.cpp:1951–1955).
  Additionally, `open_wallet` accepts a caller-supplied filename string (wallet_rpc_server.cpp:3679).
- `effect:` Malformed binary data in `relay_tx` could trigger exceptions or memory-safety issues
  inside the Boost binary archive deserializer or inside `cryptonote::transaction` deserialization,
  potentially causing a process crash (DoS). For `open_wallet`, the path traversal guard checks for
  `/`, `\`, `:` separators (wallet_rpc_server.cpp:3679–3691) but does not canonicalize the path;
  a crafted filename not containing those characters but exploiting OS-level path handling could
  access unintended files within the wallet-dir, though the scope is limited to `m_wallet_dir`.
- `enforcing_check:` `relay_tx` is restricted-mode gated (wallet_rpc_server.cpp:1929). HTTP
  digest auth is the primary gate; the `binary_archive` deserialization failure path
  (wallet_rpc_server.cpp:1957–1962) catches exceptions and returns an error code, limiting crash
  risk from trivially malformed input, though deep deserializer paths are not fully auditable
  from source alone.
- `boundary_condition:` Requires attacker to reach the HTTP endpoint (local or remote depending on
  bind address; no TLS enforced by default). No hard-fork gate. `n/a`.

## 10. Open questions / unverified

1. **Decoy key integrity**: The real-output presence check at wallet2.cpp:9592–9603 verifies index,
   public key, and mask but does not verify the decoy public keys against any canonical commitment.
   It is unclear whether a daemon returning subtly wrong decoy keys (e.g., keys that happen to be
   owned by the daemon operator) would be detectable.

2. **`binary_archive` deserialization safety**: The `relay_tx` path deserializes caller-supplied
   bytes into `pending_tx` (wallet_rpc_server.cpp:1951). The depth and safety of Boost
   `binary_archive` for partially malformed Monero structs (especially `rct::rctSig` inside
   `pending_tx.tx`) could not be fully traced from source alone; fuzzing would be needed.

3. **Background wallet cache trust**: `process_background_cache` (wallet2.cpp:13609) reads a
   chacha-encrypted background sync data structure from disk. If the background cache file is
   replaced (e.g., by a local attacker), the extent to which malformed cache data could cause
   incorrect transfer records or key-image state is unverified.

4. **`open_wallet` path confinement on non-POSIX**: The path-traversal check (wallet_rpc_server.cpp:3679–3691)
   checks for `/`, `\`, and `:` separators on Windows but only `/` on non-Windows. Whether the
   OS-level path handling on all supported platforms fully confines the resulting path to
   `m_wallet_dir` when unusual Unicode sequences are used was not verified.

5. **Seed exposure via `query_key` without explicit restricted-mode**: The comment at
   wallet_rpc_server.cpp:2332 reads `// send to the network, then wipe RAM :D`, suggesting the
   response string is not wiped after construction. Whether epee's response serialization zeroes
   this memory was not verified.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: 1 (single blind pass)
- **Files read (source only)**:
  - `$STAGING/inputs/page-template.md`
  - `$STAGING/inputs/risk-taxonomy.md`
  - `$STAGING/inputs/deny-read.md`
  - `$STAGING/inputs/DISCLOSURE-excerpt.md`
  - `$STAGING/monero/src/wallet/wallet2.h` (full)
  - `$STAGING/monero/src/wallet/wallet2.cpp` (sampled sections: lines 1–100, 2209–2400, 3015–3245, 3452ff, 4949–5050, 6827–6879, 9027–9680, 9862–9930, 10304ff)
  - `$STAGING/monero/src/wallet/wallet_rpc_server.h` (full)
  - `$STAGING/monero/src/wallet/wallet_rpc_server.cpp` (sampled sections: lines 84–153, 197–389, 1234ff, 1927–1976, 2280–2358, 3229ff, 3662–3730)
  - `$STAGING/monero/src/wallet/node_rpc_proxy.h` (full)
  - `$STAGING/monero/src/wallet/CMakeLists.txt` (full)
  - Bash grep searches across wallet2.cpp and wallet_rpc_server.cpp for targeted symbol locations
- **Attestation**: This page was derived from source code and in-tree comments only at pin
  `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. The author did NOT read research artifacts
  (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research
  papers). No credible live inflation or double-spend candidate was identified during this mapping
  pass; the component is not consensus-reachable.
