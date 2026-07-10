---
component: common
path: src/common/
owned_paths: ["src/common/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "varint.h::tools::read_varint"
  - "varint.h::tools::write_varint"
  - "dns_utils.cpp::tools::dns_utils::load_txt_records_from_dns"
  - "dns_utils.cpp::tools::DNSResolver::get_record"
  - "base58.cpp::tools::base58::decode_addr"
  - "threadpool.cpp::tools::threadpool::submit"
  - "pruning.cpp::tools::has_unpruned_block"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: low,  like: rare, conf: med}
  consensus_dos:       {sev: low,  like: poss, conf: med}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: none, like: rare, conf: high}
  rpc_wallet_rce_dos:  {sev: low,  like: rare, conf: med}
---

## 1. Purpose

`src/common/` is a shared utility library providing foundational building blocks used across the
Monero codebase. It supplies varint encode/decode (the canonical wire encoding for integer fields
in serialized blocks and transactions), Base58 address encoding/decoding, DNS-backed checkpoint
loading, a work-stealing thread pool, filesystem helpers, performance timers, signal handling,
SFINAE type-trait helpers, pruning-seed arithmetic, and process-level utilities. The library has no
knowledge of blockchain semantics itself; its callers in `cryptonote_basic`, `cryptonote_core`,
`checkpoints`, `serialization`, and `wallet` compose these primitives into consensus-relevant
operations.

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| `varint.h` | `tools::read_varint<bits>` | Decodes a varint from an input iterator range; enforces canonical encoding (returns `EVARINT_REPRESENT=-2` on non-canonical zero-padded input); the caller in `binary_archive.h` flags `good_=false` on error | `varint.h:93` |
| `varint.h` | `tools::write_varint` | Encodes an unsigned integer as a varint to an output iterator | `varint.h:68` |
| `varint.h` | `EVARINT_OVERFLOW`, `EVARINT_REPRESENT` | Error sentinels: `-1` overflow, `-2` non-canonical encoding | `varint.h:59-62` |
| `varint.h` | `tools::get_varint_byte_size` | Computes wire byte length of a varint value | `varint.h:130` |
| `dns_utils.cpp` | `tools::dns_utils::load_txt_records_from_dns` | Fetches TXT records from a list of DNS URLs in parallel, discards DNSSEC-invalid responses, requires majority agreement; used by checkpoint loader | `dns_utils.cpp:478` |
| `dns_utils.cpp` | `tools::DNSResolver::get_record` | Wraps libunbound blocking resolution; sets `dnssec_available` and `dnssec_valid` flags | `dns_utils.cpp:298` |
| `dns_utils.cpp` | `tools::DNSResolver::DNSResolver` | Constructor: probes `updates.moneropulse.org`, falls back to hardcoded public DNS resolvers if DNSSEC probe fails | `dns_utils.cpp:227` |
| `base58.cpp` | `tools::base58::decode_addr` | Decodes a Base58-encoded Monero address into `(tag, data)`; called by address parsing in `cryptonote_basic_impl.cpp` | `base58.h:44` |
| `base58.cpp` | `tools::base58::encode_addr` | Encodes `(tag, data)` to a Base58 Monero address string | `base58.h:43` |
| `threadpool.cpp` | `tools::threadpool::submit` | Posts a task to the work-stealing pool; `waiter` object lets caller block until tasks complete | `threadpool.h:79` |
| `pruning.cpp` | `tools::has_unpruned_block` | Decides whether a block at a given height is held by this node given its pruning seed | `pruning.h:45` |
| `pruning.cpp` | `tools::get_pruning_seed` | Maps block height + blockchain height + stripe count to a pruning seed | `pruning.h:47` |
| `util.cpp` | `tools::sha256sum` | SHA-256 digest of buffer or file; used for update-binary integrity | `util.h:249` |
| `util.cpp` | `tools::cumulative_block_sync_weight` | Computes weight for sync scheduling | `util.h:284` |
| `perf_timer.h` | `tools::LoggingPerformanceTimer` | RAII scoped performance counter; `PERF_TIMER(name)` macro | `perf_timer.h:66` |
| `sfinae_helpers.h` | `sfinae::is_not_container`, `sfinae::is_vector_like`, `sfinae::is_map_like` | SFINAE traits for serialization template dispatch | `sfinae_helpers.h:47-148` |

## 3. Public surface / entry points

The library exposes no RPC handlers or CLI commands of its own. Its public surface is entirely
header/library API:

- **`varint.h`**: `tools::read_varint`, `tools::write_varint`, `tools::get_varint_data`, `tools::get_varint_byte_size` — included by `src/serialization/binary_archive.h:44` and directly by `cryptonote_format_utils.cpp`, `blockchain.cpp`, `base58.cpp`, `crypto.cpp`, `wallet2.cpp`, `ringdb.cpp`.
- **`dns_utils.h`**: `tools::DNSResolver`, `tools::dns_utils::load_txt_records_from_dns`, `tools::dns_utils::addresses_from_url`, `tools::dns_utils::get_account_address_as_str_from_url`, `tools::dns_utils::parse_dns_public` — singleton accessed from `checkpoints/checkpoints.cpp`, `net/resolve.cpp`, `simplewallet/simplewallet.cpp`, `wallet/wallet2.cpp`, `common/updates.cpp`.
- **`base58.h`**: `encode`, `decode`, `encode_addr`, `decode_addr` — used by `cryptonote_basic/cryptonote_basic_impl.cpp:200`, `wallet/wallet2.cpp`, `multisig/multisig_kex_msg.cpp`.
- **`threadpool.h`**: `tools::threadpool::getInstanceForCompute()`, `getInstanceForIO()`, `submit()`, `waiter` — used across cryptonote_core, dns_utils.cpp, and wallet internals.
- **`pruning.h`**: `has_unpruned_block`, `get_pruning_stripe`, `get_pruning_seed`, `get_next_unpruned_block_height` — used by blockchain_db and p2p sync logic.
- **`util.h`**: `tools::sha256sum`, `tools::get_default_data_dir`, `tools::private_file`, `tools::signal_handler`, `tools::cumulative_block_sync_weight`.
- **`perf_timer.h`**, **`sfinae_helpers.h`**, **`command_line.h`**: internal/header-only utility consumed throughout.

## 4. Inbound relations

| Caller component | Symbol used | Caller file:line |
|---|---|---|
| `serialization` | `tools::read_varint`, `tools::write_varint` | `serialization/binary_archive.h:44,150,221` |
| `cryptonote_basic` | `tools::read_varint` (tx version decode) | `cryptonote_basic/cryptonote_format_utils.cpp:256` |
| `cryptonote_basic` | `tools::base58::decode_addr` | `cryptonote_basic/cryptonote_basic_impl.cpp:200` |
| `cryptonote_core` | `tools::read_varint` (block blob version) | `cryptonote_core/blockchain.cpp:2653` |
| `checkpoints` | `tools::dns_utils::load_txt_records_from_dns` | `checkpoints/checkpoints.cpp:336` |
| `checkpoints` | `tools::threadpool` (via dns_utils) | `common/dns_utils.cpp:491` |
| `wallet` | `tools::read_varint`, `tools::base58`, `tools::threadpool` | `wallet/wallet2.cpp` (multiple) |
| `net` | `tools::DNSResolver` | `net/resolve.cpp` |
| `simplewallet` | `tools::dns_utils`, `tools::base58` | `simplewallet/simplewallet.cpp:59,61` |
| `updates` | `tools::dns_utils::load_txt_records_from_dns` | `common/updates.cpp` |
| `blockchain_utilities` | `tools::read_varint` | `blockchain_utilities/blockchain_blackball.cpp` |

## 5. Outbound relations

From `CMakeLists.txt:66-78`:

```
target_link_libraries(common
  PUBLIC
    cncrypto          # src/crypto/ — used by dns_utils.cpp (crypto::rand_idx)
    unbound           # libunbound — DNSSEC resolver backend
    ${Boost_DATE_TIME_LIBRARY}
    ${Boost_FILESYSTEM_LIBRARY}
    ${Boost_SYSTEM_LIBRARY}
    ${Boost_THREAD_LIBRARY}
    ${Boost_REGEX_LIBRARY}
  PRIVATE
    ${OPENSSL_LIBRARIES}  # sha256sum in util.cpp
```

Headers directly included by common sources:

- `crypto/hash.h` — `util.h:49`
- `cryptonote_config.h` — `util.h:50`
- `misc_language.h`, `include_base_utils.h` — `dns_utils.cpp:32,37`
- `unbound.h` — `dns_utils.cpp:33` (libunbound C API)

## 6. Key data structures

| Type | Owner file | Role |
|---|---|---|
| `tools::DNSResolverData` (opaque struct, `ub_ctx*`) | `dns_utils.cpp:201` | Wraps libunbound context; holds resolver state and DNSSEC anchors |
| `tools::DNSResolver` (singleton) | `dns_utils.h:55` | Public DNS abstraction; one global instance protected by `instance_lock` mutex |
| `tools::threadpool` | `threadpool.h:43` | Global work-stealing pool; `entry` struct holds `{waiter*, f, leaf}` |
| `tools::private_file` | `util.h:73` | RAII file handle restricted to process owner; used for wallet/key files |
| `tools::PerformanceTimer` / `LoggingPerformanceTimer` | `perf_timer.h:48,66` | Tick-based scoped timers |
| `sfinae::is_not_container<T>`, `is_vector_like<T>`, `is_map_like<T>` | `sfinae_helpers.h:47-148` | Compile-time type traits driving serialization template dispatch |

No consensus-protocol structs (transactions, blocks, key images) are defined here. The library
operates on primitive types and provides utilities consumed by layers that own those structs.

## 7. Consensus reachability

`src/common/` is **not directly consensus-reachable** — it contains no block/transaction
accept-or-reject logic. Two indirect paths exist:

**Path 1 — varint canonical encoding (via serialization)**:
`[P2P wire blob]` → `binary_archive.h::BinaryInputStreamArchive::serialize_uvarint` (calls `tools::read_varint`, `binary_archive.h:150`) → `serialization/` deserialization macros → `cryptonote_basic/` transaction/block struct population → `cryptonote_core/blockchain.cpp` validation.
A malformed varint (overflow or non-canonical) sets `good_=false` in the archive (`binary_archive.h:150`), which causes the deserialization to fail and the block/tx to be rejected. The enforcement is in this library.

**Path 2 — DNS checkpoint injection (via checkpoints)**:
`[DNS TXT record from moneropulse.{se,org,net,co}]` → `tools::dns_utils::load_txt_records_from_dns` (`dns_utils.cpp:478`) → `checkpoints::load_checkpoints_from_dns` (`checkpoints/checkpoints.cpp:336`) → `checkpoints::add_checkpoint` → affects `checkpoints::is_alternative_block_allowed`, which can gate chain acceptance.

These paths are indirect: this library enforces a sub-decision (canonical varint, DNS record
filtering) consumed by another layer that makes the final block/tx decision.

## 8. Trust boundaries & untrusted inputs

| Input source | Entry point | file:line |
|---|---|---|
| P2P wire bytes (deserialized fields) | `tools::read_varint` — called by `BinaryInputStreamArchive::serialize_uvarint` | `serialization/binary_archive.h:150` |
| DNS TXT records (network, potentially attacker-controlled if DNSSEC bypassed) | `tools::DNSResolver::get_record` via libunbound | `dns_utils.cpp:314` |
| DNS TXT records (checkpoint content parsed after majority-vote) | `tools::dns_utils::load_txt_records_from_dns` | `dns_utils.cpp:478` |
| Environment variable `DNS_PUBLIC` | `DNSResolver::DNSResolver()` via `getenv("DNS_PUBLIC")` then `parse_dns_public` | `dns_utils.cpp:231` |
| RPC/wallet input (address string) | `tools::base58::decode_addr` | `cryptonote_basic/cryptonote_basic_impl.cpp:200` |
| Wallet file bytes (varint fields in ringdb, wallet cache) | `tools::read_varint` | `wallet/ringdb.cpp`, `wallet/wallet2.cpp` |

The DNS input is the widest untrusted network-facing surface in this component. DNSSEC validation
is enforced per-record (records without `dnssec_valid` are discarded at `dns_utils.cpp:511-515`),
and a majority-agreement check over multiple independent resolvers is applied at `dns_utils.cpp:556`.

## 9. Per-bug-class risk

### inflation
**Label: none**
`non_reachability:` This component performs no supply-cap arithmetic, emission calculation, or proof
verification. It has no path by which attacker bytes could cause value to be created without a
matching input; all such decisions live in `ringct/`, `cryptonote_core/`, and `cryptonote_basic/`.

### double_spend
**Label: none**
`non_reachability:` Key-image tracking and spent-output checks are entirely absent from this
library. No data structure or function here participates in the spent-set decision; that logic
resides in `blockchain_db/` and `cryptonote_core/blockchain.cpp`.

### chain_split
**Label: low**

`attacker_input:` DNS TXT record content delivered by a network attacker who can intercept or
spoof DNS responses for `checkpoints.moneropulse.*` — enters at `tools::DNSResolver::get_record`
(`dns_utils.cpp:314`).

`effect:` A forged checkpoint at an incorrect height/hash, if accepted, could cause some nodes to
accept an alternative chain that others reject, producing a chain split — exercised via
`checkpoints::add_checkpoint` called from `checkpoints/checkpoints.cpp:336`.

`enforcing_check:` `load_txt_records_from_dns` discards any record set where DNSSEC validation
failed (`dns_utils.cpp:511-515`) and requires a strict majority (>50%) of configured DNS URLs to
return identical records (`dns_utils.cpp:556`). The built-in DNSSEC root trust anchors are
hardcoded at `dns_utils.cpp:106-113`. An attacker would need to compromise DNSSEC for a majority
of the four independent resolver domains simultaneously.

`boundary_condition:` DNS checkpoint loading is only invoked when `dns=true` in
`checkpoints::load_new_checkpoints`; this is a node-startup configurable option. `n/a` for HF
gate — checkpoints can be loaded at any height.

### consensus_dos
**Label: low**

`attacker_input:` Attacker-supplied wire bytes containing a pathological varint (e.g. a maximally
long valid encoding, or an invalid non-canonical encoding) — enters at `tools::read_varint` reached
via `serialization/binary_archive.h:150` from any P2P-received blob.

`effect:` `read_varint` returns `EVARINT_OVERFLOW` or `EVARINT_REPRESENT` (both negative);
`binary_archive.h:150` evaluates `good_ &= (1 <= return_value)`, setting `good_=false`, which
causes the containing serialization to fail and the blob to be rejected. This is the intended
behavior; the DOS surface is bounded to the cost of iterating the varint bytes (at most
`ceil(bits/7)` iterations — 10 for uint64). No unbounded loop or allocation is triggered.
Severity is low because the enforcing check is present and the work per malformed varint is O(1).

`enforcing_check:` `EVARINT_OVERFLOW` check at `varint.h:104-106`; `EVARINT_REPRESENT` check at
`varint.h:107-109`; caller flag-set at `binary_archive.h:150`.

`boundary_condition:` Reached from any P2P message containing serialized integers; no HF gate. `n/a`.

### theft_keycompromise
**Label: none**
`non_reachability:` No private keys, spend keys, or key derivation material passes through this
library. `private_file` in `util.h` restricts file permissions, reducing (not creating) exposure.
`base58::decode_addr` parses public addresses only; it does not handle private key material.

### privacy_leak
**Label: none**
`non_reachability:` This library does not handle ring signatures, stealth addresses, output
amounts, or any privacy-sensitive derived material. DNS queries for checkpoint or update URLs
could in principle reveal that a node is running Monero, but this is a node-operator metadata
concern below the scope of this bug class as defined (deanonymization of outputs or amounts).

### rpc_wallet_rce_dos
**Label: low**

`attacker_input:` An attacker who can influence DNS TXT record content (or supply a crafted wallet
file containing varint-encoded fields) — enters at `tools::DNSResolver::get_record`
(`dns_utils.cpp:314`) or `tools::read_varint` called from `wallet/ringdb.cpp` / `wallet/wallet2.cpp`.

`effect:` A crafted wallet file with deeply malformed varint fields could cause wallet
deserialization to fail (DOS to wallet session). DNS-delivered content is parsed as
`height:hash` strings in `checkpoints.cpp:349-366`; parsing failures are explicitly skipped with
`continue`, so no crash path from DNS content is evident.

`enforcing_check:` Wallet varint errors propagate via `good_=false` in the binary archive
(`binary_archive.h:150`); the wallet checks archive state after deserialization. DNS record
parsing is guarded by explicit `pos != std::string::npos` and `ss >> height` / `hex_to_pod`
checks (`checkpoints/checkpoints.cpp:351,358,363`).

`boundary_condition:` Wallet file is user-local input; the risk applies to a local attacker who
can substitute a wallet file. Remote DNS-based surface is guarded by DNSSEC majority logic. `n/a` for HF gate.

## 10. Open questions / unverified

1. **`varint_bug_backward_compatibility_` flag**: `binary_archive.h:172` exposes `enable_varint_bug_backward_compatibility()`, enabled in `wallet2.cpp:6634` for old wallet cache files. The interaction between this flag and `read_varint`'s canonical-encoding enforcement (`EVARINT_REPRESENT`) should be traced — specifically whether wallet files written by old code with non-canonical varints are accepted in a path that could affect any consensus-visible data, or only wallet-local data.

2. **DNS majority threshold with small URL lists**: `load_txt_records_from_dns` requires `good_record->second >= dns_urls.size() / 2 + 1` (`dns_utils.cpp:556`). With a list of 4 URLs, this requires 3 of 4 to agree. Behavior with an even split (2 vs 2 with different records) should be confirmed — the current logic takes the highest-count record, which in a tie would be nondeterministic depending on map iteration order.

3. **libunbound trust anchor freshness**: The hardcoded DS records (`dns_utils.cpp:106-113`) include the 2010 ICANN root KSK (key tag 20326) and a second entry (38696). Key tag 38696 was the 2017 KSK rollover key; its presence alongside 20326 should be confirmed as intentional for the current DNSSEC root state.

4. **Caller error handling for `read_varint` negative return**: `blockchain.cpp:2653` calls `tools::read_varint` and stores the return in `int read`. It is not confirmed here whether a negative return is checked or silently treated as a success (only saw the variable assignment, not the subsequent branch). Should be verified in the `blockchain` component page.

5. **`parse_dns_public` sscanf format**: `dns_utils.cpp:579` uses `sscanf(s, "tcp://%u.%u.%u.%u%c", ...)` with `%c` to detect trailing garbage; this correctly rejects strings with trailing chars by expecting exactly 4 matches. Confirm no locale-dependent behavior.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: 1 (single-pass shallow page)
- **Files read**:
  - `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`, `inputs/DISCLOSURE-excerpt.md`
  - `src/common/varint.h`, `src/common/dns_utils.h`, `src/common/dns_utils.cpp`, `src/common/util.h`, `src/common/base58.h`, `src/common/threadpool.h`, `src/common/pruning.h`, `src/common/perf_timer.h`, `src/common/sfinae_helpers.h`, `src/common/command_line.h` (header portion), `src/common/CMakeLists.txt`
  - `src/serialization/binary_archive.h` (lines 44, 98–178, 238 — varint integration)
  - `src/cryptonote_basic/cryptonote_format_utils.cpp` (lines 250–265 — varint read context)
  - `src/checkpoints/checkpoints.cpp` (lines 320–370 — DNS checkpoint loading)
  - Grep outputs: callers of `read_varint`/`write_varint`, `load_txt_records_from_dns`, `base58`, `util.h`, `varint_bug_backward_compatibility_`
- **Attestation**: This page was derived exclusively from source code and in-tree comments at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. The author did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
