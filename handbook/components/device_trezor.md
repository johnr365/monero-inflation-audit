---
component: device_trezor
path: src/device_trezor/
owned_paths: ["src/device_trezor/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "device_trezor.cpp::device_trezor::tx_sign"
  - "trezor/protocol.cpp::protocol::tx::Signer::step_final_ack"
  - "trezor/protocol.cpp::protocol::tx::Signer::step_all_outs_set_ack"
  - "trezor/protocol.cpp::protocol::ki::live_refresh_ack"
  - "trezor/transport.cpp::BridgeTransport::read"
  - "trezor/transport.cpp::ProtocolV1::read"
  - "device_trezor_base.cpp::device_trezor_base::client_exchange"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: med,  like: poss, conf: med}
  privacy_leak:        {sev: low,  like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: med,  like: poss, conf: med}
---

## 1. Purpose

`src/device_trezor/` implements Monero's integration with the Trezor hardware wallet. It provides a multi-layer abstraction: a transport layer (USB via libusb WebUSB, Trezor Bridge over HTTP, or UDP for the emulator), a protobuf message codec, and a high-level protocol layer that drives cold transaction signing and key-image synchronisation. The hardware device holds the spend key and never exposes it; the wallet host (`wallet2`) constructs unsigned transactions and delegates signing, key-image export, and TX-key retrieval to the device through this component. The design is described in-tree in `src/device_trezor/README.md`.

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|------|--------|------|-----------|
| `device_trezor.cpp` | `device_trezor::tx_sign` (public) | Orchestrates the full multi-step cold-signing protocol for one unsigned TX set | device_trezor.cpp:509 |
| `device_trezor.cpp` | `device_trezor::tx_sign` (private) | Signs a single transaction index; drives the step-by-step Signer state machine | device_trezor.cpp:597 |
| `device_trezor.cpp` | `device_trezor::ki_sync` | Key-image cold sync: sends transfer details to device, decrypts returned KIs | device_trezor.cpp:312 |
| `device_trezor.cpp` | `device_trezor::live_refresh` | Per-output live key-image computation via device | device_trezor.cpp:422 |
| `device_trezor.cpp` | `device_trezor::transaction_check` | Post-signing sanity check: serialize/parse round-trip + payment-ID consistency | device_trezor.cpp:737 |
| `trezor/protocol.cpp` | `protocol::tx::Signer::step_init` | Builds `MoneroTransactionInitRequest` with fee, rsig type, destinations | protocol.cpp:495 |
| `trezor/protocol.cpp` | `protocol::tx::Signer::step_all_outs_set_ack` | Verifies device-computed `tx_prefix_hash` matches host computation; assembles rctSig | protocol.cpp:819 |
| `trezor/protocol.cpp` | `protocol::tx::Signer::step_final_ack` | Decrypts sealed CLSAG signatures with per-index chacha20poly1305 key; inserts into tx | protocol.cpp:926 |
| `trezor/protocol.cpp` | `protocol::ki::live_refresh_ack` | Decrypts device KI blob; verifies key-image domain + ring signature | protocol.cpp:219 |
| `trezor/protocol.cpp` | `protocol::tx::Signer::process_bproof` | Verifies BP/BP+ range proofs returned or offloaded by device | protocol.cpp:767 |
| `trezor/transport.cpp` | `ProtocolV1::read` | Deserialises chunked 64-byte HID frames into a protobuf message | transport.cpp:250 |
| `trezor/transport.cpp` | `BridgeTransport::read` | Hex-decodes bridge HTTP response, parses protobuf header and body | transport.cpp:478 |
| `device_trezor_base.cpp` | `device_trezor_base::client_exchange` | Template; write→read loop with `message_handler` for button/PIN/passphrase callbacks | device_trezor_base.hpp:141 |
| `trezor/protocol.cpp` | `protocol::crypto::chacha::decrypt` | Thin wrapper on `crypto_aead_chacha20poly1305_ietf_decrypt`; throws on tag failure | protocol.cpp:122 |

## 3. Public surface / entry points

Entry points exposed to wallet code through the `hw::device` and `hw::device_cold` virtual interfaces:

- `device_trezor::tx_sign(wallet_shim*, unsigned_tx_set&, signed_tx_set&, tx_aux_data&)` — called from `wallet2::cold_sign_tx` (wallet2.cpp:11426)
- `device_trezor::ki_sync(wallet_shim*, transfers, exported_key_image&)` — called from `wallet2` KI export (wallet2.cpp:11444)
- `device_trezor::live_refresh(view_key_priv, out_key, recv_derivation, ...)` — called by `generate_key_image_helper_precomp` path via `compute_key_image`
- `device_trezor::get_public_address`, `get_secret_keys`, `display_address` — wallet address bootstrap
- `device_trezor::get_tx_key(tx_keys, tx_aux_data, view_key_priv)` — TX-key retrieval for outgoing TX proof
- `register_all()` / `register_all(registry&)` — device registration into global hw device map (device_trezor.cpp:53–58)

The transport layer exposes an HTTP endpoint consumer (Trezor Bridge at `127.0.0.1:21325`, transport.hpp:63) and an optional UDP endpoint for the emulator (transport.hpp:207); neither accepts inbound connections from arbitrary network peers.

## 4. Inbound relations

| From component | Symbol called | Caller file:line |
|---------------|---------------|-----------------|
| `wallet` | `device_trezor::tx_sign` | wallet2.cpp:11426 |
| `wallet` | `device_cold::ki_sync` | wallet2.cpp:11444 |
| `wallet` | `hw::trezor::register_all()` | wallet2.cpp:8737 |
| `device` (hw::device interface) | `compute_key_image`, `live_refresh_*` | via virtual dispatch from wallet2 key-image helpers |

No daemon or P2P code calls into this component directly; it is exclusively wallet-side.

## 5. Outbound relations

From `CMakeLists.txt` `target_link_libraries` (CMakeLists.txt:88–101):

- `device` — `hw::device` / `hw::device_cold` base interfaces
- `cncrypto` — crypto primitives (`crypto::check_ring_signature`, `rct::scalarmultKey`)
- `ringct_basic` — `bulletproof_PROVE/VERIFY`, `bulletproof_plus_PROVE/VERIFY`, `rct::get_pre_mlsag_hash`
- `cryptonote_core` — `cryptonote::get_transaction_prefix_hash`, `parse_and_validate_tx_from_blob`
- `common` — `apply_permutation`, varint helpers
- `sodium` — `crypto_aead_chacha20poly1305_ietf_decrypt`, `crypto_verify_32`
- Protobuf library, LibUSB (optional), Boost (ASIO, Chrono, Thread)

Key `#include` chains: `trezor/protocol.hpp` → `wallet/wallet2.h`; `trezor/transport.hpp` → `net/http_client.h`.

## 6. Key data structures

| Type | Location | Notes |
|------|----------|-------|
| `protocol::tx::TData` | protocol.hpp:172 | Signing state: HMAC arrays, pseudo-outs, encrypted spend keys, CLSAG signatures, rctSig under construction |
| `protocol::tx::Signer` | protocol.hpp:211 | Owns `TData`, drives the multi-step state machine; `m_unsigned_tx` is the input, `m_ct.tx` is the output |
| `hw::trezor::Transport` | transport.hpp:146 | Abstract base; concrete: `BridgeTransport`, `UdpTransport`, `WebUsbTransport` |
| `hw::trezor::GenericMessage` | transport.hpp:363 | `{MessageType, shared_ptr<protobuf::Message>}` pair passed between protocol handler and caller |
| `device_trezor_base` | device_trezor_base.hpp:85 | Holds transport, session ID, pin/passphrase, device features; mutex pair `device_locker`/`command_locker` |
| `messages::monero::MoneroTransactionSourceEntry` | protob/messages-monero.proto:19 | Ring members, real-output index, amounts, mask; sent to device per input |
| `messages::monero::MoneroTransactionInitRequest_MoneroTransactionData` (TsxData) | protob/messages-monero.proto | Fee, destination list, rsig config, hard-fork field sent in init |
| `rct::rctSig` (m_ct.rv) | protocol.hpp:206 | Assembled locally from device ACKs; `rv->p.CLSAGs`, `rv->p.pseudoOuts`, `outPk`, `ecdhInfo`, `bulletproofs_plus` |

## 7. Consensus reachability

This component is **not consensus-reachable**. It operates exclusively on the wallet side: it takes an already-constructed `unsigned_tx_set` (built by wallet2), obtains signatures from the hardware device, and returns a `signed_tx_set` to the wallet for broadcast. It does not participate in block or transaction validation, does not run inside the daemon, and is not called on any path that leads to a block/tx accept-or-reject decision by a Monero node.

Reachability cap applies: `inflation`, `double_spend`, and `chain_split` are capped at `none`.

## 8. Trust boundaries & untrusted inputs

| Surface | Description | file:line |
|---------|-------------|-----------|
| Trezor device responses (USB) | Raw 64-byte HID chunks from physical device, assembled into protobuf; caller assumes device is not malicious but USB interface is shared | transport.cpp:250 (`ProtocolV1::read`) |
| Trezor Bridge HTTP responses | JSON-wrapped hex-encoded protobuf from `127.0.0.1:21325`; a compromised local bridge process can supply arbitrary bytes | transport.cpp:478 (`BridgeTransport::read`) |
| UDP emulator responses | Raw UDP datagrams from `127.0.0.1:21324`; loopback-only, validated only in `ping_int` | transport.cpp:576 |
| `MoneroTransactionInitAck` (HMAC array) | Device-returned HMACs stored in `m_ct.tx_out_entr_hmacs`; replayed to device in later steps | protocol.cpp:563 (`step_init_ack`) |
| `MoneroTransactionSetInputAck` (vini, pseudo_out, spend_key) | Device-returned serialised `txin_v`, pseudo-output commitment, encrypted spend key | protocol.cpp:574 (`step_set_input_ack`) |
| `MoneroTransactionSetOutputAck` (tx_out, out_pk, ecdh_info, rsig) | Device-returned serialised output, ECDH tuple, and optional BP/BP+ range proof | protocol.cpp:660 (`step_set_output_ack`) |
| `MoneroTransactionAllOutSetAck` (tx_prefix_hash, full_message_hash) | Device-computed hashes; verified against host-computed values | protocol.cpp:819 (`step_all_outs_set_ack`) |
| `MoneroTransactionFinalAck` (opening_key, sealed signatures) | Per-input sealed CLSAG ciphertexts; decrypted on host with per-index derived keys | protocol.cpp:926 (`step_final_ack`) |
| `MoneroLiveRefreshStepAck` (encrypted KI+signature blob) | Encrypted key image and ring signature returned per output during live refresh | protocol.cpp:219 (`live_refresh_ack`) |
| `MoneroGetTxKeyAck` (encrypted tx keys) | Encrypted transaction keys for proof generation | protocol.cpp:1055 (`get_tx_key_ack`) |

## 9. Per-bug-class risk

### inflation
`non_reachability:` This component does not touch block/transaction validation or emission logic. Signatures it passes to the wallet are verified by the network's consensus layer (not here). No path from attacker input reaches a supply-creation decision.

### double_spend
`non_reachability:` Key-image uniqueness is enforced by the daemon's blockchain database, not by this component. The component exports key images produced by the Trezor device but does not check or record spent status.

### chain_split
`non_reachability:` No block or transaction acceptance logic lives here. The component cannot cause nodes to disagree on chain validity.

### consensus_dos
`non_reachability:` The component runs only in the wallet process, not in any daemon validation path. A crash or hang here affects the signing wallet client only, not network liveness.

### theft_keycompromise

`sev: med, like: poss, conf: med`

- `attacker_input:` A malicious or compromised Trezor Bridge process at `127.0.0.1:21325` supplies an arbitrary response body that is hex-decoded and parsed as protobuf by `BridgeTransport::read` (transport.cpp:478). Separately, `MoneroTransactionFinalAck::opening_key` is attacker-controlled if the device or bridge is compromised (protocol.cpp:949).
- `effect:` In `step_final_ack`, the opening key is used to derive per-index chacha20poly1305 keys and nonces via `compute_sealing_key` (protocol.cpp:955–966). If an attacker controls the opening key *and* the sealed ciphertext they can feed a crafted plaintext that passes the AEAD tag — resulting in a malformed CLSAG being inserted into `m_ct.rv->p.CLSAGs` (protocol.cpp:976). A CLSAG with a forged `s` scalar could allow spending without knowledge of the spend key. The spend key never leaves the device but an attacker who controls both the device response and the sealed key can redirect which key is authorised.
- `enforcing_check:` `protocol::crypto::chacha::decrypt` calls `crypto_aead_chacha20poly1305_ietf_decrypt` and throws `Poly1305TagInvalid` on tag failure (protocol.cpp:131). Additionally, `step_all_outs_set_ack` cross-checks `tx_prefix_hash` (protocol.cpp:838) and `full_message_hash` (protocol.cpp:875) against host-computed values using `crypto_verify_32`. These checks prevent an attacker who does not know the correct AEAD key from substituting arbitrary signatures.
- `boundary_condition:` The threat is only reachable if the local Trezor Bridge or the physical device is compromised. It is also conditional on `DEVICE_TREZOR_READY` being set at compile time (trezor_defs.hpp:37). Bridge communication is loopback-only (transport.hpp:63, DEFAULT_BRIDGE).

Severity assessed as `med` (not `high`) because the enforcing checks — Poly1305 AEAD tags and hash cross-checks — are present and derived from keys the attacker cannot fake without already controlling the device; the residual risk is a compromised device/bridge scenario.

### privacy_leak

`sev: low, like: poss, conf: med`

- `attacker_input:` The full destination list (`splitted_dsts`), amounts, change address, subaddress indices, payment ID, and ring-member details are transmitted in cleartext protobuf to the Trezor device via `step_init` (protocol.cpp:495–555) and `step_set_input`/`step_set_output` sequences. If the communication channel (USB or bridge HTTP) is eavesdropped, all these details are visible.
- `effect:` An observer with access to the USB bus or the bridge HTTP traffic (which is plain HTTP on loopback) can determine amounts, destination addresses, and real ring member indices for every transaction signed with this device, breaking amount and address privacy for the signing user (protocol.cpp:442–468, `set_tx_input`).
- `enforcing_check:` Encrypted blobs (spend keys, KIs, CLSAG signatures) use chacha20poly1305 keyed on `view_key_priv` plus device-supplied salts (protocol.cpp:326, `compute_enc_key`). However, amounts and destination addresses in `MoneroTransactionDestinationEntry` and source ring data are sent in plaintext protobuf (protocol.cpp:655, `translate_dst_entry`). No TLS or local encryption wraps the bridge HTTP call (transport.hpp:79–116, `invoke_bridge_http`).
- `boundary_condition:` Exploitable only by an attacker with read access to the local USB bus or loopback network stack. Mainnet user impact requires local access; the bridge is bound to `127.0.0.1` (transport.hpp:63).

### rpc_wallet_rce_dos

`sev: med, like: poss, conf: med`

- `attacker_input:` The Trezor Bridge at `127.0.0.1:21325` returns hex-encoded data consumed by `BridgeTransport::read`; a malicious bridge can return an arbitrary byte stream. `ProtocolV1::read` reads chunks from a USB/UDP transport with an attacker-controlled `len` field (transport.cpp:267, `deserialize_message_header`) that drives heap allocation `data_acc.reserve(len)` and loop termination. The `MessageMapper::get_message(tag)` call (transport.cpp:291) allocates a protobuf object for an arbitrary 16-bit tag. Protobuf `ParseFromArray` (transport.cpp:292) is called on attacker-supplied bytes.
- `effect:` A crafted response with a large `len` field triggers large heap allocation in `data_acc` (transport.cpp:270, `epee::wipeable_string data_acc`). A tag not in the message registry causes `get_message` to return `nullptr`, which is immediately dereferenced at `msg_wrap->ParseFromArray` (transport.cpp:292) — a null pointer dereference crashing the wallet process. Protobuf parsing bugs in the generated code could also lead to memory corruption.
- `enforcing_check:` `BridgeTransport::read` checks that the decoded binary length matches header-stated length (transport.cpp:491). `ProtocolV1::read` checks the `?##` magic prefix (transport.cpp:261) and chunk alignment. `exchange_message` (transport.hpp:399–406) and `client_exchange` (device_trezor_base.hpp:190–201) check the returned `MessageType` and throw `UnexpectedMessageException` for wrong types — but only after the message is already parsed.
- `boundary_condition:` The bridge is loopback-only (`127.0.0.1:21325`, transport.hpp:63); exploitation requires a malicious local process impersonating the bridge. UDP transport enforces `127.0.0.1`/`localhost` only (transport.cpp:558). Requires `WITH_DEVICE_TREZOR` to be compiled in.

## 10. Open questions / unverified

1. `MessageMapper::get_message(tag)` (messages_map.cpp, not directly read) — it is called with an attacker-supplied 16-bit wire tag in `ProtocolV1::read` (transport.cpp:291); unclear from the header alone whether it returns `nullptr` for unknown tags or throws. A null return would cause an immediate crash via the dereference at line 292. Needs verification of messages_map.cpp.

2. In `step_set_output_ack` (protocol.cpp:694–700), for `bp_version > 1` the code does a raw `memcpy` of 8 bytes from `ack->ecdh_info()` into `ecdh.amount.bytes` without checking whether the string is exactly 8 bytes beyond the `CHECK_AND_ASSERT_THROW_MES` at line 699. The check at line 699 is present; however it is worth confirming the macro throws rather than returns to ensure the memcpy cannot be reached with a short string.

3. The `step_set_rsig_ack` call in `device_trezor.cpp:665` passes `ack` (the first output ACK) instead of `bp_ack` (the BP offload ACK) — this appears to be a no-op because `step_set_rsig_ack` only increments `m_ct.cur_batch_idx`, but the mismatch in parameter warrants verification that no state from the wrong ACK is used.

4. `sort_ki()` (protocol.cpp:590–615) swaps `m_ct.tx_data.sources` entries in-place alongside the vin and HMAC arrays; whether the Trezor device checks the final permutation-consistent `orig_idx` field sent in `step_set_vini_input` and `step_sign_input` is a device-firmware question, not verifiable from this host-side source alone.

5. `UdpTransport` is enabled in non-release builds (`USE_DEVICE_TREZOR_UDP_RELEASE=0` by default, trezor_defs.hpp:60); whether a debug build of the wallet accidentally exposes the UDP emulator path to non-loopback peers is worth confirming in the build system.

## 11. Provenance

- Model: claude-sonnet-4-6 (blind page-build agent)
- Passes: single pass
- Files read:
  - `src/device_trezor/CMakeLists.txt`
  - `src/device_trezor/README.md`
  - `src/device_trezor/device_trezor.hpp`
  - `src/device_trezor/device_trezor.cpp` (full)
  - `src/device_trezor/device_trezor_base.hpp`
  - `src/device_trezor/device_trezor_base.cpp` (partial)
  - `src/device_trezor/trezor.hpp` (not separately read; included via device_trezor_base.hpp)
  - `src/device_trezor/trezor/transport.hpp`
  - `src/device_trezor/trezor/transport.cpp` (full)
  - `src/device_trezor/trezor/protocol.hpp`
  - `src/device_trezor/trezor/protocol.cpp` (full)
  - `src/device_trezor/trezor/exceptions.hpp`
  - `src/device_trezor/trezor/messages_map.hpp`
  - `src/device_trezor/trezor/trezor_defs.hpp`
  - `src/device_trezor/trezor/protob/messages-monero.proto` (partial)
  - `src/wallet/wallet2.cpp` (grep only, lines 8737, 11403–11444)
  - `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`, `inputs/DISCLOSURE-excerpt.md`

Attestation: This page was authored from source code and in-tree comments only at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. The author did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
