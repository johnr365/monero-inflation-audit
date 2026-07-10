# Deep symbol annex — `serialization` (read/parse path)

> SECOND, cross-checking pass. Coverage MAP from source + in-tree comments only at pin
> `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. Not a correctness proof. Paths cited from
> `src/`. This component produces the in-memory tx/block/ringct struct that downstream
> consensus code validates; **it makes NO accept/reject decision itself** — see call-chain note.

## A. Call-chain table — untrusted wire bytes → produced struct

The read path's job is to turn an attacker-controlled byte span into a populated C++
struct (or fail the stream). Each hop below is in the read direction (`binary_archive<false>`).
The terminal column is the *struct produced*, not a verdict — the verdict happens later, in
cryptonote_core / ringct / blockchain, outside this component.

| # | caller (file:line) | callee (file:line) | what crosses | bound/observable on this hop |
|---|---|---|---|---|
| 1 | consumer: `cryptonote_basic/cryptonote_format_utils.h:157-159` `t_serializable_object_from_blob` | `binary_archive<false>` ctor `serialization/binary_archive.h:97-99` | raw blob → `epee::span<const uint8_t>` cursor, `good_=true` | none yet; wraps attacker bytes |
| 1b | consumer: `cryptonote_basic/tx_extra.h:147` (tx_extra sub-field) | `binary_archive<false>` ctor `binary_archive.h:97-99` | extra-field byte span → cursor | none yet |
| 1c | consumer: `binary_utils.h:43` `parse_binary` | `binary_archive<false>` ctor `binary_archive.h:97-99` | blob string → cursor | none yet |
| 2 | `serialization::serialize` `serialization.h:361-366` | `do_serialize(ar, v)` `serialization.h:73-106` | dispatch on type trait (blob / int / `member_do_serialize` / object) | returns `r && check_stream_state` |
| 3 | `do_serialize` object overload `serialization.h:98-106` / `member_do_serialize` (consumer DSL, `BEGIN_SERIALIZE_OBJECT` `serialization.h:175-184`) | per-field `FIELD`/`VARINT_FIELD`/`FIELDS` `serialization.h:214-256` | drives field-by-field reads; early-out on `!ar.good()` | each field guards `if(!r||!ar.good()) return false` |
| 4a | field → integer `do_serialize` `serialization.h:81-86` | `serialize_uint` `binary_archive.h:118-130` | fixed-width LE int | `good_ &= (actual==sizeof(T))`; zero-fill on short read |
| 4b | field → blob `do_serialize` `serialization.h:73-80` (and `bool` `:92-97`) | `serialize_blob` `binary_archive.h:132-137` | `sizeof(v)` raw bytes (crypto PODs, etc.) | `good_ &= (len==actual)`; copies only `actual` bytes |
| 4c | `VARINT_FIELD` / `serialize_varint` `serialization.h:251-256` | `serialize_uvarint` `binary_archive.h:145-153` → `tools::read_varint` `common/varint.h:92-119` | LE base-128 varint | `good_ &= (1 <= read_varint(...))`; canonical/overflow enforced in varint.h:104-109 |
| 4d | field → STL container `do_serialize` `containers.h:58-63` | `do_serialize_container` `container.h:115-144` | varint count, then `cnt` elements | `remaining_bytes() < cnt → set_fail` (`:125-128`); `do_reserve` cap (`:130`,`:82-102`) |
| 4e | field → `std::string` `do_serialize` `string.h:35-51` | `serialize_uvarint` + `serialize_blob` | varint length, then `size` bytes | `remaining_bytes() < size → set_fail` (`string.h:40-44`) |
| 4f | field → `boost::variant` `do_serialize` `variant.h:103-118` | `read_variant_tag` `binary_archive.h:167-169` + `variant_reader::read` `variant.h:71-101` | 1-byte tag, then selected subtype payload | unknown tag → terminal `variant_reader` `set_fail` (`variant.h:96-100`) |
| 4g | field → `std::pair` `do_serialize` `pair.h:68-90` | `begin_array` + element reads | count (must be 2), then 2 elements | `cnt != 2 → return false` (`pair.h:75-76`) |
| 4h | field → `vector<crypto::signature>` `do_serialize` `crypto.h:42-62` | `serialize_blob` ×`cnt` | `cnt*sizeof(signature)` bytes | `remaining_bytes() < cnt*sizeof(signature) → set_fail` (`crypto.h:49-52`) |
| 5 | `serialize` epilogue `serialization.h:364-365` | `check_stream_state(ar,false)` `serialization.h:351-355` → `do_check_stream_state` `:336-344` | post-parse: require `good_` **and** (for read) `eof()` i.e. no trailing bytes | returns false if stream bad or bytes remain |
| 6 | **(out of component)** consumer receives populated struct | cryptonote_core / ringct / blockchain validators | tx/block/rctSig struct | **the accept/reject decision lives here, NOT in this component** |

**Explicit note (no decision here):** every symbol above only sets `good_`/throws or
populates a field. The lone "rejections" this component performs are *structural* (short
read, count > remaining bytes, bad varint, wrong pair arity, unknown variant tag, trailing
bytes). Semantic validity — amounts summing, key-image uniqueness, range-proof soundness,
emission — is never evaluated here (no arithmetic over decoded amounts exists in the tree).
That is why hop 6 is drawn outside the component and why inflation/double_spend are capped
low on the breadth page.

### JSON / ZMQ side-channel (separate entry, same "no decision" property)

| # | caller | callee (file:line) | what crosses | bound |
|---|---|---|---|---|
| J1 | RPC/ZMQ binding (`rpc/message.cpp`, `rpc/daemon_messages.cpp` include `json_object.h`) | `fromJsonValue(...,transaction&)` `json_object.cpp:285-308` / `block&` `:326-340` / `rctSig&` `:1155-1196` | rapidjson value → struct | throws `JSON_ERROR` subclasses on malformed input |
| J2 | the above | `read_hex` `json_object.cpp:119-130`; hex-vector `:158-170` | hex string → fixed/var byte buffer | exact-length `from_hex::to_buffer` else `BAD_INPUT`; even-length check `:166` |
| J3 | the above | generic vector reader `json_object.h:393-412`; map reader `:345-365` | JSON array/object → `vector`/map | `reserve(val.Size())` + per-element loop; **no array-size cap here** |

## B. Per-symbol risk rows (consensus-relevant parse symbols)

Each row states, in my own words, the property the symbol enforces or assumes, the attacker
lever, and the residual concern. Citations are to source at the pin.

| symbol (file:line) | property enforced / assumed (my words) | attacker lever | residual concern |
|---|---|---|---|
| **container count bound** — `do_serialize_container` `container.h:118-128` | Before allocating, the declared element count `cnt` must not exceed `remaining_bytes()` (each element costs ≥1 byte on the wire, so a larger count is impossible). On failure → `set_fail`, no allocation. | the varint `cnt` from `begin_array` | The check bounds *count* by remaining bytes, but the per-element loop (`:132-141`) still runs `cnt` times and each element may itself decode nested containers/variants; there is no global recursion-depth or aggregate-allocation cap in this component (upstream blob-size limit assumed). |
| **`do_reserve` cap** — `container.h:82-102` | Up-front `reserve()` is clamped to `min(cnt, remaining_bytes * max_compression_ratio / sizeof(T))`, so a single reservation can't exceed what the input could plausibly expand to. `max_compression_ratio` is per-type (blob=1, varint=sizeof(T), default 4). | large `cnt` with small blob | Bounds the *initial* reservation only; growth during the element loop is not pre-bounded by this function (still gated indirectly by per-element `remaining_bytes` checks each pass). |
| **string length bound** — `do_serialize` (string read) `string.h:38-51` | Declared `size` (varint) must be ≤ `remaining_bytes()`; only then is a `size`-byte buffer allocated and filled by `serialize_blob`. | the varint length prefix | Allocation is bounded by input size; `size` of 0 yields a `new char[0]` (well-defined). No upper absolute cap beyond remaining input. |
| **`vector<signature>` bound** — `do_serialize` `crypto.h:42-62` | Uses the *pre-existing* `v.size()` as `cnt` (count is not read from wire here — it is set by the consumer DSL/`PREPARE_CUSTOM_VECTOR_SERIALIZATION`); requires `remaining_bytes() >= cnt*sizeof(signature)` before reading. Each signature is a fixed-size opaque blob. | bytes feeding each 64-byte signature | No curve/canonicality check on signature bytes — by design (crypto/ringct's job). Count derives from consumer context, so a wire-count overflow is not the lever here; the `cnt*sizeof` multiply could overflow `size_t` only for astronomically large `cnt`, which the consumer's own count source bounds. |
| **variant decode + recursion** — `do_serialize(variant)` `variant.h:103-118`, `variant_reader::read` `variant.h:71-101` | A single tag byte selects exactly one registered subtype; `variant_reader` walks the type list and dispatches `do_serialize` for the matching `get_tag()`. An unrecognized tag hits the terminal specialization (`:91-101`) which calls `set_fail` → decode fails closed. | the 1 tag byte (`read_variant_tag` `binary_archive.h:167-169`) + the selected subtype's payload | Recursion depth is bounded only by the (statically fixed) variant type list and by nested container/struct nesting in the payload; no explicit runtime depth guard in this component. Tag space is `uint8_t` (`binary_archive.h:68`); only registered tags decode, the rest fail. |
| **`serialize_uvarint` → `read_varint` canonical decode** — `binary_archive.h:145-153`, `common/varint.h:92-119` | `serialize_uvarint` requires `read_varint` to consume ≥1 byte (`good_ &= (1 <= ...)`). `read_varint` enforces two canonical-encoding invariants: (a) **overflow** — if a high byte's bits exceed the target width, returns `EVARINT_OVERFLOW(-1)` (`varint.h:104-106`); (b) **non-canonical** — a `0x00` continuation byte at a non-initial position (a redundant leading-zero high limb) returns `EVARINT_REPRESENT(-2)` (`varint.h:107-109`). Both negatives fail the `1 <=` guard → `good_=false`. | the varint bytes themselves | This is the canonical-encoding gate that keeps two honest nodes from decoding the same integer two ways. NB the guard is `1 <= read`: a return of `0` (ran out of input mid-varint, `varint.h:98-100`) also fails. Cross-boundary: the actual enforcement lives in `common/varint.h`, not in this component. |
| **`varint_bug_backward_compatibility_` branch** — flag `binary_archive.h:172-178`; read-path use `container.h:63-69`, `pair.h:58-64` | A documented legacy quirk: when the flag is set AND reading AND the element type is an unsigned int >1 byte that was *not* `previously_varint` (i.e. not `uint64_t`/`uint32_t` for containers; not `uint64_t` for pairs), the element is decoded with the generic `do_serialize` (fixed-width path) instead of `serialize_varint`. This reproduces an older non-varint container/pair encoding. | choosing a container/pair element type that hits the branch | **Divergence risk is bounded by the flag**: it defaults `false` at construction (`binary_archive.h:98`), the write archive hard-codes `varint_bug_backward_compatibility_enabled()` to `false` (`binary_archive.h:238`), and only an explicit caller `enable_varint_bug_backward_compatibility()` (`:172`) flips it. The branch is also read-only (`!is_saving()` guard). Whether any *consensus-default* caller enables it is the open question driving the chain_split severity — **not resolvable inside this component** (needs cryptonote_basic/ringct/wallet caller pages). |
| **post-parse stream-state check** — `check_stream_state`/`do_check_stream_state` `serialization.h:336-355`, invoked by `serialize` `:361-366` | The top-level read succeeds only if `good_` is set AND (`noeof==false` path) the cursor is at EOF — i.e. no trailing bytes. `serialize_noeof` (`:372-377`) drops the EOF requirement. | trailing bytes / truncation | This is the only trailing-garbage rejection. Consumers that call `serialize_noeof` or that read sub-objects without a final EOF check (e.g. nested) do not get the no-trailing-bytes guarantee; this is a per-call-site property. |
| **`json_object` ZMQ codec** — `fromJsonValue(transaction&)` `json_object.cpp:285-308`, `(block&)` `:326-340`, `(rctSig&)` `:1155-1196`, `read_hex` `:119-130`, vector reader `json_object.h:393-412` | Decodes untrusted RPC (ZMQ) JSON into the same tx/block/ringct structs. Type guards (`IsObject`/`IsArray`/`IsString`/`IsUint64`…) throw `WRONG_TYPE`; missing keys throw `MISSING_KEY` (via `GET_FROM_JSON_OBJECT` `json_object.h:58-66`); hex fields require exact length (`read_hex` `:126-129`) or even length (`:166`) else `BAD_INPUT`. `rctSig` decode is *permissive*: it reads whatever `type`/prunable arrays are present without cross-checking counts against inputs/outputs (`:1164-1186`). | RPC JSON body bytes | (1) No JSON-array size cap *here* — `reserve(val.Size())` + per-element loop (`json_object.h:406-411`) is an allocation/CPU amplifier unless the RPC layer bounds body size. (2) All errors are thrown exceptions; if the ZMQ dispatcher fails to catch every `JSON_ERROR` subclass (`json_object.h:68-113`) an uncaught throw could abort. (3) Permissive `rctSig` decode relies entirely on a downstream validator to re-check structural consistency — confirm that validator exists (cross-walk). Reachability/auth is the RPC component's, not this one's. |

## C. Discrepancies vs. the breadth page (`out/components/serialization.md`)

I found **no factual contradictions**. The breadth page's symbol citations, bound checks,
and the `varint_bug_backward_compatibility_` analysis all match the source I re-read. Minor
additions / sharper points from this cross-check:

1. **`serialize_blob` short-read copies partial bytes (breadth page implies clamp).** Breadth
   §6 says it "copies only `actual` bytes (clamped)". Confirmed exactly: `binary_archive.h:134-136`
   copies `actual` (the value `remove_prefix` actually advanced) and sets `good_=false` when
   `len != actual`. So on a short read the destination buffer is *partially* written and the
   stream is marked bad — the partial write is harmless only because `good_=false` propagates
   and the decode is discarded. Worth flagging as an assumption (caller must honor `good()`).

2. **`vector<crypto::signature>` count source.** Breadth §2/§9 cite `crypto.h:49-52` as a
   `remaining_bytes() < cnt*sizeof` guard but don't note that `cnt` here is `v.size()`
   (`crypto.h:45`) — the count is *not* read from the wire in this function; it is established
   by the consumer (the DSL `PREPARE_CUSTOM_VECTOR_SERIALIZATION`/resize). This narrows the
   attacker's lever for that specific reader vs. the generic container reader, where the count
   *is* wire-controlled (`container.h:118`). Not a contradiction, a refinement.

3. **`read_varint` "ran-out-of-input" return value.** Breadth §9 chain_split row cites the
   overflow (`EVARINT_OVERFLOW`) and non-canonical (`EVARINT_REPRESENT`) rejections. Adding:
   the `first == last` early return yields the count-so-far (`varint.h:98-100`), which for a
   truncated multi-byte varint can be ≥1, so the `1 <= read` guard in `serialize_uvarint`
   (`binary_archive.h:150`) would *pass* on a truncated-but-nonempty varint; the resulting
   under-read is then caught downstream by `remaining_bytes`/EOF checks rather than by the
   varint guard itself. Consistent with the breadth page's "canonical/overflow enforcement in
   varint.h", just noting the truncation case is a different code path.

4. **`pair` backward-compat `previously_varint` set differs from container's.** Breadth §6
   lumps `pair.h:58-64` and `container.h:63-69` together. They differ: container treats both
   `uint64_t` and `uint32_t` as `previously_varint` (`container.h:63`), pair treats only
   `uint64_t` (`pair.h:58`). Same flag, slightly different type predicate — relevant if anyone
   ever enumerates exactly which types exercise the divergent branch.

None of these rise to a credible live inflation/double-spend candidate: every divergent or
permissive path identified is either (a) gated by a default-off, opt-in, read-only flag, or
(b) a structural-only decode whose semantic validation is explicitly downstream. No
DISCLOSURE-excerpt stop condition triggered.

## D. Provenance
- **Model:** Claude Opus 4.8 (1M context). Second (cross-checking) deep pass.
- **Read (source + in-tree comments only):** `serialization/{binary_archive.h, serialization.h,
  container.h, containers.h, variant.h, string.h, crypto.h, pair.h, binary_utils.h,
  json_object.cpp (regions), json_object.h (regions)}`, `common/varint.h`; cross-boundary
  reachability citations confirmed in `cryptonote_basic/cryptonote_format_utils.h:157-159`,
  `cryptonote_basic/tx_extra.h:147`, and `json_object.h` error/macro defs.
- **Cross-check input:** `out/components/serialization.md` (breadth page) — read and reconciled.
- **Attestation:** Derived solely from source code and in-tree comments at pin
  `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. I did NOT read research artifacts
  (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/
  research papers). This is a coverage MAP from source, not a proof of correctness.
