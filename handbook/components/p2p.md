---
component: p2p
path: src/p2p/
owned_paths: ["src/p2p/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "net_node.inl::node_server::handle_handshake"
  - "net_node.inl::node_server::handle_remote_peerlist"
  - "net_node.inl::node_server::sanitize_peerlist"
  - "net_node.inl::node_server::do_handshake_with_peer"
  - "net_node.inl::node_server::is_remote_host_allowed"
  - "net_node.inl::node_server::add_host_fail"
  - "net_peerlist.h::peerlist_manager::merge_peerlist"
  - "net_peerlist.h::peerlist_manager::append_with_peer_white"
  - "p2p_protocol_defs.h::COMMAND_HANDSHAKE_T"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: low,  like: poss, conf: med}
  consensus_dos:       {sev: med,  like: poss, conf: med}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: low,  like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: low,  like: poss, conf: med}
---

## 1. Purpose

`src/p2p/` implements Monero's peer-to-peer networking layer: TCP connection management, the Levin-protocol handshake, peerlist gossip (white/gray/anchor tiers), ban and rate-limit logic, and multi-zone routing (clearnet, Tor, I2P). It is a carrier layer that delivers serialized blobs to and from `cryptonote_protocol/`; it performs no block or transaction validation itself. Its template parameter `t_payload_net_handler` (instantiated as `cryptonote_protocol_handler`) owns all consensus decisions; p2p only controls which peers the node talks to and how those bytes flow.

## 2. Key files & symbols

| file | symbol | role | path:line |
|---|---|---|---|
| `net_node.h` | `node_server<T>` | Main P2P server template: connection lifecycle, ban map, zone management | net_node.h:127 |
| `net_node.h` | `network_zone` | Per-zone state: peerlist, net server, notifier, connection counts | net_node.h:161 |
| `net_node.h` | `p2p_connection_context_t<T>` | Per-connection context: peer_id, support_flags, sent_addresses | net_node.h:110 |
| `net_node.inl` | `node_server::handle_handshake` | Inbound handshake handler; validates network_id, calls `process_payload_sync_data` | net_node.inl:2584 |
| `net_node.inl` | `node_server::do_handshake_with_peer` | Outbound handshake initiator; validates network_id, processes peerlist and payload | net_node.inl:1138 |
| `net_node.inl` | `node_server::handle_remote_peerlist` | Validates and merges a peer-supplied peerlist into the gray list | net_node.inl:2241 |
| `net_node.inl` | `node_server::sanitize_peerlist` | Drops loopback/local/zero-IP entries and bad pruning seeds from incoming peerlists | net_node.inl:2206 |
| `net_node.inl` | `node_server::add_host_fail` | Increments fail score; bans host after `P2P_IP_FAILS_BEFORE_BLOCK` | net_node.inl:402 |
| `net_node.inl` | `node_server::is_remote_host_allowed` | Checks per-host and per-subnet ban maps | net_node.inl:172 |
| `net_node.inl` | `node_server::is_host_limit` | Enforces max_in_connection_count and per-IP max_connections | net_node.inl:224 |
| `net_node.inl` | `node_server::make_new_connection_from_peerlist` | Selects outbound peers with subnet deduplication and pruning-stripe preference | net_node.inl:1546 |
| `net_peerlist.h` | `peerlist_manager` | White/gray/anchor peerlist with multi-index containers; manages trimming | net_peerlist.h:99 |
| `net_peerlist.h` | `peerlist_manager::merge_peerlist` | Merges remote entries into gray list, filtered by caller-provided predicate | net_peerlist.h:229 |
| `net_peerlist.h` | `peerlist_manager::append_with_peer_white` | Upserts into white list; protects `last_seen` from untrusted data | net_peerlist.h:347 |
| `net_peerlist.h` | `peerlist_manager::get_peerlist_head` | Builds the peerlist to gossip; randomises order when `anonymize=true` | net_peerlist.h:278 |
| `p2p_protocol_defs.h` | `COMMAND_HANDSHAKE_T` | Wire struct for handshake request/response (network_id, payload, peerlist) | p2p_protocol_defs.h:175 |
| `p2p_protocol_defs.h` | `COMMAND_TIMED_SYNC_T` | Wire struct for periodic sync (payload + peerlist refresh) | p2p_protocol_defs.h:211 |
| `p2p_protocol_defs.h` | `basic_node_data` | Handshake node metadata: network_id, peer_id, my_port, support_flags | p2p_protocol_defs.h:149 |
| `p2p_protocol_defs.h` | `peerlist_entry_base<T>` | One entry in the gossip peerlist: address, id, last_seen, pruning_seed, rpc_port | p2p_protocol_defs.h:59 |
| `net_node_common.h` | `i_p2p_endpoint<T>` | Interface exposed to `cryptonote_protocol`: relay, send_txs, block_host, add_host_fail | net_node_common.h:53 |

## 3. Public surface / entry points

- **Levin command handlers** registered in `BEGIN_INVOKE_MAP2`: `handle_handshake` (ID 1001), `handle_timed_sync` (ID 1002), `handle_ping` (ID 1003), `handle_get_support_flags` (ID 1007). All inbound commands are first filtered by `is_filtered_command` which drops non-handshake, non-timed-sync, non-tx-notify commands for non-public zones (net_node.cpp:317).
- **`i_p2p_endpoint<T>` interface** (net_node_common.h:53): `relay_notify_to_list`, `send_txs`, `invoke_notify_to_peer`, `drop_connection`, `block_host`, `add_host_fail` — callable by `cryptonote_protocol_handler`.
- **CLI arguments** (net_node.cpp:121–179): `--p2p-bind-ip`, `--p2p-bind-port`, `--out-peers`, `--in-peers`, `--ban-list`, `--add-priority-node`, `--add-exclusive-node`, `--tx-proxy`, `--anonymous-inbound`, `--max-connections-per-ip`, `--enable-dns-blocklist`.
- **Public API** (net_node.h:259–293): `block_host`, `unblock_host`, `block_subnet`, `get_blocked_hosts`, `change_max_out_public_peers`, `get_public_peerlist`.

## 4. Inbound relations

| from-component | symbol | caller file:line |
|---|---|---|
| `cryptonote_protocol` | calls `i_p2p_endpoint::relay_notify_to_list` to propagate block/tx notifications | cryptonote_core/cryptonote_core.cpp (via protocol handler) |
| `cryptonote_protocol` | calls `i_p2p_endpoint::send_txs` to route local transactions | net_node_common.h:56 |
| `cryptonote_protocol` | calls `i_p2p_endpoint::block_host` / `add_host_fail` on protocol violations | net_node_common.h:63–67 |
| `daemon` / `rpc` | calls `node_server::block_host`, `get_blocked_hosts`, `change_max_out_public_peers` via RPC handlers (e.g. `ban`, `set_out_peers`) | (callers outside this subdir) |

## 5. Outbound relations

CMake `target_link_libraries` (CMakeLists.txt:36–48):

| library | purpose |
|---|---|
| `cryptonote_core` | `process_payload_sync_data`, `get_payload_sync_data` via `t_payload_net_handler` |
| `net` | `boosted_tcp_server`, Levin async handler, SOCKS client, address types, TLS |
| `version` | Monero version string |
| Boost: `chrono`, `program_options`, `filesystem`, `system`, `thread`, `serialization` | Networking, CLI, storage |

Key `#include` chains: `net_node.inl` includes `cryptonote_core/cryptonote_core.h` (net_node.inl:58); `net_node.h` includes `cryptonote_protocol/levin_notify.h` (net_node.h:47), `net/abstract_tcp_server2.h` (net_node.h:50), `net/levin_protocol_handler_async.h` (net_node.h:51).

## 6. Key data structures

| type | defined in | fields of note |
|---|---|---|
| `peerlist_entry_base<T>` | p2p_protocol_defs.h:59 | `adr`, `id` (uint64), `last_seen` (int64), `pruning_seed` (uint32), `rpc_port` (uint16), `rpc_credits_per_hash` |
| `anchor_peerlist_entry_base<T>` | p2p_protocol_defs.h:89 | `adr`, `id`, `first_seen` |
| `basic_node_data` | p2p_protocol_defs.h:149 | `network_id` (uuid), `my_port`, `rpc_port`, `peer_id`, `support_flags` |
| `network_config` | p2p_protocol_defs.h:129 | `max_out_connection_count`, `max_in_connection_count`, `packet_max_size`, `handshake_interval` |
| `p2p_connection_context_t<T>` | net_node.h:110 | `peer_id`, `support_flags`, `m_in_timedsync`, `is_ping`, `sent_addresses` |
| `peerlist_manager` | net_peerlist.h:99 | `m_peers_white` / `m_peers_gray` (boost multi-index by addr+time), `m_peers_anchor` |
| `node_server<T>::network_zone` | net_node.h:161 | `m_peerlist`, `m_net_server`, `m_config`, `m_notifier`, atomic peer counts, `m_can_pingback` |
| `node_server<T>` ban maps | net_node.h:489–491 | `m_blocked_hosts` (string→time_t), `m_blocked_subnets` (ipv4_subnet→time_t), `m_host_fails_score` |

`last_seen` is protected from untrusted inflation in `append_with_peer_white` (net_peerlist.h:370–371): when `trust_last_seen=false` the remote-supplied value is discarded and the existing value kept.

## 7. Consensus reachability

**Not directly consensus-reachable.** The p2p layer delivers blobs to `t_payload_net_handler::process_payload_sync_data` (called at net_node.inl:1179 and net_node.inl:2622) and `t_payload_net_handler::on_callback`, but the accept/reject decision for blocks and transactions is made inside `cryptonote_protocol_handler` and ultimately `cryptonote_core`. P2P can influence *which peers* and *which data* are fed to the protocol handler (eclipse/peer-selection path), but it never itself decides whether a block or transaction is valid.

Indirect eclipse path: a malicious peer controls all entries in the white peerlist (via peerlist gossip through `handle_remote_peerlist` → `merge_peerlist` → gray promotion → `make_new_connection_from_peerlist`) → node connects only to adversary-controlled peers → adversary feeds a divergent chain. This is the one indirect route to a chain-split effect (see §9 chain_split).

## 8. Trust boundaries & untrusted inputs

All bytes arriving from network peers are untrusted. The primary trust boundary crossings are:

1. **Handshake request blob** (`COMMAND_HANDSHAKE_T::request_t`): deserialized from the raw TCP stream by the Levin handler before `handle_handshake` is called. Contains `basic_node_data` (network_id, peer_id, my_port, support_flags) and `payload_data` (CORE_SYNC_DATA from the peer). Entry point: net_node.inl:2584.

2. **Handshake response blob** (`COMMAND_HANDSHAKE_T::response_t`): received from a remote node we dialed, processed in `do_handshake_with_peer`. Contains `basic_node_data`, `payload_data`, and `local_peerlist_new` (up to `P2P_MAX_PEERS_IN_HANDSHAKE` entries). Entry point: net_node.inl:1152.

3. **Timed-sync response peerlist** (`COMMAND_TIMED_SYNC_T::response_t::local_peerlist_new`): delivered to `handle_remote_peerlist` at net_node.inl:1250.

4. **Timed-sync request payload** (`COMMAND_TIMED_SYNC_T::request_t::payload_data`): passed directly to `process_payload_sync_data` at net_node.inl:2537.

5. **Peerlist entries** (`peerlist_entry`): each entry carries an address, id, last_seen, pruning_seed, rpc_port from the remote. Sanitized in `sanitize_peerlist` (net_node.inl:2206); `last_seen` is zeroed out before merge (net_node.inl:2235).

6. **DNS blocklist** (when `--enable-dns-blocklist`): TXT records from `blocklist.moneropulse.*` are parsed and passed to `block_host`/`block_subnet` (net_node.inl:2106–2155).

7. **`--ban-list` file** (CLI): read at startup, parsed as IP/subnet strings, passed to `block_host`/`block_subnet` (net_node.inl:503–546).

## 9. Per-bug-class risk

### inflation — none
non_reachability: P2P makes no emission or supply decisions; it delivers bytes to `process_payload_sync_data` which delegates to `cryptonote_core`; no amount arithmetic or RingCT/CLSAG verification occurs here.

### double_spend — none
non_reachability: Spent key-image tracking and output validation are performed in `cryptonote_core`/`blockchain`; p2p is a transport layer with no visibility into key images.

### chain_split — low / poss / med
**Indirect eclipse-attack path only.**

- `attacker_input:` Adversary-controlled `local_peerlist_new` entries in a `COMMAND_HANDSHAKE_T::response_t` or `COMMAND_TIMED_SYNC_T::response_t`, received over the TCP connection. Entry point: net_node.inl:1170 (`do_handshake_with_peer` callback calls `handle_remote_peerlist`); net_node.inl:1250 (timed-sync path).
- `effect:` If the attacker populates the victim's white peerlist exclusively with adversary IPs (eclipse), subsequent `make_new_connection_from_peerlist` (net_node.inl:1546) selects only adversary peers, which can then serve a divergent chain to `process_payload_sync_data`, causing the victim to follow a minority fork — a per-node chain-split effect.
- `enforcing_check:` `handle_remote_peerlist` enforces: (a) peerlist size ≤ `P2P_MAX_PEERS_IN_HANDSHAKE` (net_node.inl:2243); (b) `sanitize_peerlist` drops loopback/local/zero-IP/bad-pruning entries (net_node.inl:2206–2237); (c) entries not in the same zone are rejected (net_node.inl:2252–2259); (d) `merge_peerlist` filters via `is_remote_host_allowed` and `is_addr_recently_failed` (net_node.inl:2265–2266); (e) `make_new_connection_from_peerlist` performs /24 subnet deduplication over existing connections (net_node.inl:1603–1700). These controls make full eclipse hard but do not make it impossible against a target with an empty or small existing peerlist.
- `boundary_condition:` n/a — no HF gate; applies to any running node. Harder if anchor peers are in use (net_node.h:369, net_node.inl:1511).

### consensus_dos — med / poss / med
**Two sub-paths: peerlist exhaustion and handshake amplification.**

- `attacker_input:` (a) Repeated inbound TCP connections each triggering a `COMMAND_HANDSHAKE`, or (b) malformed/large peerlist blobs inside handshake/timed-sync responses that pass the Levin size gate but consume CPU in `sanitize_peerlist` / `merge_peerlist`. Entry points: net_node.inl:2584 (inbound handshake), net_node.inl:1152 (outbound handshake response).
- `effect:` (a) Connection slot exhaustion: if `max_in_connection_count` is reached, legitimate peers are refused (net_node.inl:227–229), impairing sync. (b) Gray-list flooding: up to `P2P_LOCAL_GRAY_PEERLIST_LIMIT` entries can be poisoned by attacker-supplied entries, degrading outbound peer selection quality (net_peerlist.h:202).
- `enforcing_check:` `is_host_limit` enforces `max_in_connection_count` and per-IP `max_connections` (net_node.inl:224–240). `handle_remote_peerlist` rejects lists larger than `P2P_MAX_PEERS_IN_HANDSHAKE` (net_node.inl:2243). `add_host_fail` bans hosts exceeding `P2P_IP_FAILS_BEFORE_BLOCK` failures (net_node.inl:410–416).
- `boundary_condition:` n/a — no HF gate; default `max_connections` per IP = 1 (net_node.cpp:179, net_node.inl:654).

### theft_keycompromise — none
non_reachability: No private keys, wallet seeds, or signing operations are present in this layer; key material lives in `wallet2` and `cryptonote_core`.

### privacy_leak — low / poss / med
**Peerlist timing side-channel (documented in-tree).**

- `attacker_input:` An adversary issues two sequential `COMMAND_TIMED_SYNC` or `COMMAND_HANDSHAKE` calls and observes the peerlist returned. Entry point: net_node.inl:2584 (`handle_handshake` fills `rsp.local_peerlist_new` at line 2677).
- `effect:` Presence or absence of a peer address across two calls can reveal when the victim recently connected to that peer, leaking connection-graph information. Described in the in-tree comment citing Cao et al. 2019 at net_peerlist.h:294.
- `enforcing_check:` `get_peerlist_head` with `anonymize=true` shuffles the full white list and zeroes `last_seen` before trimming to `depth` entries (net_peerlist.h:296–313). `handle_handshake` calls this with `anonymize=true` (net_node.inl:2677). The `sent_addresses` set on the context deduplicates addresses across calls (net_node.inl:2678, net_node.inl:2573).
- `boundary_condition:` n/a.

### rpc_wallet_rce_dos — low / poss / med
**DNS blocklist parsing surface and ban-list file parsing.**

- `attacker_input:` (a) Attacker-controlled TXT records from DNS blocklist servers (`blocklist.moneropulse.*`) when `--enable-dns-blocklist` is set. Entry point: net_node.inl:2130 (`update_dns_blocklist`). (b) Attacker-controlled `--ban-list` file content at startup: net_node.inl:503.
- `effect:` Malformed IP/subnet strings passed to `net::get_ipv4_subnet_address` or `net::get_network_address` are parsed in the `net/` layer; parsing errors are logged and skipped (net_node.inl:2150). If a parsing bug exists in `net/`, it would be triggered from this path. The direct effect here is at most incorrect banning (DoS by over-banning legitimate peers), not RCE from the p2p code itself.
- `enforcing_check:` Both paths log and skip unrecognised entries (net_node.inl:2150 `MWARNING`; net_node.inl:545 `MERROR`). The `dns_blocklist` feature is disabled by default (`arg_enable_dns_blocklist` defaults to false, net_node.cpp:162).
- `boundary_condition:` DNS blocklist: requires `--enable-dns-blocklist` CLI flag (net_node.inl:2108). Ban-list file: requires `--ban-list` CLI argument.

## 10. Open questions / unverified

1. **Levin deserialization depth**: The maximum packet size is gated by `packet_max_size` (`P2P_DEFAULT_PACKET_MAX_SIZE`) configured in `network_zone::set_config_defaults` (net_node.h:231), but the actual enforcement is in `net/levin_protocol_handler_async.h` (outside this subdir). Whether deeply nested KV-serialized payloads can cause stack overflow before the size check fires was not traced here.

2. **Eclipse hardness vs anchor list size**: The anchor peerlist is emptied at startup to populate outbound connections (net_node.inl:1962–1963 via `get_and_empty_anchor_peerlist`). How quickly a fresh node with no anchor peers can be eclipsed (before white-list population) was not quantified from source alone.

3. **`is_host_limit` race**: `m_current_number_of_in_peers` is an `std::atomic<unsigned int>` updated by a background thread every second (net_node.inl:1033); `is_host_limit` reads `m_current_number_of_in_peers` (net_node.inl:227) while the real count may differ. The actual connection count used for the gate is the stale atomic. Whether this creates a meaningful window for connection-limit bypass under contention was not verified.

4. **Pruning-seed validation range**: `sanitize_peerlist` checks `pruning_seed` is within `[make_pruning_seed(1, LOG_STRIPES), make_pruning_seed(1<<LOG_STRIPES, LOG_STRIPES)]` (net_node.inl:2225). The exact behaviour for seed=0 (non-pruned) vs. out-of-range seeds in subsequent peerlist selection logic (`get_pruning_stripe`) was not fully traced.

5. **Zone cross-contamination**: `handle_remote_peerlist` rejects entries whose zone differs from the connection zone (net_node.inl:2252–2259), but the check is on `peer.adr.get_zone()` which depends on address-type parsing in `net/`; a bug there could admit cross-zone entries.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6), blind page-build agent
- **Passes**: single pass, all files in `src/p2p/` read in full at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- **Files read**: `p2p_protocol_defs.h`, `net_peerlist.h`, `net_peerlist.cpp` (empty — impl is header-inline), `net_node.h`, `net_node.inl` (full, 3080+ lines), `net_node.cpp`, `net_node_common.h`, `CMakeLists.txt`; plus staging inputs `page-template.md`, `risk-taxonomy.md`, `deny-read.md`, `DISCLOSURE-excerpt.md`
- **Attestation**: This page was authored from source code and in-tree comments only. I did NOT read research artifacts: FINDINGS.md, audit/, ideas/, LOG.md, STATE.md, BLOCKERS.md, PLAN.md, TRIAGE-*, experiments/, repro/, gpt-5.5-retest/, research papers, or any *.tmp.md or gpt-* plan files.
