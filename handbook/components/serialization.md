---
component: serialization
path: src/serialization/
owned_paths: ["src/serialization/**"]
depth: deep
consensus_critical: true
key_symbols:
  - "binary_archive.h::binary_archive<false>::serialize_uvarint"
  - "binary_archive.h::binary_archive<false>::serialize_blob"
  - "binary_archive.h::binary_archive<false>::serialize_uint"
  - "serialization.h::do_serialize"
  - "serialization.h::serialize"
  - "container.h::do_serialize_container"
  - "string.h::do_serialize"
  - "variant.h::variant_reader::read"
  - "crypto.h::do_serialize"
  - "binary_utils.h::parse_binary"
  - "json_object.cpp::fromJsonValue(cryptonote::transaction&)"
  - "json_object.cpp::fromJsonValue(cryptonote::block&)"
  - "json_object.cpp::read_hex"
risk:
  inflation:           {sev: low,  like: rare,   conf: med}
  double_spend:        {sev: low,  like: rare,   conf: med}
  chain_split:         {sev: med,  like: poss,   conf: med}
  consensus_dos:       {sev: med,  like: poss,   conf: med}
  theft_keycompromise: {sev: none, like: rare,   conf: med}
  privacy_leak:        {sev: low,  like: rare,   conf: low}
  rpc_wallet_rce_dos:  {sev: med,  like: poss,   conf: med}
---

# Component: serialization

## 1. Purpose
This component is the portable binary (de)serialization layer that turns raw wire bytes into in-memory tx/block/ringct structs and back. It defines a macro DSL (`BEGIN_SERIALIZE_OBJECT`, `FIELD`, `VARINT_FIELD`, …) plus archive backends; the read-archive is the primary trust boundary where attacker-controlled blob bytes are first decoded (`serialization.h:31-40`, `binary_archive.h:31-33`). The header comment frankly notes the DSL is built from "dirty macro hacks" (`serialization.h:36-40`). It also contains a separate JSON/rapidjson codec (`json_object.h/.cpp`) used by the ZMQ RPC layer to convert JSON ⇄ tx/block/ringct.

## 2. Key files & symbols
| file | symbol | role | path:line |
|---|---|---|---|
| serialization.h | `do_serialize` (overload set) | top-level type dispatch (blob/int/member/bool/object) | serialization.h:73-106 |
| serialization.h | `serialize` / `serialize_noeof` | public entry; runs `do_serialize` + stream-state check | serialization.h:361-377 |
| serialization.h | `check_stream_state` / `do_check_stream_state` | post-parse EOF/good check | serialization.h:320-355 |
| serialization.h | `FIELD`, `VARINT_FIELD`, `MAGIC_FIELD`, `VERSION_FIELD` | DSL field macros | serialization.h:225-294 |
| binary_archive.h | `binary_archive<false>` | read archive over `epee::span<const uint8_t>` | binary_archive.h:94-179 |
| binary_archive.h | `serialize_uint` | fixed-width LE int read, bounds-checked | binary_archive.h:118-130 |
| binary_archive.h | `serialize_blob` | raw byte read into buffer | binary_archive.h:132-137 |
| binary_archive.h | `serialize_uvarint` | varint read via `tools::read_varint` | binary_archive.h:145-153 |
| binary_archive.h | `read_variant_tag` | reads 1-byte variant discriminator | binary_archive.h:167-169 |
| container.h | `do_serialize_container` (read) | length-prefixed STL container read | container.h:115-144 |
| container.h | `do_reserve` | bounded `reserve()` from count + remaining bytes | container.h:82-102 |
| string.h | `do_serialize` (read) | varint-length-prefixed `std::string` read | string.h:35-51 |
| variant.h | `variant_reader::read` | tag-dispatched boost::variant read | variant.h:63-118 |
| crypto.h | `do_serialize(vector<crypto::signature>&)` | bulk fixed-size signature read | crypto.h:42-62 |
| crypto.h | `BLOB_SERIALIZER(...)` | marks crypto PODs as blob types | crypto.h:80-88 |
| pair.h | `do_serialize(pair&)` (read) | 2-element array read, count==2 enforced | pair.h:68-90 |
| tuple.h | `do_serialize_tuple_nth` | fixed-arity tuple read | tuple.h:55-94 |
| difficulty_type.h | `do_serialize` (read) | 128-bit difficulty as hi/lo varints | difficulty_type.h:34-48 |
| binary_utils.h | `parse_binary` / `dump_binary` | blob ⇄ object convenience wrappers | binary_utils.h:40-57 |
| json_object.cpp | `read_hex` | hex string → fixed POD bytes | json_object.cpp:119-130 |
| json_object.cpp | `fromJsonValue(transaction&)` | JSON → `cryptonote::transaction` | json_object.cpp:285-308 |
| json_object.cpp | `fromJsonValue(block&)` | JSON → `cryptonote::block` | json_object.cpp:326-340 |
| json_object.cpp | `fromJsonValue(rctSig&)` | JSON → ringct signature | json_object.cpp:1155-1196 |

## 3. Public surface / entry points
- **Templated DSL API (headers only):** `serialization::serialize(ar, v)` / `serialize_noeof` (serialization.h:361-377), `parse_binary(blob, v)` / `dump_binary(v, blob)` (binary_utils.h:40-57). These are instantiated by *consumers* (cryptonote_basic, ringct) over their own `member_do_serialize` methods; this component owns the machinery, not the per-tx field lists.
- **Read archive constructor** `binary_archive<false>(epee::span<const std::uint8_t>)` (binary_archive.h:97-99) — the object an attacker's bytes are wrapped in.
- **JSON codec free functions** `cryptonote::json::toJsonValue` / `fromJsonValue` overloads for tx/block/txin/txout/rctSig/etc. (declared json_object.h:198-324, defined json_object.cpp). Consumed by the ZMQ RPC binding (`rpc/message.cpp`, `rpc/daemon_messages.cpp`, `rpc/zmq_pub.cpp` include json_object.h).
- The component builds as the `serialization` static lib (CMakeLists.txt:38-41); only `json_object.cpp` is compiled (CMakeLists.txt:29-30); everything else is header-only template/macro code.

## 4. Inbound relations
- **cryptonote_basic → DSL:** `cryptonote_basic/cryptonote_basic.h` and `subaddress_index.h` include `serialization/*` and define `BEGIN_SERIALIZE_OBJECT` bodies for tx/block (`cryptonote_basic/cryptonote_basic.h` uses the macros). The blob entry point is `t_serializable_object_from_blob` which constructs `binary_archive<false>{epee::strspan<std::uint8_t>(b_blob)}` over untrusted bytes (`cryptonote_basic/cryptonote_format_utils.h:157-159`) — this is how serialization becomes consensus-reachable.
- **ringct → DSL:** `ringct/rctTypes.h` includes serialization headers and supplies `member_do_serialize` for `rctSig`/`Bulletproof`/`clsag` etc.
- **tx_extra parsing → read archive:** `cryptonote_basic/tx_extra.h:147` builds `binary_archive<false>` directly over an extra-field byte span.
- **RPC (ZMQ) → JSON codec:** `rpc/message.cpp`, `rpc/daemon_messages.cpp`, `rpc/zmq_pub.cpp` include `serialization/json_object.h` and call `fromJsonValue(...)` to decode request bodies.
- **Wallet/tools → parse_binary / binary_utils:** `wallet/wallet2.cpp`, `wallet/message_store.cpp`, `cryptonote_basic/cryptonote_basic_impl.cpp`, `blockchain_utilities/*` include `serialization/binary_utils.h`.
(Per-caller `file:line` for the consumer logic belongs to those components' pages; cited here are the include/boundary sites.)

## 5. Outbound relations
- **CMake `target_link_libraries(serialization LINK_PRIVATE …)`:** `cryptonote_basic`, `cryptonote_core`, `cryptonote_protocol`, `epee`, Boost regex/system/thread (CMakeLists.txt:42-51); `add_dependencies(serialization version)` (CMakeLists.txt:52-53). (The cryptonote_* links exist because `json_object.cpp` references those structs.)
- **Includes:** `common/varint.h` (varint read/write — the canonical-encoding check lives here, binary_archive.h:44), `common/va_args.h` (serialization.h:53), `span.h` / `boost/endian` (binary_archive.h:41,45), `crypto/{chacha,crypto,hash}.h` (crypto.h:37-39), `cryptonote_basic/difficulty.h` (difficulty_type.h:31).
- **json_object.h includes:** `rapidjson/document.h`, `byte_stream.h`, `cryptonote_basic/cryptonote_basic.h`, `rpc/message_data_structs.h`, `cryptonote_protocol/cryptonote_protocol_defs.h`, `hex.h` (json_object.h:31-43).

## 6. Key data structures
- **`binary_archive<false>`** (binary_archive.h:94-179): holds `epee::span<const std::uint8_t> bytes_` cursor, `begin_`, `good_` sticky-failure flag, and `varint_bug_backward_compatibility_`. `remaining_bytes()` returns 0 once `good_` is false (binary_archive.h:171) — used as the bound for container sanity checks.
- **Cursor semantics:** `serialize_uint` does `bytes_.remove_prefix(sizeof(T))` and ANDs `good_` with `actual==sizeof(T)`, zero-filling on short read (binary_archive.h:121-130). `serialize_blob` copies only `actual` bytes (clamped) and ANDs `good_` (binary_archive.h:132-137). `serialize_uvarint` advances the cursor and requires `1 <= read_varint(...)` (binary_archive.h:145-153).
- **Container wire format:** varint count, then elements; `do_serialize_container` clears `v`, requires `remaining_bytes() >= cnt` as a "very basic sanity check" before allocating, then `do_reserve` (container.h:115-144).
- **Variant wire format:** 1-byte tag (`variant_tag_type = uint8_t`, binary_archive.h:68) then payload; unknown tag → `set_fail()` (variant.h:91-101).
- **crypto PODs** (`hash`, `public_key`, `key_image`, `signature`, `secret_key`, `view_tag`) are `BLOB_SERIALIZER`-marked fixed-size byte blobs (crypto.h:80-88); they are read by raw `serialize_blob` with no structural validation (no curve/canonicality check is this component's job).
- **`varint_bug_backward_compatibility_`** (binary_archive.h:172-178; container.h:65, pair.h:60): a documented quirk preserving an older non-varint container encoding for specific types when explicitly enabled.

## 7. Consensus reachability
Reachable. Shortest path: untrusted tx/block blob (P2P/RPC) → consumer calls `t_serializable_object_from_blob` → constructs `binary_archive<false>{strspan(blob)}` (cryptonote_basic/cryptonote_format_utils.h:157-159) → `serialization::serialize` (serialization.h:361-366) → `do_serialize`/`member_do_serialize` walk drives this component's `serialize_uint/uvarint/blob`, `do_serialize_container`, `variant_reader::read`. The decoded struct then feeds tx/block validation. This component does NOT make the accept/reject decision — it produces the struct that validation (cryptonote_core, ringct, blockchain) then checks — but a decode that (a) succeeds where it should fail, (b) produces a struct different from what another implementation/version would produce, or (c) wedges/exhausts resources, can drive chain-split/DoS. Pure value/supply checks (amounts, key-image dedup, range proofs) live downstream, which is why inflation/double_spend are capped low here.

## 8. Trust boundaries & untrusted inputs
- **Binary blob → read archive:** attacker bytes enter at `binary_archive<false>` ctor over a span (binary_archive.h:97-99); concrete consensus boundary at cryptonote_basic/cryptonote_format_utils.h:157-159 and tx_extra.h:147.
- **Length-prefixed counts:** container count (container.h:118-128) and string length (string.h:38-44) are attacker-controlled varints; both gate allocation on `remaining_bytes()`.
- **Variant discriminator:** 1 attacker byte selects the decoded subtype (variant.h:106-114; read_variant_tag binary_archive.h:167-169).
- **Varint bytes:** `serialize_uvarint` → `tools::read_varint` (binary_archive.h:145-153); canonical/overflow enforcement is in `common/varint.h:103-118`.
- **JSON/RPC body:** `fromJsonValue(...)` family decodes rapidjson values from RPC request strings (json_object.cpp), e.g. tx at json_object.cpp:285-308; hex fields via `read_hex` (json_object.cpp:119-130).

## 9. Per-bug-class risk

### inflation — sev: low, like: rare, conf: med
This layer decodes bytes into structs; it does not sum amounts, verify commitments, or enforce emission. No code path here mints value.
- `attacker_input:` tx blob → `binary_archive<false>` (binary_archive.h:97-99) carrying amounts/outPk into the struct.
- `effect:` `none found` — no supply-affecting arithmetic or commitment logic exists in this component; amount fields are merely copied into the struct (e.g. varint reads, binary_archive.h:145-153). Supply enforcement is downstream (ringct/blockchain).
- `enforcing_check:` post-decode `check_stream_state` requires no-trailing-bytes for the top object (serialization.h:351-355,361-366); container/string bounds (container.h:125-128, string.h:40-44). Value correctness is enforced outside this component.
- `boundary_condition:` n/a (no HF/auth gate inside this component; reachable on every decode).

### double_spend — sev: low, like: rare, conf: med
Key images are decoded as opaque fixed-size blobs (`crypto::key_image` via BLOB_SERIALIZER, crypto.h:86); spent-tracking/dedup is not performed here.
- `attacker_input:` `txin_to_key.k_image` bytes via `serialize_blob` (binary_archive.h:132-137; field driven by consumer DSL).
- `effect:` `none found` — no key-image set membership or uniqueness check in this component.
- `enforcing_check:` `none found` here; double-spend prevention is in cryptonote_core/blockchain (out of component). This component only guarantees the 32 bytes are copied or the stream fails.
- `boundary_condition:` n/a.

### chain_split — sev: med, like: poss, conf: med
A decoder that accepts an ambiguous/non-canonical encoding, or that decodes the same bytes differently than another node/version, can split consensus. Concrete surfaces: the documented `varint_bug_backward_compatibility_` divergent encoding (binary_archive.h:172-178; container.h:63-69; pair.h:58-64), and the dependence on `read_varint` canonicality.
- `attacker_input:` non-canonical varint bytes feeding `serialize_uvarint` (binary_archive.h:145-153); or a container element type that triggers the backward-compat branch (container.h:65).
- `effect:` two nodes could derive different structs / accept-reject outcomes from one blob, splitting the chain (the divergent branch is selected purely by the `varint_bug_backward_compatibility_enabled()` flag, container.h:65-69, pair.h:60-63).
- `enforcing_check:` `read_varint` rejects overflow (`EVARINT_OVERFLOW`) and non-canonical leading-zero continuation (`EVARINT_REPRESENT`) by returning negative, which fails the `1 <= read` guard and sets `good_=false` (common/varint.h:103-118; binary_archive.h:150). The backward-compat flag defaults false (binary_archive.h:98) and the write archive forces it off (binary_archive.h:238), bounding divergence to explicit opt-in callers.
- `boundary_condition:` divergence gated on the caller enabling `enable_varint_bug_backward_compatibility()` (binary_archive.h:172); not enabled by default at construction (binary_archive.h:98).

### consensus_dos — sev: med, like: poss, conf: med
Length-prefixed counts and recursive variant/container decoding are classic allocation/CPU amplification vectors for a parser of untrusted blobs.
- `attacker_input:` oversized container/string varint length (container.h:118, string.h:38) or deeply nested variant/container bytes (variant.h:106-114).
- `effect:` excessive `reserve`/allocation or loop iteration during decode could stall/OOM validation (the per-element loop runs `cnt` times, container.h:132-141; string allocates `size` bytes, string.h:46-49).
- `enforcing_check:` container requires `remaining_bytes() < cnt → set_fail` before allocating (container.h:125-128); string requires `remaining_bytes() < size → set_fail` (string.h:40-44); `do_reserve` caps the up-front reservation by `min(N, remaining_bytes()*max_compression_ratio/sizeof(T))` (container.h:82-102); `crypto.h` vector-of-signature read checks `remaining_bytes() < cnt*sizeof(signature)` (crypto.h:49-52). These bound a single allocation to the input size, but element-count loops and nested structures still scale with attacker length; no global depth/total-size limit is in this component (depth limits, if any, are the consumer's/epee's responsibility).
- `boundary_condition:` n/a (every decode path); upstream blob-size limits live in P2P/RPC layers, not here.

### theft_keycompromise — sev: none
- `non_reachability:` this component moves opaque key bytes in/out of structs and performs no signing, key derivation, or key comparison; `secret_key` is only ever blob-copied (crypto.h:84). No path here can spend another party's output or leak/weaken a key beyond what its byte contents already are. Key handling/crypto correctness is the crypto/ringct components' responsibility.

### privacy_leak — sev: low, like: rare, conf: low
- `attacker_input:` `n/a` for a remote-attacker deanonymization via this codec's read path specifically.
- `effect:` `none found` — the component encodes whatever fields the consumer hands it; the `toJson`/`dump_binary` write paths serialize exactly the in-memory struct (json_object.cpp; binary_utils.h:49-57). It introduces no new linkage; any privacy exposure depends on what callers choose to serialize and expose, not on logic here. Labeled low (not none) only because it is the encode path for RPC responses that may carry sensitive fields, which is a caller decision.
- `enforcing_check:` `n/a` (no privacy filter is this layer's job).
- `boundary_condition:` n/a.

### rpc_wallet_rce_dos — sev: med, like: poss, conf: med
The `json_object` codec parses untrusted RPC (ZMQ) bodies into tx/block/ringct structs, including hex→fixed-buffer copies and unbounded vector/map builds.
- `attacker_input:` RPC JSON body decoded by `fromJsonValue(transaction&)` / `fromJsonValue(block&)` / `fromJsonValue(rctSig&)` (json_object.cpp:285,326,1155); hex via `read_hex` (json_object.cpp:119-130); generic vector/map readers loop over `val.Size()`/members (json_object.h:393-412, 345-365).
- `effect:` malformed input throws typed `JSON_ERROR` exceptions (`MISSING_KEY`/`WRONG_TYPE`/`BAD_INPUT`, json_object.h:83-113) that must be caught by the RPC dispatcher; a very large JSON array drives `vec.reserve(val.Size())` and a per-element loop (json_object.h:406-411) — allocation/CPU amplification if the RPC layer does not bound body size.
- `enforcing_check:` `read_hex` validates exact-length hex into a fixed `dest` span via `epee::from_hex::to_buffer` and throws `BAD_INPUT` on mismatch (json_object.cpp:126-129); `fromJsonValue(vector<uint8_t>)` requires even hex length (json_object.cpp:165-169); type guards (`IsObject`/`IsArray`/`IsString`/`IsUint64`) throw `WRONG_TYPE` (e.g. json_object.cpp:121-123, 287-290, 400-403). No size cap on JSON arrays is enforced *here*; that bound is the RPC server's.
- `boundary_condition:` reachable on the ZMQ/JSON-RPC surface (`rpc/message.cpp`, `rpc/daemon_messages.cpp` include json_object.h); subject to whatever auth/restriction the RPC server applies (out of this component).

## 10. Open questions / unverified
- Whether any *consensus-reachable* default-path caller ever invokes `enable_varint_bug_backward_compatibility()` (binary_archive.h:172) — the divergence severity for chain_split depends entirely on that. Resolved only by tracing callers (cross-walk to cryptonote_basic / ringct / wallet pages).
- Whether the absence of a global recursion-depth / total-allocation cap in `do_serialize_container` + `variant_reader` is fully compensated by an upstream P2P/RPC blob-size limit, or leaves a residual nested-structure DoS. Needs the P2P/epee and RPC component pages.
- Exact set of types that exercise the `previously_varint == false` backward-compat branch (container.h:63-69, pair.h:58-64) and whether any are consensus-serialized.
- Whether the ZMQ JSON-RPC dispatcher catches all `JSON_ERROR` subclasses (json_object.h:68-113) so a malformed body cannot escape as an uncaught exception → process abort. Needs the rpc component page.
- For `fromJsonValue(rctSig&)` (json_object.cpp:1155-1196): which downstream validator re-checks structural consistency (counts of bulletproofs/MGs/CLSAGs vs. inputs/outputs) decoded permissively here — i.e. confirm this decoder cannot smuggle a structurally invalid rctSig past validation.

## 11. Provenance
- **Model:** Claude Opus 4.8 (1M context).
- **Passes:** one structured pass over the entire `src/serialization/` tree (all 16 files read in full or in the relevant region) plus boundary-confirmation greps into consumer files (`cryptonote_basic/cryptonote_format_utils.h`, `tx_extra.h`, `common/varint.h`, RPC include sites) to establish reachability — consumer logic itself is left to those components' pages.
- **Files read (this component):** binary_archive.h, binary_utils.h, CMakeLists.txt, container.h, containers.h, crypto.h, debug_archive.h, difficulty_type.h, json_archive.h, json_object.h, json_object.cpp (regions), pair.h, serialization.h, string.h, tuple.h, variant.h. **Cross-boundary (read-only, for reachability citations):** cryptonote_basic/cryptonote_format_utils.h, cryptonote_basic/tx_extra.h, common/varint.h, and grep-level confirmation of RPC/consumer include sites.
- **Pin:** 101e607139dd26e1b58006ac1d4b9c86b8c7c418.
- **Attestation:** Derived solely from source code and in-tree comments at the pin. I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). This is a coverage MAP from source, not a proof of correctness.
