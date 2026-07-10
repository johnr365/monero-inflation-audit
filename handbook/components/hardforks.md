---
component: hardforks
path: src/hardforks/
owned_paths: ["src/hardforks/**"]
depth: deep
consensus_critical: true
key_symbols:
  - "hardforks.cpp::mainnet_hard_forks"
  - "hardforks.cpp::testnet_hard_forks"
  - "hardforks.cpp::stagenet_hard_forks"
  - "hardforks.cpp::num_mainnet_hard_forks"
  - "hardforks.cpp::mainnet_hard_fork_version_1_till"
  - "hardforks.h::hardfork_t"
risk:
  inflation:           {sev: none, like: rare, conf: med}
  double_spend:        {sev: none, like: rare, conf: med}
  chain_split:         {sev: high, like: rare, conf: med}
  consensus_dos:       {sev: low,  like: rare, conf: med}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: none, like: rare, conf: high}
  rpc_wallet_rce_dos:  {sev: none, like: rare, conf: high}
---

# hardforks

## 1. Purpose
This component is the static, compile-time **hard-fork version schedule**: per-network tables
mapping `(major block version) → (activation height, voting threshold, approximate time)` for
mainnet, testnet, and stagenet (`hardforks.cpp:34`, `:80`, `:107`). It defines the data only — the
`hardfork_t` POD struct (`hardforks.h:34`) plus three `const` arrays and their sizes. It contains
**no executable logic**: the runtime schedule lookup (`HardFork::get` / `check` / `add`) lives in a
different component, `src/cryptonote_basic/hardfork.{h,cpp}`, which `#include`s this header
(`cryptonote_basic/hardfork.h:32`) and is seeded from these tables. Because the version returned for
a height gates nearly every version-dependent consensus rule, a wrong constant here is a
chain-split-class defect even though no code runs here.

## 2. Key files & symbols
| file | symbol | role | path:line |
|---|---|---|---|
| hardforks.h | `struct hardfork_t` | POD: `{uint8_t version; uint64_t height; uint8_t threshold; time_t time;}` + ctor | hardforks.h:34 |
| hardforks.cpp | `mainnet_hard_forks[]` | mainnet schedule, v1..v16, heights 1..2689608 | hardforks.cpp:34 |
| hardforks.cpp | `num_mainnet_hard_forks` | `sizeof` count of mainnet table | hardforks.cpp:77 |
| hardforks.cpp | `mainnet_hard_fork_version_1_till` | last height (1009826) at which original v1 rules apply | hardforks.cpp:78 |
| hardforks.cpp | `testnet_hard_forks[]` / `num_testnet_hard_forks` / `testnet_hard_fork_version_1_till` | testnet schedule + count + v1 boundary | hardforks.cpp:80, :104, :105 |
| hardforks.cpp | `stagenet_hard_forks[]` / `num_stagenet_hard_forks` | stagenet schedule + count | hardforks.cpp:107, :128 |
| hardforks.h | `extern` declarations | export the above to consumers | hardforks.h:43–52 |

Notes on the data:
- Each row is `{ version, height, threshold, time }`; on mainnet every `threshold` is `0`
  (no fork voting — forks activate purely by scheduled height), e.g. `{ 2, 1009827, 0, 1442763710 }`
  (`hardforks.cpp:39`). The v2 comment explicitly states "No fork voting occurs for the v2 fork"
  (`hardforks.cpp:38`).
- Rows are authored in strictly increasing `version` and `height` order (mainnet v1..v16,
  `hardforks.cpp:36`–`:75`).

## 3. Public surface / entry points
No callable functions — this component exports **only data** via `extern const` declarations
(`hardforks.h:43–52`). The only "API" is reading the arrays / sizes / the `*_version_1_till`
sentinels. There are no RPC handlers, CLI commands, or constructors beyond the inline `hardfork_t`
aggregate ctor (`hardforks.h:40`). The CMake target builds a static library `hardforks`
(`CMakeLists.txt:38`) linking `version` publicly (`CMakeLists.txt:42–44`).

## 4. Inbound relations
Consumers `#include "hardforks/hardforks.h"` and read the tables:
- `cryptonote_basic/hardfork.h:32` includes the header so the `HardFork` runtime class can hold a
  `std::vector<hardfork_t> heights` (`cryptonote_basic/hardfork.h:263`) populated from these tables.
- `cryptonote_core/blockchain.cpp:46` includes it; `Blockchain::init` constructs the `HardFork`
  with the per-net v1-till boundary — `new HardFork(*db, 1, mainnet_hard_fork_version_1_till)`
  (`cryptonote_core/blockchain.cpp:313`; testnet `:311`) — then loads the schedule by iterating the
  matching table into `HardFork::add_fork` (mainnet `:332–333`, testnet `:322–323`,
  stagenet `:327–328`).
- `cryptonote_core/cryptonote_core.cpp:58` includes it; regtest builds an ad-hoc 2-entry schedule
  whose top version is taken from the last mainnet row:
  `mainnet_hard_forks[num_mainnet_hard_forks-1].version` (`cryptonote_core/cryptonote_core.cpp:664`).
- `wallet/wallet2.cpp:55` includes it; the wallet selects the per-net table+count
  (`wallet2.cpp:3466–3469`, `:6411–6414`, `:12787–12792`) to learn fork heights for tx construction
  and refresh decisions (wallet-side, not consensus enforcement).
- `cryptonote_core/tx_verification_utils.cpp:35` includes the header.

## 5. Outbound relations
- `#include "hardforks.h"` (`hardforks.cpp:29`), which itself includes only `<stdint.h>` and
  `<time.h>` (`hardforks.h:31–32`). No other Monero headers; no crypto, DB, or net dependencies.
- CMake: `target_link_libraries(hardforks PUBLIC version PRIVATE ${EXTRA_LIBRARIES})`
  (`CMakeLists.txt:42–46`). The `version` link is a build-graph edge (version stamping); this
  component calls nothing at runtime.

## 6. Key data structures
`struct hardfork_t` (`hardforks.h:34–41`) — the only owned type, and it crosses the boundary into
`HardFork::heights` (`cryptonote_basic/hardfork.h:263`):
- `uint8_t version` — the **major block version** that becomes mandatory at/after `height`. This is
  the value `HardFork::get(height)` ultimately returns and that block validation compares against.
- `uint64_t height` — first block height at which `version` is the active consensus version.
- `uint8_t threshold` — supermajority vote percentage required (0 on all mainnet rows ⇒ scheduled,
  non-voted forks). Validated `≤ 100` by the consumer (`cryptonote_basic/hardfork.cpp:88`).
- `time_t time` — approximate wall-clock activation, used only for `HardFork::get_state` "are we
  forked / need update" heuristics, not for accept/reject.

The per-net `*_version_1_till` constants (`hardforks.cpp:78`, `:105`) are the height of the last
block still under original v1 rules; they seed the `original_version_till_height` ctor argument
(`cryptonote_basic/hardfork.h:63`, used at `cryptonote_core/blockchain.cpp:313`).

## 7. Consensus reachability
**Indirectly consensus-critical; not directly reachable by attacker bytes.** The shortest path to an
accept/reject decision runs entirely through the *consumer* component:
1. `Blockchain::init` loads this static table into `HardFork::heights` via `add_fork`
   (`cryptonote_core/blockchain.cpp:332–333` → `cryptonote_basic/hardfork.cpp:73`).
2. During block handling, `get_current_hard_fork_version()` (backed by `HardFork::get_current_version`,
   `cryptonote_basic/hardfork.cpp:360`) yields the active version from these constants.
3. `Blockchain::handle_block_to_main_chain` calls `m_hardfork->check(bl)` (`cryptonote_core/blockchain.cpp:3938`),
   and `HardFork::do_check` requires `block_version == heights[current_fork_index].version`
   (`cryptonote_basic/hardfork.cpp:111`) — i.e. the table's `version` is the gate the block's
   `major_version` must match, else the block is rejected (`blockchain.cpp:3939–3942`).
4. The same version value branches dozens of version-dependent consensus rules
   (e.g. difficulty target `blockchain.cpp:1030`, miner-tx validation `:4278`, RandomX activation
   `:461`).

So the **values** in this file participate in every version-gated consensus decision, but the
*decision logic* and any *attacker-supplied input* live downstream. Nothing in `src/hardforks/`
parses, branches on, or is influenced by network/RPC/wallet input. The cap therefore applies
asymmetrically: there is no runtime attacker path *into* this component, so inflation/double_spend
are `none`; but a *source/build-time* divergence in the constants would split the chain, so
chain_split is rated on that counterfactual (see §9).

## 8. Trust boundaries & untrusted inputs
**None within this component.** Every value is a literal in a `const` array fixed at compile time
(`hardforks.cpp:34–128`). No attacker-controlled bytes (wire blob, RPC body, P2P message, wallet
file, seed) are read, parsed, or stored here. The relevant trust boundary — a block's
attacker-influenced `major_version`/`minor_version` — is crossed and checked in the consumer
(`cryptonote_basic/hardfork.cpp:118` reads `::get_block_version(block)` / `::get_block_vote(block)`),
not here. The only "input" to these constants is the source code / the build, i.e. the developer and
release-engineering trust boundary, not a runtime adversary.

## 9. Per-bug-class risk

### inflation — sev: none, like: rare, conf: med
`non_reachability:` This component holds only compile-time constants (`hardforks.cpp:34–128`) and
executes no code; no emission/supply arithmetic occurs here and no attacker input reaches it (§8).
The version value it supplies *gates* emission rules downstream, but the supply checks themselves
(miner-tx / reward validation) live in `cryptonote_core` and are evaluated there
(`cryptonote_core/blockchain.cpp:4278`). Absent any in-file enforcing check to remove, there is no
inflation path created by this component.

### double_spend — sev: none, like: rare, conf: med
`non_reachability:` No key-image, output, or spent-tracking state exists here; the file is a static
schedule (`hardforks.cpp:34`). Double-spend prevention is enforced in the DB/blockchain layer,
unreachable from these constants.

### chain_split — sev: high, like: rare, conf: med
- `attacker_input:` `none found` — there is no runtime attacker input. The "input" is a defect in
  the source constants themselves, e.g. a wrong activation `height` or `version` in
  `mainnet_hard_forks[]` (`hardforks.cpp:34–76`) or an incorrect `mainnet_hard_fork_version_1_till`
  (`hardforks.cpp:78`).
- `effect:` Because `HardFork::do_check` requires `block_version == heights[current_fork_index].version`
  (`cryptonote_basic/hardfork.cpp:111`) and `get_current_hard_fork_version` (`:360`) derives the
  active version solely from these rows, a node built with a divergent table would compute a
  different active version at some height and accept/reject blocks differently from the rest of the
  network — a consensus split (decision site `cryptonote_core/blockchain.cpp:3938–3942`).
- `enforcing_check:` `none found` *within this component* — the only structural guard is in the
  consumer: `add_fork` rejects out-of-order rows (`version`/`height`/`time` must strictly increase,
  threshold ≤ 100; `cryptonote_basic/hardfork.cpp:80–89`), which catches a *malformed* table at init
  but does **not** validate that the *values* match the rest of the network. There is no consensus
  hash / checkpoint of the schedule itself here.
- `boundary_condition:` Activation is gated by block height/version per row (`hardforks.cpp:36–75`);
  network selection (mainnet/testnet/stagenet) picks the table at
  `cryptonote_core/blockchain.cpp:308–333`. Severity is anchored to the counterfactual "if a row were
  wrong": that yields a network-wide split, hence `high`; but `like: rare` because changing these
  constants requires a source/build change, not an attacker message, and releases are reviewed.

### consensus_dos — sev: low, like: rare, conf: med
- `attacker_input:` `none found` runtime. Theoretical source-level defect: a table where the
  consumer's `add_fork` strict-ordering invariant (`cryptonote_basic/hardfork.cpp:80–87`) is
  violated would cause `add_fork` to return `false`, dropping fork rows.
- `effect:` Dropped/short schedule would make `HardFork::get` return stale versions
  (`cryptonote_basic/hardfork.cpp:347`), potentially rejecting otherwise-valid current-version blocks
  (liveness failure) — but this is a downstream consequence, not an effect realized in this file.
- `enforcing_check:` The consumer's ordering validation (`cryptonote_basic/hardfork.cpp:80–89`) is
  the guard; within `src/hardforks/` the only "check" is that the authored arrays are in fact ordered
  (`hardforks.cpp:36–76`).
- `boundary_condition:` n/a (compile-time data). Rated `low`: no attacker can supply such a table at
  runtime; it would require shipping a broken build.

### theft_keycompromise — sev: none, like: rare, conf: high
`non_reachability:` No keys, signatures, addresses, or secret material are present or referenced;
the file includes only `<stdint.h>`/`<time.h>` (`hardforks.h:31–32`) and defines numeric constants.

### privacy_leak — sev: none, like: rare, conf: high
`non_reachability:` No ring, stealth-address, amount, or output-linking data is handled here; the
component is a static numeric schedule with no I/O.

### rpc_wallet_rce_dos — sev: none, like: rare, conf: high
`non_reachability:` No RPC, wallet-file, deserialization, or daemon input surface exists in this
component; it exports `const` data only (`hardforks.cpp:34–128`) and parses nothing.

## 10. Open questions / unverified
- The cross-walk should confirm that the activation heights/versions in these tables match the
  network's actual history; that requires external/network ground truth, which is out of scope for a
  source-only map (and not consulted here).
- The strict-ordering and threshold validation that protects against a malformed schedule lives in
  `cryptonote_basic/hardfork.cpp:80–89` (`HardFork::add_fork`), **outside** this component's
  `owned_paths`. Whether that validation is sufficient (e.g. it checks ordering but not
  contiguity/gaps of version numbers) is a question for the `cryptonote_basic` (hardfork) page; this
  page only notes the dependency.
- Whether any consumer reads these tables in a way that could diverge from the `HardFork`-seeded view
  (e.g. wallet2's independent table walks at `wallet2.cpp:3466–3469`) and whether such divergence has
  consensus weight is a wallet-page question (assessed here as non-consensus, wallet-local).

## 11. Provenance
- Model: Claude Opus 4.8 (1M context).
- Passes: one structured pass — read all three files in `src/hardforks/` in full
  (`hardforks.cpp`, `hardforks.h`, `CMakeLists.txt`), then traced consumers via grep into
  `src/cryptonote_basic/hardfork.{h,cpp}`, `src/cryptonote_core/blockchain.cpp`,
  `src/cryptonote_core/cryptonote_core.cpp`, and `src/wallet/wallet2.cpp` to establish reachability.
- Files read (source, at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`): `src/hardforks/hardforks.cpp`,
  `src/hardforks/hardforks.h`, `src/hardforks/CMakeLists.txt`, `src/cryptonote_basic/hardfork.h`,
  excerpts of `src/cryptonote_basic/hardfork.cpp` (`add_fork`, `do_check`, `check`),
  excerpts of `src/cryptonote_core/blockchain.cpp` (init/check sites), and
  `src/cryptonote_core/cryptonote_core.cpp` (regtest schedule).
- Inputs read: `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`,
  `inputs/DISCLOSURE-excerpt.md`.
- Attestation: I did **NOT** read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/
  TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims derive from source code and
  in-tree comments only.
