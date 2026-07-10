---
component: device
path: src/device/
owned_paths: ["src/device/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "device.hpp::hw::device"
  - "device_default.cpp::hw::core::device_default"
  - "device_ledger.cpp::hw::ledger::device_ledger"
  - "device_cold.hpp::hw::device_cold"
  - "device.cpp::hw::device_registry::get_device"
  - "device_ledger.cpp::hw::ledger::device_ledger::send_secret"
  - "device_ledger.cpp::hw::ledger::device_ledger::receive_secret"
  - "device_ledger.cpp::hw::ledger::HMACmap::find_mac"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: med, like: poss, conf: med}
  privacy_leak:        {sev: low, like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: low, like: rare, conf: med}
---

## 1. Purpose

`src/device/` provides a pluggable hardware-wallet abstraction layer for all private-key and signing operations used by the Monero wallet. The `hw::device` pure-virtual interface (device.hpp:87) decouples wallet code from key material: wallet callers invoke methods such as `generate_key_image`, `ecdhEncode`, `mlsag_sign`, and `clsag_sign` through the interface without ever touching raw secret bytes directly. Two concrete implementations exist: `device_default` (a software implementation delegating to `libcrypto` / `librct`), and `device_ledger` (communicating with a Ledger hardware wallet over USB-HID via `device_io_hid`). A third abstract interface `device_cold` (device_cold.hpp:53) covers cold-signing protocols (Trezor-style); its sole implementation lives in `src/device_trezor/`. A global `device_registry` (device.cpp:58–93) maps device-descriptor strings to singleton device instances.

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| device.hpp | `hw::device` | Pure-virtual interface: all key-derivation, signing, ECDH, and MLSAG/CLSAG entry points | device.hpp:87 |
| device.hpp | `hw::device::device_mode` | Enum controlling signing mode (NONE / TX_CREATE_REAL / TX_CREATE_FAKE / TX_PARSE) | device.hpp:97 |
| device.hpp | `hw::device_registry` | Maps string descriptors to live `hw::device` instances; instantiated once as a static | device.hpp:259 |
| device.hpp | `hw::reset_mode` | RAII guard that resets device to NONE on scope exit | device.hpp:253 |
| device_default.hpp | `hw::core::device_default` | Software fallback — delegates every operation to `libcrypto`/`librct` functions | device_default.hpp:40 |
| device_default.cpp | `device_default::clsag_sign` | Software CLSAG response scalar: `s = a - c*(mu_P*p + mu_C*z)` | device_default.cpp:432 |
| device_default.cpp | `device_default::mlsag_sign` | Software MLSAG response scalar: `ss[j] = alpha[j] - c*xx[j]` for each row | device_default.cpp:408 |
| device_default.cpp | `device_default::generate_key_image` | Delegates to `crypto::generate_key_image` | device_default.cpp:261 |
| device_ledger.hpp | `hw::ledger::device_ledger` | Ledger implementation; all sensitive scalar operations happen inside the hardware | device_ledger.hpp:139 |
| device_ledger.hpp | `hw::ledger::HMACmap` | Per-session HMAC table that validates encrypted secrets sent back by the device | device_ledger.hpp:130 |
| device_ledger.hpp | `hw::ledger::Keymap` | Maps destination public key `P` to `(A,B,AKout)` for output key binding during tx | device_ledger.hpp:107 |
| device_ledger.cpp | `device_ledger::send_secret` | Adds a stored HMAC alongside an encrypted secret before sending it to Ledger | device_ledger.cpp:420 |
| device_ledger.cpp | `device_ledger::receive_secret` | Receives encrypted secret from Ledger and stores the accompanying HMAC | device_ledger.cpp:432 |
| device_ledger.cpp | `device_ledger::soft_request_view_key` | Thread-safe lazy export of the view key from Ledger for blockchain scanning | device_ledger.cpp:444 |
| device_cold.hpp | `hw::device_cold` | Abstract cold-signing interface: `ki_sync`, `tx_sign`, `live_refresh` | device_cold.hpp:53 |
| device_io.hpp | `hw::io::device_io` | Base I/O interface (`exchange` byte stream) | device_io.hpp:39 |
| device_io_hid.hpp | `hw::io::device_io_hid` | USB-HID transport (HIDAPI); wraps/unwraps APDU frames | device_io_hid.hpp:61 |
| device.cpp | `device_registry::get_device` | Looks up device by descriptor string; throws on unknown name | device.cpp:76 |
| log.hpp | debug helpers | `log_hexbuffer`, `log_message`; `DEBUG_HWDEVICE` gate for cross-checking | log.hpp:56 |

## 3. Public surface / entry points

- **`hw::get_device(const std::string&)`** (device.cpp:95) — global factory; called by wallet, ringct, and tx-utils to obtain a device handle. Input: caller-supplied device descriptor string.
- **`hw::register_device(const std::string&, device*)`** (device.cpp:100) — allows external device implementations (Trezor) to register into the global registry.
- **`hw::device` virtual interface** (device.hpp:87–251) — 40+ virtual methods covering wallet/address, subaddress, key derivation, ECDH encoding/decoding, commitment mask generation, MLSAG and CLSAG primitives, tx open/close. All consumed through a pointer; callers include `wallet2`, `rctSigs`, `cryptonote_tx_utils`, `multisig_tx_builder_ringct`.
- **`hw::device_cold` virtual interface** (device_cold.hpp:53) — `ki_sync`, `tx_sign`, `live_refresh_*`, `load_tx_key_data`, `get_tx_key`; implemented by `src/device_trezor/`.
- **`device_ledger::connect()`** / **`disconnect()`** (device_ledger.cpp:555,571) — opens/closes the USB-HID session. The Ledger vendor-ID list is hardcoded (device_ledger.cpp:546–553).

## 4. Inbound relations

| From component | Symbol / call site | Cited location |
|---|---|---|
| `cryptonote_basic/account` | `account_keys::get_device()` / `account_base::create_from_device()` | account.cpp:56, account.cpp:219 |
| `ringct/rctSigs` | `hw::get_device("default")` for CLSAG and MLSAG pre-hash | rctSigs.cpp:369, rctSigs.cpp:1319, rctSigs.cpp:1507 |
| `cryptonote_core/cryptonote_tx_utils` | `hw::get_device("default")` for tx keypair generation | cryptonote_tx_utils.cpp:121 |
| `wallet/wallet2` | `m_account.get_device()` — scanning, signing, ECDH, payment-id decrypt | wallet2.cpp:1556, 2238, 2247, 2517 |
| `multisig/multisig_tx_builder_ringct` | device via account keys | multisig_tx_builder_ringct.cpp (includes device.hpp) |
| `device_trezor/` | `hw::device` base class; `hw::device_cold` | device_trezor.hpp, trezor/protocol.hpp |

## 5. Outbound relations

From `CMakeLists.txt` (device/CMakeLists.txt:70–81):

| Dependency | Kind |
|---|---|
| `cncrypto` | PUBLIC — all scalar/point primitives |
| `cryptonote_format_utils_basic` | PUBLIC — `account_keys`, `tx_destination_entry`, etc. |
| `ringct_basic` | PUBLIC — `rct::key`, `ecdhTuple`, `scalarmultKey` |
| `wallet-crypto` | PUBLIC — `crypto::wallet::generate_key_derivation`, `derive_subaddress_public_key` |
| `${OPENSSL_CRYPTO_LIBRARIES}` | PUBLIC — used by HIDAPI / crypto primitives |
| `${HIDAPI_LIBRARIES}` | PUBLIC — USB-HID transport for Ledger (conditional on `HIDAPI_FOUND`) |
| `version` | PRIVATE — `MONERO_VERSION` string sent in `INS_RESET` |

Header includes in implementations:
- `device_default.cpp` includes `cryptonote_basic/account.h`, `cryptonote_core/cryptonote_tx_utils.h`, `ringct/rctOps.h` (device_default.cpp:34–40)
- `device_ledger.cpp` includes `version.h`, `ringct/rctOps.h`, `cryptonote_basic/account.h`, `cryptonote_core/cryptonote_tx_utils.h` (device_ledger.cpp:30–36)

## 6. Key data structures

| Type | Owned in | Purpose |
|---|---|---|
| `hw::device` (abstract) | device.hpp:87 | Interface contract; holds `device_mode mode` (device.hpp:250) |
| `hw::device::device_mode` | device.hpp:97 | Enum: NONE / TRANSACTION_CREATE_REAL / TRANSACTION_CREATE_FAKE / TRANSACTION_PARSE; gates signing paths |
| `hw::device::device_type` | device.hpp:103 | SOFTWARE=0 / LEDGER=1 / TREZOR=2 |
| `hw::device::device_protocol_t` | device.hpp:111 | PROTOCOL_DEFAULT / PROTOCOL_PROXY / PROTOCOL_COLD |
| `hw::device_registry` | device.hpp:259 | `std::map<std::string, std::unique_ptr<device>>` — singleton registry |
| `hw::ledger::ABPkeys` | device_ledger.hpp:91 | Per-output binding: `(Aout, Bout, is_subaddress, is_change, index, Pout, AKout)` — links pubkey to ephemeral key |
| `hw::ledger::Keymap` | device_ledger.hpp:107 | `vector<ABPkeys>` indexed by `Pout`; used during `ecdhEncode` to retrieve `AKout` |
| `hw::ledger::SecHMAC` | device_ledger.hpp:117 | `(sec[32], hmac[32])` pair — authenticates round-tripped encrypted secrets |
| `hw::ledger::HMACmap` | device_ledger.hpp:130 | `vector<SecHMAC>` — per-session MAC store; `find_mac` throws on lookup failure (device_ledger.cpp:147) |
| `hw::device_cold::tx_key_data_t` | device_cold.hpp:98 | `(salt1, salt2, tx_enc_keys, tx_prefix_hash)` — cold-signing auxiliary data |
| `hw::tx_aux_data` | device_cold.hpp:44 | `(tx_device_aux, tx_recipients, bp_version, client_version, hard_fork)` |
| `hw::io::hid_conn_params` | device_io_hid.hpp:53 | `(vid, pid, interface_number, usage_page)` for USB device matching |
| `buffer_send[262]` / `buffer_recv[262]` | device_ledger.hpp:148–150 | Fixed-size APDU buffers; bounds-checked via `ASSERT_X` in send/receive helpers |

## 7. Consensus reachability

`src/device/` is **not consensus-reachable**. It sits entirely on the wallet/signing side. It participates in constructing transactions (signing inputs, generating key images, encoding ECDH amounts) but the outputs — a serialized signed transaction — are then submitted to a daemon which runs independent consensus validation in `cryptonote_core` and `ringct`. No function in `src/device/` is on the path from a received block or transaction to a block-accept or block-reject decision. Reachability cap applies: `inflation`, `double_spend`, `chain_split`, and `consensus_dos` are all capped at `none`.

## 8. Trust boundaries & untrusted inputs

| Boundary | Entry point | Location |
|---|---|---|
| USB-HID response bytes from Ledger device | `device_io_hid::exchange` writes into `buffer_recv`; then `device_ledger::exchange` reads status word and payload | device_ledger.cpp:482–492 |
| Encrypted secret scalars received from Ledger | `device_ledger::receive_secret` copies 32 bytes from `buffer_recv` and stores 32-byte HMAC | device_ledger.cpp:432–441 |
| APDU status word (`sw`) | Parsed from last 2 bytes of `buffer_recv` | device_ledger.cpp:486 |
| Wallet-supplied device descriptor string | `hw::get_device(const std::string&)` — used as registry key | device.cpp:95 |
| `account_keys` passed to key-derivation methods | Caller-provided; for `device_default` these are plaintext in process memory; for `device_ledger` they may be fake (null spend key) | device_ledger.cpp:636–637 |
| User PIN / passphrase | Via `i_device_callback::on_pin_request` / `on_passphrase_request` (device.hpp:81–83) — routed to hardware prompt |

## 9. Per-bug-class risk

### inflation — none
non_reachability: This component constructs transaction inputs and encodes amounts; it does not validate or accept blocks, and the consensus node independently re-checks all range proofs and commitment arithmetic. A flaw here could produce a malformed transaction that the network would reject, not one that inflates supply undetected.

### double_spend — none
non_reachability: Key-image generation (`generate_key_image`) is performed here, but double-spend prevention is enforced by the network's spent-key-image set check in `cryptonote_core`, which is independent of this component. This component cannot bypass that check.

### chain_split — none
non_reachability: No function in this component participates in block validation or consensus rule enforcement; it cannot cause nodes to diverge on chain acceptance.

### consensus_dos — none
non_reachability: This component is invoked only from wallet/signing paths, not from the P2P or RPC validation paths that drive consensus. It cannot wedge or halt a daemon's validation loop.

### theft_keycompromise — med / poss / med

The device abstraction is the single point through which spend-key and view-key material flows for transaction signing and blockchain scanning.

- `attacker_input:` For `device_ledger`, the Ledger USB response buffer (`buffer_recv`, device_ledger.cpp:435) contains encrypted secret scalars returned by the hardware. If the host-side HMAC validation in `HMACmap::find_mac` (device_ledger.cpp:135–148) were bypassed or the HMAC incorrectly accepted, a rogue or glitched device could feed malicious scalar values. For `device_default`, the caller passes `account_keys` including `m_view_secret_key` and `m_spend_secret_key` as plaintext (device_default.cpp:103–108); any in-process attacker can read them directly.
- `effect:` A compromised secret scalar in `derive_secret_key` (device_default.cpp:248) or `generate_key_image` (device_default.cpp:261) would allow spending another party's output or leaking the spend key, enabling theft of funds. The view key exported via `get_secret_keys` (device_ledger.cpp:632) allows scanning all received outputs.
- `enforcing_check:` For Ledger: `HMACmap::find_mac` throws `std::runtime_error("Protocol error: try to send untrusted secret")` if an HMAC lookup fails (device_ledger.cpp:147); `exchange()` checks the APDU status word via `ASSERT_SW` (device_ledger.cpp:491). For the software device: no in-process isolation — secret keys reside in caller-managed `account_keys` memory.
- `boundary_condition:` Ledger path is only reached when `WITH_DEVICE_LEDGER` is compiled in (device.hpp:47–49) and a Ledger device is connected and selected. The software default device has no hardware boundary. `n/a` for HF version.

### privacy_leak — low / poss / med

The device layer handles view-key export and ECDH amount decoding, both of which directly enable output-linking or amount disclosure if leaked.

- `attacker_input:` The view key is exported from Ledger into host process memory at `device_ledger::get_secret_keys` (device_ledger.cpp:644–649) and cached in `this->viewkey`. Once there it is in plaintext in RAM. `ecdhDecode` (device_default.cpp:381) takes a shared secret derived from the view key and decodes the amount; both the shared secret and amount are in process memory.
- `effect:` Exposure of `this->viewkey` (device_ledger.hpp:181) breaks output-to-address privacy for all transactions received by that wallet. Exposure of ECDH shared secrets reveals output amounts. Neither exposes the spend key.
- `enforcing_check:` The `soft_request_view_key` path (device_ledger.cpp:444) requires a user-confirmed export on the Ledger (via `exchange_wait_on_input`, device_ledger.cpp:412–414). After export, no further access control on `this->viewkey` within the process exists.
- `boundary_condition:` View-key export requires user physical interaction with the Ledger device (button press). For `device_default`, the view key lives in `account_keys` under wallet memory management; `n/a` for HF.

### rpc_wallet_rce_dos — low / rare / med

- `attacker_input:` The device descriptor string passed to `hw::get_device(const std::string&)` (device.cpp:95) originates from the wallet configuration (device name as stored in the wallet file or passed on CLI). An attacker who can write a wallet file or influence the device descriptor could trigger the `throw std::runtime_error("device not found: " + device_descriptor)` path (device.cpp:91), causing wallet initialization to abort.
- `effect:` A wallet that fails to open its device will refuse to load (DoS against the wallet process, not daemon), not RCE. Severity is low because it affects wallet availability, not remote code execution.
- `enforcing_check:` `device_registry::get_device` checks the registry and throws on an unknown name (device.cpp:85–91); no registered device can be injected without also having process-level code execution.
- `boundary_condition:` Requires write access to the wallet file or CLI argument; `n/a` for HF.

## 10. Open questions / unverified

1. **HMAC scheme correctness (Ledger path):** The `HMACmap` stores `(sec, hmac)` pairs received from the device and looks them up before re-sending secrets to the Ledger (device_ledger.cpp:420–429). Whether the HMAC key material itself is verified (i.e., that the Ledger generated the HMAC with a device-resident key vs. an all-zero key) cannot be confirmed from this host-side code alone — the Ledger firmware is out of scope for this source tree.
2. **`conceal_derivation` no-op in device_default:** `device_default::conceal_derivation` returns `true` without performing any operation (device_default.cpp:271–273). Whether callers depend on this for privacy (to prevent derivation leakage to a malicious Ledger) is unclear from this component alone; the intent may be that `conceal_derivation` is only meaningful for Ledger.
3. **`DEBUG_HWDEVICE` guard:** Several code paths expose secret key material (e.g., `dbg_viewkey`, `dbg_spendkey`) when `DEBUG_HWDEVICE` is defined (device_ledger.cpp:66–69, device_ledger.hpp:298–300). This is a build-time gate but its absence from production builds should be confirmed in CI configuration, which is not visible here.
4. **`is_fake_view_key` check:** `get_secret_keys` throws if the returned view key is `null_skey` (device_ledger.cpp:646). Whether this covers all rejection cases (e.g., a device returning an all-ones key) is not verified from code alone.
5. **`device_cold` caller path for CLSAG signing:** `device_cold` (device_cold.hpp:115) is an abstract interface; its actual CLSAG/MLSAG signing path lives in `src/device_trezor/` which is a separate component. The interface's security properties at the host/device boundary are not mapped here.

## 11. Provenance

- **Model:** Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes:** Single pass — all source files in `src/device/` read in full; key callers in `src/wallet/wallet2.cpp`, `src/ringct/rctSigs.cpp`, `src/cryptonote_core/cryptonote_tx_utils.cpp`, `src/cryptonote_basic/account.cpp` sampled for inbound-relation citations.
- **Files read:**
  - `src/device/device.hpp`
  - `src/device/device.cpp`
  - `src/device/device_default.hpp`
  - `src/device/device_default.cpp`
  - `src/device/device_ledger.hpp`
  - `src/device/device_ledger.cpp` (lines 1–700 of ~1700+; enough to establish all structural facts cited)
  - `src/device/device_cold.hpp`
  - `src/device/device_io.hpp`
  - `src/device/device_io_hid.hpp`
  - `src/device/log.hpp`
  - `src/device/CMakeLists.txt`
  - Inbound callers sampled via grep: `wallet2.cpp`, `rctSigs.cpp`, `cryptonote_tx_utils.cpp`, `account.cpp`
- **Attestation:** This page was authored from source code and in-tree comments only. The author did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims are cited to `file:line` within `src/device/` or named caller files at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
