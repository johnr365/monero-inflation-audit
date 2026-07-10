---
component: _src-root
path: src/
owned_paths: ["src/CMakeLists.txt","src/cryptonote_config.h","src/version.cpp.in","src/version.h"]
depth: deep
consensus_critical: true
key_symbols:
  - "cryptonote_config.h::MONEY_SUPPLY"
  - "cryptonote_config.h::EMISSION_SPEED_FACTOR_PER_MINUTE"
  - "cryptonote_config.h::FINAL_SUBSIDY_PER_MINUTE"
  - "cryptonote_config.h::CRYPTONOTE_MAX_BLOCK_NUMBER"
  - "cryptonote_config.h::config::get_config"
  - "cryptonote_config.h::cryptonote::network_type"
  - "version.cpp.in::MONERO_VERSION"
risk:
  inflation:           {sev: low,  like: rare, conf: med}
  double_spend:        {sev: none, like: rare, conf: med}
  chain_split:         {sev: low,  like: rare, conf: med}
  consensus_dos:       {sev: none, like: rare, conf: med}
  theft_keycompromise: {sev: none, like: rare, conf: med}
  privacy_leak:        {sev: none, like: rare, conf: med}
  rpc_wallet_rce_dos:  {sev: none, like: rare, conf: med}
---

# _src-root

## 1. Purpose
The loose top-level files under `src/` are not a code module but the project's shared
configuration and build glue. `cryptonote_config.h` is a header of compile-time `#define`s and
`const` values that fixes the network's consensus parameters — emission/supply constants, block
and tx size limits, hard-fork version numbers, address prefixes, and per-network (mainnet /
testnet / stagenet) identifiers (`cryptonote_config.h:38-367`). `CMakeLists.txt` declares the
`version` library and wires up every `src/` subdirectory into the build
(`CMakeLists.txt:81-123`). `version.h` / `version.cpp.in` carry build-stamp version metadata only
(`version.h:1-8`, `version.cpp.in:1-14`).

## 2. Key files & symbols
| file | symbol | role | path:line |
|---|---|---|---|
| cryptonote_config.h | `MONEY_SUPPLY` | absolute supply cap fed into emission; `(uint64_t)(-1)` | cryptonote_config.h:54 |
| cryptonote_config.h | `EMISSION_SPEED_FACTOR_PER_MINUTE` | right-shift exponent governing base-reward decay | cryptonote_config.h:55 |
| cryptonote_config.h | `FINAL_SUBSIDY_PER_MINUTE` | tail-emission floor for base reward | cryptonote_config.h:56 |
| cryptonote_config.h | `COIN` | atomic-units-per-XMR scale (10^12) | cryptonote_config.h:67 |
| cryptonote_config.h | `CRYPTONOTE_MAX_BLOCK_NUMBER` | upper bound separating block-height vs timestamp unlock semantics; height sanity cap | cryptonote_config.h:40 |
| cryptonote_config.h | `CRYPTONOTE_REWARD_BLOCKS_WINDOW` | reward median window (100) | cryptonote_config.h:58 |
| cryptonote_config.h | `CRYPTONOTE_BLOCK_GRANTED_FULL_REWARD_ZONE_V1/V2/V5` | full-reward-zone sizes by era | cryptonote_config.h:59-61 |
| cryptonote_config.h | `HF_VERSION_*` | hard-fork gate version numbers for rule activation | cryptonote_config.h:176-197 |
| cryptonote_config.h | `config::get_config` | returns per-network `config_t` (prefixes, ports, NETWORK_ID, genesis) | cryptonote_config.h:323-366 |
| cryptonote_config.h | `cryptonote::network_type` | MAINNET/TESTNET/STAGENET/FAKECHAIN enum | cryptonote_config.h:303-310 |
| cryptonote_config.h | `config::GENESIS_TX` / `GENESIS_NONCE` / `NETWORK_ID` | per-network genesis + chain identity | cryptonote_config.h:236-297 |
| cryptonote_config.h | `BULLETPROOF_MAX_OUTPUTS` / `MAX_TX_EXTRA_SIZE` | proof/extra size bounds | cryptonote_config.h:206-220 |
| version.cpp.in | `MONERO_VERSION` | build-stamped version string (non-consensus) | version.cpp.in:10 |
| version.h | `MONERO_VERSION*` externs | version symbol declarations | version.h:3-7 |
| CMakeLists.txt | `monero_add_library(version ...)` | builds version object; adds all subdirs | CMakeLists.txt:82-123 |

## 3. Public surface / entry points
None of these files is itself an externally callable entry point. `cryptonote_config.h` is a
`#pragma once` header (`cryptonote_config.h:31`) included throughout the tree; its only inline
*function* is `cryptonote::get_config(network_type)` (`cryptonote_config.h:323`), called
internally (not from the wire). `version.h` declares `extern const` version symbols
(`version.h:3-7`); these surface in CLI `--version` output and RPC `get_info`-style responses but
take no untrusted input. `CMakeLists.txt` is consumed only by the build system, not at runtime.
No RPC handler, P2P message handler, or CLI command is defined here.

## 4. Inbound relations
`cryptonote_config.h` is included by ~42 source units (count from
`grep -rn "cryptonote_config.h" src/`). The consensus-load-bearing inbound edges:
- `cryptonote_basic → cryptonote_basic_impl.cpp:89` reads `MONEY_SUPPLY`,
  `EMISSION_SPEED_FACTOR_PER_MINUTE` (`:87`), `FINAL_SUBSIDY_PER_MINUTE` (`:90,92`) inside
  `get_block_reward` — the emission formula.
- `cryptonote_core → blockchain.cpp:1413` (`validate_miner_transaction`) enforces
  `base_reward + fee >= money_in_use`; `blockchain.cpp:1970,4297` cap `already_generated_coins`
  at `MONEY_SUPPLY`; `blockchain.cpp:3704` branches on `CRYPTONOTE_MAX_BLOCK_NUMBER`.
- `cryptonote_core → tx_pool.cpp:1629,1683` and `cryptonote_tx_utils.cpp:133` call
  `get_block_reward` for fee/coinbase construction.
- `common → pruning.cpp:71-72` asserts heights `<= CRYPTONOTE_MAX_BLOCK_NUMBER+1`.
- `cryptonote_protocol → cryptonote_protocol_handler.inl:2531,2746` clamp/validate advertised
  chain height against `CRYPTONOTE_MAX_BLOCK_NUMBER`.
- `wallet`, `simplewallet` read `CRYPTONOTE_MAX_BLOCK_NUMBER` for unlock-time interpretation
  (`wallet_rpc_server.cpp:175,2909`, `simplewallet.cpp:8519,10258`).
`version.h` is included by build/utility/UI units (`simplewallet.cpp`, `blockchain_utilities/*`,
`device_trezor/trezor/protocol.cpp`) for display/protocol-version strings — none consensus.

## 5. Outbound relations
`cryptonote_config.h` `#include`s only standard/boost headers: `<cstdint>`, `<stdexcept>`,
`<string>`, `<boost/uuid/uuid.hpp>` (`cryptonote_config.h:33-36`). It calls into no project code;
it is a pure leaf provider of constants/types. `version.cpp.in` `#include`s `version.h`
(`version.cpp.in:7`) and otherwise depends only on CMake-substituted `@…@` tokens
(`version.cpp.in:1,5`). `CMakeLists.txt` outbound: `include(Version)` and
`monero_add_library(version ...)` (`CMakeLists.txt:81-82`), then `add_subdirectory(...)` for
every `src/` component (`CMakeLists.txt:84-123`) — it is the build root, not a link-time
dependency of consensus code.

## 6. Key data structures
- `config_t` struct (`cryptonote_config.h:311-322`): per-network address prefixes, P2P/RPC/ZMQ
  ports, `NETWORK_ID` (boost uuid), `GENESIS_TX`, `GENESIS_NONCE`. Consensus-relevant: a wrong
  `NETWORK_ID` or `GENESIS_TX` would define a different chain.
- `network_type` enum (`cryptonote_config.h:303-310`): selects which `config_t` instance
  `get_config` returns (`cryptonote_config.h:358-365`); `FAKECHAIN` aliases to `mainnet`
  (`:363`); `default` throws (`:364`).
- The emission constants are scalars, not structs, but they cross the consensus boundary as the
  inputs to `get_block_reward`'s formula (`cryptonote_basic_impl.cpp:89-92`).

## 7. Consensus reachability
Indirectly consensus-critical but **not attacker-mutable**. These are compile-time
`#define`/`const` values baked into every node binary; no wire blob, RPC body, or P2P message
can change them at runtime. They reach a block accept/reject decision only through the code that
*reads* them: `get_block_reward` (`cryptonote_basic_impl.cpp:83-92`) →
`validate_miner_transaction` (`blockchain.cpp:1379-1435`), which rejects a block whose coinbase
outputs exceed `base_reward + fee` (`blockchain.cpp:1413-1416`). Shortest path to a reject:
miner submits block → `validate_miner_transaction` computes `base_reward` from
`MONEY_SUPPLY`/emission constants → compares to `money_in_use` (`blockchain.cpp:1383-1416`).
The constants set the *target* values; the enforcing arithmetic lives in `cryptonote_core` /
`cryptonote_basic`, not here. A divergence in these constants between two builds would split the
chain, but a single attacker cannot induce that divergence on someone else's node.

## 8. Trust boundaries & untrusted inputs
No untrusted bytes enter these files. They contain literal constants and CMake template tokens.
The only runtime-selectable input is `network_type`, chosen from local node configuration
(operator's `--testnet`/`--stagenet` flag), not from the network; `get_config` switches on it and
throws on an unknown value (`cryptonote_config.h:358-365`). `version.cpp.in`'s `@VERSIONTAG@`
/ `@VERSION_IS_RELEASE@` (`version.cpp.in:1,5`) are filled at build time from the local git
tree, never from an attacker. Therefore there is no attacker-controlled `file:line` entry point
in this component.

## 9. Per-bug-class risk

### inflation — sev: low, like: rare, conf: med
The supply-defining constants live here: `MONEY_SUPPLY` (`cryptonote_config.h:54`),
`EMISSION_SPEED_FACTOR_PER_MINUTE` (`:55`), `FINAL_SUBSIDY_PER_MINUTE` (`:56`),
`CRYPTONOTE_REWARD_BLOCKS_WINDOW` (`:58`). A wrong value here would mis-size every block reward.
- `attacker_input:` `none found` — these are compile-time constants; no wire/RPC/P2P path mutates
  them (`cryptonote_config.h:54-56`, leaf header with only std/boost includes at `:33-36`).
- `effect:` if a constant were larger than intended, `get_block_reward` would compute a larger
  `base_reward` (`cryptonote_basic_impl.cpp:89-92`) and coinbase could legitimately mint more XMR
  per block — a supply break in the counterfactual where the value is wrong.
- `enforcing_check:` for an *attacker*, the binding check is that the value is fixed at compile
  time and identical across honest nodes; at runtime the coinbase amount is still bounded by
  `validate_miner_transaction` rejecting `money_in_use > base_reward + fee`
  (`blockchain.cpp:1413-1416`) and `already_generated_coins` is capped at `MONEY_SUPPLY`
  (`blockchain.cpp:1970,4297`) to prevent the `MONEY_SUPPLY - already_generated_coins` subtraction
  from underflowing (`cryptonote_basic_impl.cpp:89`).
- `boundary_condition:` `target` and thus `emission_speed_factor` are gated on HF version
  (`version < 2 ? DIFFICULTY_TARGET_V1 : DIFFICULTY_TARGET_V2`, `cryptonote_basic_impl.cpp:85`);
  the constants themselves carry no per-tx gate (`n/a` for runtime mutation).
Severity anchored to the counterfactual (risk-taxonomy "impact if this enforcing check were
absent"): the *enforcing check that actually blocks an attacker* is the runtime coinbase
validation in `cryptonote_core`, which is not in this component; here the only "check" is
compile-time immutability, which no attacker input can defeat — hence **low**, not high.

### double_spend — sev: none, like: rare, conf: med
`non_reachability:` no key-image, output, or spent-tracking logic exists in these files; the only
spend-adjacent constant is `CRYPTONOTE_DEFAULT_TX_SPENDABLE_AGE` (`cryptonote_config.h:49`), a
maturity threshold consumed elsewhere. No attacker input reaches a double-spend decision here.

### chain_split — sev: low, like: rare, conf: med
`attacker_input:` `none found` — constants are not network-settable. `effect:` a node built with
different `NETWORK_ID`/`GENESIS_TX` (`cryptonote_config.h:236-239`) or different `HF_VERSION_*`
gates (`:176-197`) would accept a different set of blocks than the rest of the network, i.e. a
consensus divergence. `enforcing_check:` `none found` *within this component* — correctness is by
construction/release discipline (all honest nodes ship the same header); there is no runtime check
here that an attacker could trip. `boundary_condition:` `n/a` (compile-time). Severity **low**:
divergence requires a build-time change, not attacker bytes; a single attacker cannot alter
another node's compiled constants.

### consensus_dos — sev: none, like: rare, conf: med
`non_reachability:` no parsing/validation loop runs in these files. `get_config`'s `default: throw`
(`cryptonote_config.h:364`) is reachable only from a locally-chosen, invalid `network_type`, not
from the network. Constants like `CRYPTONOTE_MAX_TX_SIZE` (`:41`) are DoS-relevant bounds but are
*enforced* by consumer code, not here.

### theft_keycompromise — sev: none, like: rare, conf: med
`non_reachability:` no key material, signing, or wallet-secret handling lives here. The `HASH_KEY_*`
domain-separator strings (`cryptonote_config.h:243-265`) are public constants, not secrets, and are
consumed by crypto/wallet modules; no attacker input reaches them through this component.

### privacy_leak — sev: none, like: rare, conf: med
`non_reachability:` no address/output/ring handling occurs here. Address-prefix and Dandelion++
constants (`cryptonote_config.h:109-114,230-232`) are configuration consumed by other components;
this file processes no transaction or peer data.

### rpc_wallet_rce_dos — sev: none, like: rare, conf: med
`non_reachability:` no RPC/wallet/daemon input is parsed here. RPC-limit constants
(`cryptonote_config.h:131-137`, e.g. `MAX_RPC_CONTENT_LENGTH`) are bounds enforced by the rpc
component; `version.*` strings are emitted, never parsed from untrusted input.

## 10. Open questions / unverified
- Whether every honest release pins the identical `cryptonote_config.h` at this commit is a
  release-process property, not verifiable from source alone — relevant to the chain_split
  counterfactual.
- The full runtime enforcement of `MONEY_SUPPLY` / overflow behavior lives in
  `cryptonote_basic_impl.cpp:89-92` and `blockchain.cpp:1379-1435,1970,4297`; cross-walk should
  confirm those enforcing checks are themselves complete (e.g. the `already_generated_coins` cap
  and the `base_reward + fee >= money_in_use` comparison) — out of scope for this loose-files page.
- `FAKECHAIN` aliasing to `mainnet` config (`cryptonote_config.h:363`) — confirm test-only reach.
- HF gate macros (`cryptonote_config.h:176-197`) are only *numbers* here; their activation
  heights/voting live in the `hardforks` component (cross-walk target).

## 11. Provenance
- Model: Claude Opus 4.8 (1M context). Single authoring pass, blind/source-only.
- Files read (this pin): `src/cryptonote_config.h`, `src/version.h`, `src/version.cpp.in`,
  `src/CMakeLists.txt`; for inbound/enforcement tracing only:
  `src/cryptonote_basic/cryptonote_basic_impl.cpp` (`get_block_reward`),
  `src/cryptonote_core/blockchain.cpp` (`validate_miner_transaction`, supply caps), plus `grep`
  surveys of consumers across `src/`.
- Attestation: I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/
  TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims derive from source code and
  in-tree comments at pin 101e607139dd26e1b58006ac1d4b9c86b8c7c418.
</content>
</invoke>
