---
component: net
path: src/net/
owned_paths: ["src/net/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "tor_address.cpp::tor_address::make"
  - "tor_address.cpp::host_check"
  - "tor_address.cpp::from_onion_v3"
  - "tor_address.cpp::validate_v3_onion_checksum"
  - "i2p_address.cpp::i2p_address::make"
  - "parse.cpp::get_network_address"
  - "parse.cpp::socks::endpoint::get"
  - "socks.cpp::client::set_connect_command"
  - "socks.cpp::client::connect_and_send"
  - "dandelionpp.cpp::connection_map::get_stem"
  - "http.cpp::client::set_proxy"
  - "socks_connect.cpp::connector::operator()"
  - "resolve.cpp::dnssec::resolve_hostname"
  - "zmq.cpp::zmq::receive"
  - "zmq.cpp::zmq::send"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: low,  like: poss, conf: med}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: med,  like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: low,  like: poss, conf: med}
---

## 1. Purpose

`src/net/` is the network-transport support library for the Monero daemon and wallet.
It provides: typed address representations for Tor (`tor_address`) and I2P (`i2p_address`) hidden services including Base32 decode and checksum validation; URI/SOCKS-proxy parsing helpers (`parse.cpp`, `socks.cpp`, `socks_connect.cpp`); a thin HTTP-client proxy adapter (`http.cpp`); DNSSEC-aware hostname resolution (`resolve.cpp`); a Dandelion++ stem-routing map (`dandelionpp.cpp`); and thin ZMQ send/receive wrappers (`zmq.cpp`).
It does not contain any block or transaction validation logic; its role is purely connection setup and address hygiene.
The library is a dependency of `p2p`, `cryptonote_protocol`, `rpc`, `wallet2`, and daemon layers.

## 2. Key files & symbols

| file | symbol | role | path:line |
|---|---|---|---|
| tor_address.h/cpp | `tor_address::make` | Parse + validate a `.onion` v3 address string | tor_address.cpp:131 |
| tor_address.cpp | `host_check` | Character-set, length, checksum, and point validation for v3 onion | tor_address.cpp:67 |
| tor_address.cpp | `from_onion_v3` | Base32-decode a 56-char onion address to 35 bytes | tor_address.cpp:228 |
| tor_address.cpp | `validate_v3_onion_checksum` | SHA3-256 checksum verification of decoded onion payload | tor_address.cpp:273 |
| i2p_address.h/cpp | `i2p_address::make` | Parse + validate a `.b32.i2p` address string | i2p_address.cpp:106 |
| parse.h/cpp | `get_network_address` | Dispatch address string to Tor/I2P/IPv4/IPv6 typed value | parse.cpp:157 |
| parse.h/cpp | `socks::endpoint::get` | Parse a SOCKS proxy URI into typed endpoint + credentials | parse.cpp:269 |
| socks.h/cpp | `client::set_connect_command` | Encode a SOCKS4/4a/5 CONNECT request into the wire buffer | socks.cpp:661 |
| socks.h/cpp | `client::connect_and_send` | Asynchronously connect to proxy and send command | socks.cpp:755 |
| socks_connect.h/cpp | `socks::connector::operator()` | Boost.Asio connect functor for epee HTTP client via SOCKS | socks_connect.cpp:59 |
| http.h/cpp | `net::http::client::set_proxy` | Wire an epee HTTP client to a SOCKS proxy endpoint | http.cpp:39 |
| dandelionpp.h/cpp | `connection_map::get_stem` | Map a source UUID to a stem-phase outbound connection UUID | dandelionpp.cpp:183 |
| resolve.h/cpp | `dnssec::resolve_hostname` | DNSSEC-validated A/AAAA + TLSA record lookup | resolve.cpp:40 |
| zmq.h/cpp | `zmq::receive` / `zmq::send` | EINTR-retrying ZMQ message I/O helpers | zmq.cpp |
| host.h | `canonicalize_host` | Lowercase a hostname in-place before validation | host.h:12 |
| error.h/cpp | `net::error` enum | All net-layer error codes | error.h:37 |
| fwd.h | forward declarations | Header-only forward decls for net types | fwd.h:34 |

## 3. Public surface / entry points

The library is consumed as a static library (`libnet`). External callers use:

- `tor_address::make(boost::string_ref address, uint16_t default_port)` — `tor_address.h:91`
- `tor_address::_load(portable_storage&, section*)` — deserialized from P2P peer-list blobs; `tor_address.h:94`
- `i2p_address::make(boost::string_ref address)` — `i2p_address.h:76`
- `i2p_address::_load(portable_storage&, section*)` — `i2p_address.h:79`
- `net::get_network_address(boost::string_ref, uint16_t)` — `parse.h:125`
- `net::get_ipv4_subnet_address(boost::string_ref, bool)` — `parse.h:138`
- `net::get_tcp_endpoint(boost::string_ref)` — `parse.h:141`
- `net::socks::endpoint::get(boost::string_ref uri)` — `parse.h:152`
- `net::socks::client::connect_and_send(...)` / `send(...)` — `socks.h:208,223`
- `net::socks::connector::operator()(...)` — `socks_connect.h:54`
- `net::http::client::set_proxy(const std::string&)` — `http.h:41`
- `net::dandelionpp::connection_map::get_stem(const uuid&)` — `dandelionpp.h:103`
- `net::dnssec::resolve_hostname(...)` — `resolve.h:45`
- `net::zmq::receive(void*, int)` / `net::zmq::send(span, void*, int)` — `zmq.h:144,161`
- `from_onion_v3` / `validate_v3_onion_checksum` — free functions in `tor_address.h:160,167`

## 4. Inbound relations

Who calls or includes this component:

- `src/p2p/net_node.h` and `net_node.cpp` — include `net/tor_address.h`, `net/i2p_address.h`, `net/parse.h` for peer-list address types and proxy configuration
- `src/p2p/p2p_protocol_defs.h` — includes `net/tor_address.h`, `net/i2p_address.h` for P2P handshake node-data structs
- `src/p2p/net_peerlist_boost_serialization.h` — serializes `tor_address`/`i2p_address` in peer-list
- `src/cryptonote_protocol/levin_notify.cpp` — includes `net/dandelionpp.h` for Dandelion++ stem routing
- `src/rpc/zmq_server.h`, `src/rpc/zmq_pub.h` — include `net/zmq.h` for ZMQ I/O helpers
- `src/rpc/core_rpc_server.cpp`, `src/rpc/bootstrap_daemon.cpp` — include `net/parse.h`, `net/http.h`
- `src/wallet/wallet2.cpp`, `src/wallet/wallet2.h` — include `net/parse.h`, `net/http.h` for proxy config
- `src/wallet/message_transporter.cpp` — includes `net/http.h`
- `src/wallet/api/wallet_manager.cpp` — includes proxy/address helpers
- `src/common/download.cpp`, `src/common/util.cpp` — consume `net/http.h` and parse helpers
- `src/daemon/main.cpp` — includes `net/zmq.h`

## 5. Outbound relations

CMake (`CMakeLists.txt:34`): `target_link_libraries(net common epee cncrypto PkgConfig::libzmq ${Boost_ASIO_LIBRARY})`

Key `#include` dependencies from within `src/net/`:

- `common/expect.h` — used throughout for `expect<T>` error-or-value type
- `serialization/keyvalue_serialization.h`, `storages/portable_storage.h` — used in `_load`/`store` methods (tor_address.cpp:43-45, i2p_address.cpp:37-38)
- `net/net_utils_base.h` — `epee::net_utils::network_address`, `ipv4_network_address`, etc.
- `crypto/crypto.h` — `crypto::rand_idx`, `crypto::random_device` used by Dandelion++ (dandelionpp.cpp:37)
- `crypto/crypto-ops.h` — `ge_frombytes_vartime` used for Ed25519 point validation of onion pubkey (tor_address.cpp:89)
- `openssl/evp.h` — SHA3-256 for onion v3 checksum (tor_address.cpp:47)
- `common/dns_utils.h` — `tools::DNSResolver` used in resolve.cpp:43
- `string_tools.h`, `string_tools_lexical.h` — IP/port string parsing
- `<zmq.h>` — ZMQ C library (zmq.cpp)
- Boost.Asio, Boost.Endian, Boost.Spirit.Karma, Boost.UUID — networking and serialization

## 6. Key data structures

| type | owner file | fields / notes |
|---|---|---|
| `net::tor_address` | tor_address.h:65 | `char host_[63]` (null-terminated, 56-char base32 + ".onion" + NUL), `uint16_t port_` |
| `net::i2p_address` | i2p_address.h:51 | `char host_[61]` (52-char base32 + ".b32.i2p" + NUL), no separate port field (returns 1) |
| `net::socks::endpoint` | parse.h:147 | `boost::asio::ip::tcp::endpoint address`, `user_and_pass userinfo`, `socks::version ver` |
| `net::uri_components` | parse.h:82 | `string scheme`, `user_and_pass userinfo`, `string hostport` — intermediate URI parse result |
| `net::user_and_pass` | parse.h:62 | `string user`, `string pass` — percent-decoded SOCKS credentials |
| `net::dandelionpp::connection_map` | dandelionpp.h:43 | `vector<uuid> out_mapping_`, `vector<pair<uuid,size_t>> in_mapping_`, `vector<size_t> usage_count_` |
| `net::zmq::context` / `net::zmq::socket` | zmq.h:105,108 | `unique_ptr` RAII wrappers for ZMQ context and socket handles |
| `net::dnssec::service_response` | resolve.h:39 | `vector<string> ip`, `vector<string> tlsa` |
| `tor_serialized` (anon) | tor_address.cpp:95 | KV-serialized `{string host, uint16_t port}` used as epee deserialization intermediary |
| `socks::client::buffer_` | socks.h:111 | `uint8_t buffer_[1024]` — fixed-size on-stack SOCKS wire buffer; size checked before write |

None of these structures cross into block/transaction validation code; they are purely transport-layer.

## 7. Consensus reachability

Not consensus-reachable. `src/net/` contains no block or transaction accept-or-reject logic. The shortest outward path terminates at network connection setup: `p2p/net_node.cpp` uses `tor_address`/`i2p_address` to decide *how* to connect to a peer, but the connection itself does not influence which blocks or transactions are accepted. The Dandelion++ `connection_map` governs *which* peer a stem-phase transaction is forwarded to, not whether the transaction is valid.

Reachability cap applies: `inflation`, `double_spend`, and `chain_split` are capped at `none` (no indirect path to a block-accept decision found in source).

## 8. Trust boundaries & untrusted inputs

| input source | entry point | file:line |
|---|---|---|
| Peer-list P2P blob (deserialized from remote peer) | `tor_address::_load(portable_storage&, section*)` | tor_address.cpp:149 |
| Peer-list P2P blob (deserialized from remote peer) | `i2p_address::_load(portable_storage&, section*)` | i2p_address.cpp:117 |
| Operator-supplied CLI/config proxy URI string | `socks::endpoint::get(boost::string_ref uri)` | parse.cpp:269 |
| Operator-supplied proxy string via RPC/wallet | `net::http::client::set_proxy(const std::string&)` | http.cpp:39 |
| Remote host string forwarded by epee HTTP client | `socks::connector::operator()(remote_host, remote_port, ...)` | socks_connect.cpp:60 |
| DNS responses (via unbound) | `dnssec::resolve_hostname(const std::string&, ...)` | resolve.cpp:40 |
| ZMQ socket receive (RPC layer) | `net::zmq::receive(void* socket, int flags)` | zmq.cpp (receive function) |
| Free-form address string from user or P2P | `net::get_network_address(boost::string_ref, uint16_t)` | parse.cpp:157 |

Key internal boundary: `tor_address::_load` checks `in.host.size() < sizeof(host_)` before `memcpy`, and also re-runs `host_check` unless the string is the literal `unknown_host` sentinel (tor_address.cpp:152). This is the primary guard against a malformed peer-supplied onion address overflowing the fixed `host_[63]` buffer.

## 9. Per-bug-class risk

### inflation
**Label: none**
`non_reachability:` This component contains no emission, output commitment, or supply-cap logic. Attacker bytes enter as address or proxy strings and exit as TCP connections; they never reach a block-accept or coin-creation decision.

### double_spend
**Label: none**
`non_reachability:` Key-image tracking and output-spent checks are entirely outside this library. No path from any `src/net/` symbol touches the key-image set or output database.

### chain_split
**Label: none**
`non_reachability:` Block validation, fork selection, and hardfork gating are in `cryptonote_core` and `blockchain`. `src/net/` neither reads nor writes those structures.

### consensus_dos
**Label: low**

`attacker_input:` A remote peer sends a malformed serialized peer-list entry whose `.host` field is a valid-length onion string but contains a crafted value that causes repeated SHA3-256 computation in `validate_v3_onion_checksum` or `ge_frombytes_vartime` in `host_check`. Entry point: `tor_address::_load` at tor_address.cpp:149, which calls `host_check` at tor_address.cpp:67, which calls `from_onion_v3` (tor_address.cpp:83) and `validate_v3_onion_checksum` (tor_address.cpp:85) and `ge_frombytes_vartime` (tor_address.cpp:89) on each valid-format address.

`effect:` CPU overhead per-peer-list entry per-connection; a peer flooding novel addresses with syntactically valid-format but checksum-failing onion addresses could cause repeated cryptographic work at the daemon. Effect would be local resource exhaustion (liveness), not a supply/consensus break. Source: tor_address.cpp:67-92.

`enforcing_check:` `in.host.size() < sizeof(host_)` length gate at tor_address.cpp:152, and the call returns `false` early on `host_check` failure, preventing the address from entering the peer list. The OpenSSL call allocates and frees a context per invocation (tor_address.cpp:289-296); no per-address rate-limiting is visible in this file.

`boundary_condition:` Rate limiting of peer-list inbound data is upstream in `p2p/net_node`; not visible in `src/net/` source. The cryptographic cost is bounded per-address but not across addresses per-connection. `n/a` for HF gate.

### theft_keycompromise
**Label: none**
`non_reachability:` Private key material is not handled in `src/net/`. The only credentials are SOCKS username/password for proxy authentication, which are operator-configured, not cryptographic wallet keys.

### privacy_leak
**Label: med**

`attacker_input:` An operator or attacker-controlled configuration string supplied to `net::http::client::set_proxy(const std::string& address)` (http.cpp:39) or `socks::endpoint::get` (parse.cpp:269). If a Tor/I2P user misconfigures or is deceived into using a cleartext SOCKS proxy (e.g., `socks4://attacker-host:1080`), the proxy server learns the `.onion` or `.b32.i2p` destination and timing. Additionally, `dandelionpp::connection_map::get_stem` (dandelionpp.cpp:183) assigns a stable stem peer per source UUID for the duration of a stem epoch; a malicious peer positioned as the stem hop learns which transactions originated from this node.

`effect:` Destination address of wallet RPC connections disclosed to the proxy operator, or transaction origin linkable by the stem peer. These are privacy harms (deanonymization), not supply breaks. Sources: http.cpp:39-63; socks_connect.cpp:59-107; dandelionpp.cpp:183-209.

`enforcing_check:` No enforcing check in `src/net/` itself against cleartext proxy use. Proxy URI validation (`socks::endpoint::get`) verifies format and scheme legality but does not enforce Tor-tunneled transport. Dandelion++ stem assignment uses `crypto::rand_idx` for initial selection (dandelionpp.cpp:99) which limits predictability but does not prevent a positioned attacker from being the assigned stem.

`boundary_condition:` Depends on operator configuration (proxy CLI flags) and network topology. No hardfork gate. `n/a`.

### rpc_wallet_rce_dos
**Label: low**

`attacker_input:` The ZMQ receive helper `net::zmq::receive(void* socket, int flags)` reads a message from a ZMQ socket into a `std::string`; the caller in `src/rpc/` passes this to RPC dispatch. A malformed or oversized ZMQ message could stress the string allocation path. Additionally, `socks::connector::operator()` (socks_connect.cpp:60) throws `std::runtime_error` or `std::system_error` on bad proxy/host (socks_connect.cpp:63, 82, 101) — if not caught by the caller this could terminate a connection thread.

`effect:` Local denial of service (connection drop or thread exception) for one RPC or wallet connection. Not RCE from source review. Buffer sizes in the SOCKS client are statically bounded (`buffer_[1024]`, checked before write at socks.cpp:186-208); no heap overflow path is visible.

`enforcing_check:` `net::zmq::receive` returns `expect<std::string>` on ZMQ error (does not throw); the ZMQ library itself enforces message framing. Fixed-size `buffer_[1024]` with pre-write size checks in `write_domain_header` (socks.cpp:186-208) and `write_v5_userpass` (socks.cpp:210-239). The `process_v5` coroutine throws `std::runtime_error` if buffer offset arithmetic overflows (socks.cpp:485).

`boundary_condition:` ZMQ socket is bound to the configured RPC port (operator-configured); exposure depends on whether the port is publicly reachable. `n/a` for HF gate.

## 10. Open questions / unverified

1. **Per-connection rate-limiting of peer-list address deserialization**: `tor_address::_load` and `i2p_address::_load` invoke cryptographic validation (`ge_frombytes_vartime`, SHA3-256 via OpenSSL EVP) per address. Whether `p2p/net_node` applies any per-peer or per-epoch limit on peer-list processing before calling `_load` is not visible from `src/net/` alone.

2. **ZMQ message size cap**: `net::zmq::receive` returns the full ZMQ message body as a `std::string`. Whether the ZMQ socket or the RPC layer enforces a maximum message size before allocation is not visible in `src/net/zmq.cpp`; this may be set via `zmq_setsockopt(ZMQ_MAXMSGSIZE)` elsewhere.

3. **Dandelion++ stem epoch reset**: `connection_map::get_stem` assigns a stable stem for the lifetime of the map object. Whether and how often the map is replaced (the epoch) is determined in `cryptonote_protocol/levin_notify.cpp`, outside this component. A very long epoch increases the privacy risk from a positioned stem peer.

4. **SOCKS5 user/pass length constraint**: `write_v5_userpass` enforces `max_length = 255` for user and pass (socks.cpp:212-213). Whether callers validate user/pass length before `socks::endpoint::get` parses the URI is not checked here.

5. **`from_onion_v3` residual bits**: The Base32 decoder accumulates bits in a `uint64_t` and emits bytes when `bit_size >= 8`. For a 56-character input (280 bits), 280 mod 8 = 0, so no residual bits should remain. This is not explicitly asserted in the code (tor_address.cpp:228-270).

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Pass**: single blind pass
- **Files read** (all from `src/net/` at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`):
  - `CMakeLists.txt`, `fwd.h`, `host.h`, `error.h`, `error.cpp`
  - `tor_address.h`, `tor_address.cpp`
  - `i2p_address.h`, `i2p_address.cpp`
  - `parse.h`, `parse.cpp`
  - `socks.h`, `socks.cpp`
  - `socks_connect.h`, `socks_connect.cpp`
  - `http.h`, `http.cpp`
  - `dandelionpp.h`, `dandelionpp.cpp`
  - `resolve.h`, `resolve.cpp`
  - `zmq.h`, `zmq.cpp` (header fully read; .cpp read to line 60 — error_category and retry_op; send/receive bodies not fully read)
  - Grep of callers across `src/` (file-list only, not content)
- **Attestation**: This page was authored from source code and in-tree comments only. I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
