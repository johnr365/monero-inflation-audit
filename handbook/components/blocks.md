---
component: blocks
path: src/blocks/
owned_paths: ["src/blocks/**"]
depth: shallow
consensus_critical: false
key_symbols: ["blocks.cpp::blocks::GetCheckpointsData", "blocks.cpp::blocks::CheckpointsByNetwork"]
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: none, like: rare, conf: high}
  rpc_wallet_rce_dos:  {sev: none, like: rare, conf: high}
---

## 1. Purpose

`src/blocks/` is a thin data-delivery library. It embeds three pre-compiled binary blob files — `checkpoints.dat` (mainnet), `stagenet_blocks.dat`, and `testnet_blocks.dat` — as static C arrays at build time via a CMake code-generation step (CMakeLists.txt:32–58). The sole runtime function, `blocks::GetCheckpointsData`, maps a `cryptonote::network_type` enum value to the appropriate span over whichever blob is relevant (blocks.cpp:21–29). The blobs are compiled-in data, not attacker-supplied input; they feed the fast-sync block-hash precomputation in `Blockchain::load_compiled_in_block_hashes` in the `cryptonote_core` component.

## 2. Key files & symbols

| File | Symbol | Role | Path:Line |
|---|---|---|---|
| `blocks.h` | `blocks::GetCheckpointsData` | Declaration: takes `network_type`, returns `epee::span<const unsigned char>` | blocks.h:9 |
| `blocks.cpp` | `blocks::CheckpointsByNetwork` | Static `unordered_map` keying `network_type` → span over compiled-in blob | blocks.cpp:15–19 |
| `blocks.cpp` | `blocks::GetCheckpointsData` | Implementation: looks up `CheckpointsByNetwork`, returns span or nullptr | blocks.cpp:21–29 |
| `CMakeLists.txt` | `blocks_generator.cmake` (generated) | CMake script converting each `.dat` to a `generated_*.c` C array source | CMakeLists.txt:32–43 |
| `CMakeLists.txt` | `monero_add_library(blocks …)` | Builds the `blocks` static library from `blocks.cpp` + generated C sources | CMakeLists.txt:60 |
| `checkpoints.dat` | (binary blob) | Mainnet precomputed block-hash-of-hashes data | checkpoints.dat |
| `stagenet_blocks.dat` | (binary blob) | Stagenet equivalent | stagenet_blocks.dat |
| `testnet_blocks.dat` | (binary blob) | Testnet equivalent | testnet_blocks.dat |

## 3. Public surface / entry points

The only exported public symbol is:

```cpp
// blocks.h:9
const epee::span<const unsigned char> GetCheckpointsData(cryptonote::network_type network);
```

There is no RPC handler, no CLI command, and no network-facing surface in this component. The function is called internally at daemon or blockchain-importer startup only, with the caller supplying the network type from its own configuration.

## 4. Inbound relations

| From component | Caller file:line | Symbol called |
|---|---|---|
| `daemon` | `src/daemon/core.h:66` | `blocks::GetCheckpointsData` (assigned to `get_checkpoints` callback) |
| `blockchain_utilities` | `src/blockchain_utilities/blockchain_import.cpp:733` | `blocks::GetCheckpointsData` (assigned to `get_checkpoints` callback) |

Both callers pass the callback into `core::init` / `Blockchain::init`, which forwards it to `Blockchain::load_compiled_in_block_hashes` (blockchain.cpp:383, 5454). The CMake link is conditional: `$<TARGET_NAME_IF_EXISTS:blocks>` (daemon/CMakeLists.txt:70; blockchain_utilities/CMakeLists.txt:151), so builds without the `blocks` target silently pass `nullptr`.

## 5. Outbound relations

`blocks.cpp` includes only `blocks.h` (blocks.cpp:1). `blocks.h` includes:
- `cryptonote_config.h` — for `cryptonote::network_type` enum (blocks.h:4)
- `span.h` (epee) — for `epee::span<const unsigned char>` (blocks.h:5)

No link-time outbound dependencies beyond the generated C blob objects and epee headers. CMakeLists.txt does not call `target_link_libraries` for the `blocks` library (CMakeLists.txt:60).

## 6. Key data structures

| Type | Owned by | Role | Relevant field |
|---|---|---|---|
| `epee::span<const unsigned char>` | epee (consumed here) | Non-owning view over a compiled-in C array | `.data()`, `.size()`, `.empty()` |
| `std::unordered_map<cryptonote::network_type, const epee::span<…>, std::hash<size_t>>` | `blocks.cpp` | Static map from network type to blob span | blocks.cpp:15–19 |
| `unsigned char checkpoints[]` / `checkpoints_len` | generated_checkpoints.c (build artifact) | Raw mainnet blob as C array | CMakeLists.txt:37–40 |

No consensus-critical data structure is defined or mutated here; the spans are read-only views.

## 7. Consensus reachability

Not consensus-reachable in the direct sense. `GetCheckpointsData` delivers a span of precomputed block-hash data used only for *fast-sync acceleration* (`Blockchain::load_compiled_in_block_hashes`, blockchain.cpp:5454–5532). The fast-sync data is an optimization shortcut that allows skipping per-block verification for blocks already past a hardcoded horizon; it does not define block/tx accept-or-reject rules. Furthermore, for MAINNET the consumer (`blockchain.cpp:5468–5485`) verifies the SHA-256 hash of the entire blob against a hardcoded constant (`expected_block_hashes_hash`, blockchain.cpp:5453) before trusting any of its content, and the blob itself is compiled-in (not received from the network). There is no attacker-reachable path from this component to a block validity or transaction validity decision.

## 8. Trust boundaries & untrusted inputs

There are no untrusted inputs in this component. The three `.dat` files are compiled into the binary at build time (CMakeLists.txt:48–57). The `network_type` argument to `GetCheckpointsData` is supplied by the calling daemon or importer from its own configuration, not from any network peer or user-supplied data. The spans returned are over `const` data residing in the binary's read-only data segment; no write path exists.

## 9. Per-bug-class risk

### inflation
Label: **none**
non_reachability: Component serves compiled-in read-only blob data with no attacker-supplied input path; it cannot affect emission, output amounts, or supply accounting.

### double_spend
Label: **none**
non_reachability: No key-image or spent-output tracking exists here; the blob data is consumed only as a fast-sync hash accelerator, not as a record of spent outputs.

### chain_split
Label: **none**
non_reachability: The blob is compiled-in and SHA-256-verified by the consumer before use (blockchain.cpp:5468–5485); a network attacker cannot substitute alternate blob data, so no divergence between nodes is possible via this path.

### consensus_dos
Label: **none**
non_reachability: `GetCheckpointsData` is called once at startup with a compile-time-fixed blob; there is no parse loop or allocator exposed to runtime input, and the consumer performs an upfront size sanity check (blockchain.cpp:5492–5502) before iterating.

### theft_keycompromise
Label: **none**
non_reachability: No key material is stored, processed, or returned; the component is purely a data-blob accessor.

### privacy_leak
Label: **none**
non_reachability: The blob contains only block hashes and weights (blockchain.cpp:5509–5514); no stealth addresses, ring members, or amount data are present or returned.

### rpc_wallet_rce_dos
Label: **none**
non_reachability: No RPC handler, wallet interface, or runtime parsing of external input exists; the function is called once at daemon init with compiled-in data.

## 10. Open questions / unverified

1. **Blob format specification**: The consumer in `blockchain.cpp:5491–5514` parses the blob as `uint32_t nblocks` followed by pairs of `(crypto::hash hash_hashes, crypto::hash hash_weights)`; this parsing is in the consumer, not in `src/blocks/`. Whether the `.dat` files precisely conform to this layout is not verified from source alone (they are binary files).
2. **Stagenet / testnet SHA-256 check absence**: The SHA-256 blob-integrity check at blockchain.cpp:5464–5486 is gated on `m_nettype == MAINNET`. Stagenet and testnet blobs are accepted without hash verification. This is presumably intentional (testnet/stagenet are not production environments), but the rationale is not documented in this component or in the consumer's inline comments.
3. **`m_fast_sync` flag interaction**: The flag defaults to `true` (blockchain.cpp:93) but can presumably be toggled; the code path and all effects of disabling it are in `cryptonote_core`, outside scope of this page.
4. **Blob content lineage**: No in-tree script or tool for regenerating the `.dat` files was found within `src/blocks/`; the provenance of their content (which tool produces them and at which block heights) is not documented in this subdirectory.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: Single pass; all conclusions derived from the six files in `src/blocks/` plus spot reads of the consumer function in `src/cryptonote_core/blockchain.cpp` (lines 280, 383, 5453–5532) and caller sites in `src/daemon/core.h` and `src/blockchain_utilities/blockchain_import.cpp`, CMake files in `src/daemon/` and `src/blockchain_utilities/`, and the header `src/blocks/blocks.h`.
- **Files read** (all under `$STAGING/`):
  - `inputs/page-template.md`
  - `inputs/risk-taxonomy.md`
  - `inputs/deny-read.md`
  - `inputs/DISCLOSURE-excerpt.md`
  - `monero/src/blocks/blocks.h`
  - `monero/src/blocks/blocks.cpp`
  - `monero/src/blocks/CMakeLists.txt`
  - `monero/src/cryptonote_core/blockchain.cpp` (lines 5453–5532, plus grep-located lines 93, 280, 383, 3039, 3988–3990, 4267–4272, 4720–4848)
  - `monero/src/daemon/core.h` (grep-located line 66)
  - `monero/src/blockchain_utilities/blockchain_import.cpp` (grep-located line 733)
  - `monero/src/daemon/CMakeLists.txt` (grep-located line 70)
  - `monero/src/blockchain_utilities/CMakeLists.txt` (grep-located line 151)
  - `monero/src/cryptonote_core/blockchain.h` (grep-located lines 93, 130, 134, 162, 1637, 1639)
  - `monero/src/cryptonote_core/cryptonote_core.h` (grep-located lines 296, 301, 423, 427)
  - `monero/src/cryptonote_core/cryptonote_core.cpp` (grep-located lines 248–250, 451, 670)
- **Attestation**: did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
