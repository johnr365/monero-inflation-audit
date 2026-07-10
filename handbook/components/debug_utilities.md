---
component: debug_utilities
path: src/debug_utilities/
owned_paths: ["src/debug_utilities/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "cn_deserialize.cpp::main"
  - "cn_deserialize.cpp::print_extra_fields"
  - "cn_deserialize.cpp::extra_nonce_to_string"
  - "object_sizes.cpp::main"
  - "object_sizes.cpp::size_logger"
  - "dns_checks.cpp::main"
  - "dns_checks.cpp::lookup"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: low,  like: rare, conf: med}
  privacy_leak:        {sev: low,  like: rare, conf: med}
  rpc_wallet_rce_dos:  {sev: low,  like: rare, conf: med}
---

## 1. Purpose

`src/debug_utilities/` contains three standalone offline CLI diagnostic tools built alongside the main Monero daemon but not part of the consensus or P2P stack. `cn_deserialize` (binary: `monero-utils-deserialize`) accepts a hex-encoded blob on the command line, attempts to decode it as a block, transaction, or tx_extra, and prints a human-readable JSON or field dump to stdout (cn_deserialize.cpp:72–183). `object_sizes` (binary: `monero-utils-object-sizes`) instantiates every major runtime struct and prints their `sizeof` values sorted by size, for memory-budget analysis (object_sizes.cpp:64–119). `dns_checks` (binary: `monero-utils-dns-checks`) performs DNSSEC-validated lookups against Monero's seed, update, and checkpoint DNS zones and reports result agreement across servers (dns_checks.cpp:98–149). None of these tools modifies consensus state; they are operator diagnostic aids.

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| cn_deserialize.cpp | `main` | Entry point; parses CLI args, calls parse functions, delegates to print helpers | cn_deserialize.cpp:72 |
| cn_deserialize.cpp | `print_extra_fields` | Iterates parsed `tx_extra_field` vector; prints field type + data to stdout | cn_deserialize.cpp:55 |
| cn_deserialize.cpp | `extra_nonce_to_string` | Formats encrypted/plaintext payment IDs from a nonce field | cn_deserialize.cpp:46 |
| object_sizes.cpp | `size_logger` | Accumulates (size, type-name) pairs; prints on destruction | object_sizes.cpp:51 |
| object_sizes.cpp | `main` | Instantiates all measured types via `SL()` macro and triggers `size_logger` output | object_sizes.cpp:64 |
| dns_checks.cpp | `lookup` (single hostname) | Calls `tools::DNSResolver` for A or TXT records; validates DNSSEC flags | dns_checks.cpp:47 |
| dns_checks.cpp | `lookup` (vector overload) | Iterates hostnames, collects results, counts agreement across responses | dns_checks.cpp:71 |
| dns_checks.cpp | `main` | Wires hardcoded seed/update/checkpoint DNS zones into `lookup` calls | dns_checks.cpp:98 |
| CMakeLists.txt | build targets | Declares three `monero_add_executable` targets and their link dependencies | CMakeLists.txt:29–93 |

## 3. Public surface / entry points

All three tools are standalone executables with `main()` entry points; they expose no shared library API, no RPC handlers, and no network listen sockets.

- **cn_deserialize**: accepts `--input <hex>` on the command line (cn_deserialize.cpp:84). The hex blob is the sole externally supplied input.
- **object_sizes**: takes no meaningful arguments; outputs sizeof table and exits (object_sizes.cpp:64–119).
- **dns_checks**: takes no arguments beyond `--help`; the DNS hostnames to query are hardcoded (dns_checks.cpp:132–145).

No headers from this directory are `#include`d by other components; the directory produces only executables, not libraries.

## 4. Inbound relations

No other component calls into `debug_utilities`; these are terminal executables with no consumers. The CMakeLists.txt at `src/debug_utilities/CMakeLists.txt` is included by the parent build system but no source file outside this directory `#include`s anything from it (confirmed by absence of any shared header in the directory listing).

## 5. Outbound relations

**cn_deserialize** links and includes:
- `cryptonote_basic/cryptonote_basic.h` (cn_deserialize.cpp:32) — block/tx types
- `cryptonote_basic/tx_extra.h` (cn_deserialize.cpp:33) — tx_extra field types
- `cryptonote_core/blockchain.h` (cn_deserialize.cpp:34) — parse functions
- `common/command_line.h` (cn_deserialize.cpp:35)
- CMake: `cryptonote_core`, `blockchain_db`, `device`, `ringct`, `p2p`, `epee` (CMakeLists.txt:37–45)

**object_sizes** links and includes:
- `cryptonote_basic/cryptonote_basic.h` (object_sizes.cpp:30)
- `cryptonote_core/cryptonote_core.h`, `cryptonote_core/blockchain.h` (object_sizes.cpp:32–33)
- `p2p/p2p_protocol_defs.h`, `p2p/net_peerlist.h`, `p2p/net_node.h` (object_sizes.cpp:34–36)
- `blockchain_db/lmdb/db_lmdb.h` (object_sizes.cpp:39)
- `wallet/wallet2.h`, `wallet/api/wallet.h` and related wallet API headers (object_sizes.cpp:41–46)
- CMake: `cryptonote_core`, `blockchain_db`, `p2p`, `epee` (CMakeLists.txt:60–66)

**dns_checks** links and includes:
- `common/dns_utils.h` (dns_checks.cpp:37) — `tools::DNSResolver`
- `common/command_line.h`, `common/util.h` (dns_checks.cpp:35–36)
- CMake: `common`, `epee`, `version`, `Boost.program_options`, `Boost.system` (CMakeLists.txt:82–88)

## 6. Key data structures

- `cryptonote::blobdata` — raw byte buffer holding the hex-decoded input blob in cn_deserialize (cn_deserialize.cpp:121).
- `cryptonote::block`, `cryptonote::transaction` — deserialized structures printed as JSON; owned by `cryptonote_basic`, not this component (cn_deserialize.cpp:129–130).
- `std::vector<cryptonote::tx_extra_field>` — polymorphic variant vector of tx_extra fields (cn_deserialize.cpp:131); types include `tx_extra_pub_key`, `tx_extra_nonce`, `tx_extra_merge_mining_tag`, `tx_extra_additional_pub_keys`, `tx_extra_mysterious_minergate`, `tx_extra_padding` (cn_deserialize.cpp:61–67).
- `size_logger` — local helper class; `std::multimap<size_t, const std::string> types` (object_sizes.cpp:58); not shared outside the TU.
- `lookup_t` enum `{LOOKUP_A, LOOKUP_TXT}` — local to dns_checks (dns_checks.cpp:45).

No data structure from this directory crosses a component boundary; all are local to the executable translation units.

## 7. Consensus reachability

Not consensus-reachable. These are offline, operator-invoked CLI tools. They share no code paths with the daemon's block/transaction validation pipeline; they produce no side-effects visible to the network. `cn_deserialize` calls `parse_and_validate_block_from_blob` and `parse_and_validate_tx_from_blob` (cn_deserialize.cpp:132, 149), which are the same parse functions used by the daemon, but the results go to stdout only — no block or transaction is submitted to the blockchain, mempool, or any P2P peer. There is no shortest path to a block/tx accept-or-reject decision in normal operator use.

Reachability cap applies: `inflation`, `double_spend`, and `chain_split` are capped at `none` absent a demonstrated indirect path, which does not exist here.

## 8. Trust boundaries & untrusted inputs

**cn_deserialize** — `--input <hex>` argument:
- Attacker-controlled bytes enter at `command_line::get_arg(vm, arg_input)` (cn_deserialize.cpp:112) and are hex-decoded at `epee::string_tools::parse_hexstr_to_binbuff(input, blob)` (cn_deserialize.cpp:122).
- The blob is then fed into `cryptonote::parse_and_validate_block_from_blob(blob, block)` (cn_deserialize.cpp:132), `cryptonote::parse_and_validate_tx_from_blob(blob, tx)` (cn_deserialize.cpp:149), and `cryptonote::parse_tx_extra(...)` (cn_deserialize.cpp:170).
- This is a local parse surface: malformed or adversarially crafted blobs can exercise deserialisation logic in `cryptonote_core`/`serialization`, but the results affect only the operator's terminal output. No network transmission occurs.

**object_sizes** — no untrusted input; it only calls `sizeof` on compiled-in types (object_sizes.cpp:64–119).

**dns_checks** — DNS responses from external resolvers are untrusted network data, but they are consumed only by `tools::DNSResolver` (dns_checks.cpp:53–54), which checks DNSSEC validity flags before returning results (dns_checks.cpp:57–66). The parsed results are printed to the log; they are not used to make any consensus or connection decision within this tool.

## 9. Per-bug-class risk

### inflation
`non_reachability:` These tools produce no transaction outputs and submit nothing to consensus; no path from the parse surface to supply-mutation logic exists within this component.

### double_spend
`non_reachability:` No key-image tracking or spent-output sets are written or consulted by these tools; key-image state is not reachable from offline CLI diagnostic output.

### chain_split
`non_reachability:` No block or transaction accepted/rejected by these tools influences any node's view of the canonical chain; they print parse results to stdout only.

### consensus_dos
`non_reachability:` These tools run entirely offline in operator context; they have no P2P sockets and inject nothing into the daemon's message-handling path. A crash in `cn_deserialize` affects only the operator's shell session.

### theft_keycompromise
- `attacker_input:` Operator supplies a crafted hex blob via `--input`; decoded at cn_deserialize.cpp:122 and passed to parse routines at cn_deserialize.cpp:132,149,170.
- `effect:` If parsing or field-printing contained a memory-corruption bug, an attacker who controls what blob the operator pastes could potentially achieve code execution in the operator's session (cn_deserialize.cpp:55–70). Wallet keys are not accessed by this tool, but code execution in operator context could compromise them via other means.
- `enforcing_check:` No explicit bounds guard beyond `epee::string_tools::parse_hexstr_to_binbuff` hex validation (cn_deserialize.cpp:122); the parse path relies on the correctness of `cryptonote_core` deserialisation, which is out of scope for this component page.
- `boundary_condition:` Requires operator to paste an attacker-supplied blob; not a remote vector. n/a for HF gate.

### privacy_leak
- `attacker_input:` A hex blob supplied to `cn_deserialize --input` can include a real transaction blob; decoded at cn_deserialize.cpp:122.
- `effect:` `cn_deserialize` prints the full transaction JSON including all output public keys, ring member indices, key images (if present), and tx_extra fields including payment IDs (cn_deserialize.cpp:155–168). An operator who unknowingly pastes a transaction sourced from an adversary could expose these to stdout/logs.
- `enforcing_check:` No enforcement; output is intentionally verbose for debugging. The operator chooses what blob to decode.
- `boundary_condition:` Requires operator action; not a remote or automated vector. n/a for HF gate.

### rpc_wallet_rce_dos
- `attacker_input:` Hex blob supplied via `--input` CLI argument to `cn_deserialize` (cn_deserialize.cpp:84, 112).
- `effect:` A malformed blob that triggers a memory-safety bug in the parse chain (`parse_and_validate_block_from_blob`, `parse_and_validate_tx_from_blob`, `parse_tx_extra`) could crash or corrupt the operator process (cn_deserialize.cpp:132,149,170). No RPC listener is present; the DOS surface is local process crash only.
- `enforcing_check:` Hex decoding validated at cn_deserialize.cpp:122–126 (returns error on invalid hex); deeper parse safety depends on `cryptonote_core` serialisation which is outside this component.
- `boundary_condition:` Local operator tool only; requires physical or SSH access. No HF gate.

## 10. Open questions / unverified

1. Whether `parse_and_validate_block_from_blob` or `parse_and_validate_tx_from_blob` (called at cn_deserialize.cpp:132,149) perform the same validation as the live daemon path, or a relaxed subset — the name suggests validation but the implementation is in `cryptonote_core/blockchain` which was not read for this page.
2. The `|| true` expression in the `parse_tx_extra` branch (cn_deserialize.cpp:170) means that branch is always taken if the blob is neither a block nor a full tx; it is unclear whether this could silently swallow a parse error and print misleading partial output.
3. Whether `dns_checks.cpp`'s use of hardcoded DNS hostnames for checkpoint and seed lookups (dns_checks.cpp:132–136) poses any supply-chain risk if those DNS zones are compromised — DNSSEC validation is present (dns_checks.cpp:57–66) but the degree of DNSSEC deployment at those zones is not verifiable from code alone.
4. `object_sizes` includes `wallet/wallet2.h` and full wallet API headers (object_sizes.cpp:41–46); this broadens the compile-time dependency surface. No runtime wallet state is accessed, but any compilation-time macro or template expansion issues from those headers would affect this binary.

## 11. Provenance

- **Model**: Claude (claude-sonnet-4-6), single pass.
- **Files read**: `src/debug_utilities/CMakeLists.txt`, `src/debug_utilities/cn_deserialize.cpp`, `src/debug_utilities/object_sizes.cpp`, `src/debug_utilities/dns_checks.cpp`; plus `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`, `inputs/DISCLOSURE-excerpt.md`.
- **Attestation**: This page was authored from source code and in-tree comments only, at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. The author did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
