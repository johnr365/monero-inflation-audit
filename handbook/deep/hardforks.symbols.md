# hardforks — deep symbol annex (cross-check pass)

> SECOND, cross-checking pass over the `src/hardforks/` data-only component. This is a
> **coverage map derived from source + in-tree comments only** at pin
> `101e607139dd26e1b58006ac1d4b9c86b8c7c418` — **not** a correctness proof. It maps how the
> compile-time hard-fork schedule tables feed the runtime `HardFork` class and reach the
> per-block consensus version gate. Citations cross the component boundary into
> `src/cryptonote_basic/hardfork.cpp` and `src/cryptonote_core/blockchain.{cpp,h}` because the
> executable logic that *consumes* these tables lives there (the tables themselves run no code).

## Scope note: this component runs no code

`src/hardforks/` exports **only `const` data** — three `hardfork_t[]` arrays, their sizes, and two
`*_version_1_till` sentinels (`hardforks.cpp:34`, `:77`, `:78`, `:80`, `:104`, `:105`, `:107`,
`:128`; `hardforks.h:34`, `:43–52`). There is **no attacker-reachable runtime input** anywhere in
this component: every value is a source literal fixed at compile time, parsed by nothing, read from
no wire/RPC/wallet/P2P surface. The only way a value here changes is a **source/build change**
(developer / release-engineering trust boundary), never an adversarial network message. All
consensus *effect* of these data is realized in downstream consumers, traced below.

---

## (1) Call-chain table — tables → HardFork seeding → version derivation → per-block consensus gate

Each row is `caller (file:line) → callee` with the property carried. Boundary `[H]` = this
component (`src/hardforks/`); `[CB]` = `src/cryptonote_basic/hardfork.cpp`; `[CC]` =
`src/cryptonote_core/blockchain.{cpp,h}`.

| # | Site (file:line) | Call / read | What flows | Boundary |
|---|---|---|---|---|
| 0 | `hardforks.cpp:34`, `:80`, `:107` | definition of `mainnet/testnet/stagenet_hard_forks[]` | the `{version,height,threshold,time}` rows — the schedule itself | `[H]` |
| 1 | `blockchain.cpp:313` | `new HardFork(*db, 1, mainnet_hard_fork_version_1_till)` (testnet `:311`; stagenet/fakechain `:309` use literal `0`, no sentinel) | seeds ctor arg `original_version=1` and `original_version_till_height` = the v1-till sentinel (`hardforks.cpp:78` / `:105`) | `[H]→[CC]→[CB]` |
| 2 | `blockchain.cpp:332–333` | `for n<num_mainnet_hard_forks: m_hardfork->add_fork(mainnet_hard_forks[n].version, .height, .threshold, .time)` (testnet `:322–323`; stagenet `:327–328`; fakechain from `test_options` `:317–318`) | every table row is copied into `HardFork::heights` | `[H]→[CC]→[CB]` |
| 3 | `hardfork.cpp:73–92` | `HardFork::add_fork(...)` pushes `hardfork_t` onto `heights` after **strict-increase** checks (version, height, time each `> back()`; `version!=0`; `threshold≤100`) | the table values become the in-memory schedule `heights`; malformed/out-of-order rows are *rejected* (returns `false`, row dropped) | `[CB]` |
| 4 | `blockchain.cpp:335` | `m_hardfork->init()` | builds initial `current_fork_index` / version window from DB + `heights` (`hardfork.cpp:168–190`) | `[CC]→[CB]` |
| 5 | `hardfork.cpp:347–358` `HardFork::get(height)` | returns `get_current_version()` for tip, else `db.get_hard_fork_version(height)` | maps a height → active major version, ultimately sourced from `heights[].version` | `[CB]` |
| 6 | `hardfork.cpp:360–364` `HardFork::get_current_version()` | `return heights[current_fork_index].version` | the **active consensus version** is literally a table `version` field | `[CB]` |
| 7 | `hardfork.cpp:366–381` `HardFork::get_ideal_version()` / `get_ideal_version(height)` | `heights.back().version` / first row with `height>=heights[n].height` | "ideal"/scheduled version used to *build* blocks and to detect future versions | `[CB]` |
| 8 | `blockchain.h:916` `get_current_hard_fork_version()` | inline `{ return m_hardfork->get_current_version(); }` | thin accessor — funnels chain step 6 into Blockchain | `[CC]` |
| 9 | `hardfork.cpp:109–119` `do_check`/`check(block)` | `do_check(::get_block_version(block), ::get_block_vote(block))`; requires `block_version == heights[current_fork_index].version && voting_version >= heights[current_fork_index].version` | compares the **block's attacker-influenced `major_version`** against the table-derived active version | `[CB]` |
| 10 | `blockchain.cpp:3937–3943` `handle_block_to_main_chain` | `hf_version = get_current_hard_fork_version(); if (!m_hardfork->check(bl)) { ...m_verifivation_failed=true; goto leave; }` | **per-block accept/reject decision** — a version mismatch rejects the block | `[CC]` |
| 11 | `blockchain.cpp:461`, `:1626–1627`, `:3590`, `:3661`, `:3717`, `:4278`, … | `m_hardfork->get_current_version()` / `get_ideal_version()` branch dozens of version-gated rules (RandomX activation `:461`, block-version stamping `:1626`, miner-tx/reward validation `~:4278`, locked-tx delta `:3717`) | the same table-derived version selects which consensus rule-set applies | `[CC]` |

**Trust-boundary crossing.** The only adversary-influenced byte in this whole chain is the block's
`major_version` / `minor_version`, read at chain step 9 via the file-local helpers
`::get_block_version` / `::get_block_vote` (`hardfork.cpp:41–55`). That byte is *checked against*
the table value; it never flows *into* the table. So the schedule constants are an
**operator/build-time input**, and the runtime gate is a one-way comparison
(`hardfork.cpp:111` ↔ block field).

---

## (2) Per-symbol / per-datum risk rows

Property column states, **in my own words**, the invariant each datum must satisfy for the network
to agree. "Attacker-reachable?" is *No* for every row in this component — there is no runtime input
path here (§ "Scope note").

| Symbol / datum (file:line) | Property it must hold (my words) | Effect if wrong (cited gate) | Attacker-reachable at runtime? |
|---|---|---|---|
| `struct hardfork_t` (`hardforks.h:34–41`) | POD layout `{uint8_t version; uint64_t height; uint8_t threshold; time_t time;}` must match what `add_fork` and `do_check` read field-by-field. | Field-order/type mismatch would feed wrong values into `add_fork` (`hardfork.cpp:73`) / `do_check` (`hardfork.cpp:111`) → wrong version gate. | No — compile-time type. |
| `mainnet_hard_forks[]` (`hardforks.cpp:34–76`, v1..v16) | For each row, `version` is the major block version mandatory **at and after** `height`; rows strictly increasing in version, height, time; all `threshold==0` (scheduled, non-voted forks). | A wrong `version`/`height` makes `get_current_version` (`hardfork.cpp:363`) return a different active version at some height; the per-block gate `do_check` (`:111`) then accepts/rejects blocks differently from peers → **network-wide chain split** (decision `blockchain.cpp:3938–3943`). | No. |
| `num_mainnet_hard_forks` (`hardforks.cpp:77`) | `sizeof`-derived count must equal the array length so the seeding loop reads every row and no past-the-end row. | Too-small ⇒ trailing forks never seeded (`blockchain.cpp:332`) ⇒ stale top version (liveness/split); too-large ⇒ OOB read. Also reused by regtest top-version pick `cryptonote_core.cpp:664` (`...[num_mainnet_hard_forks-1].version`). | No. |
| `mainnet_hard_fork_version_1_till = 1009826` (`hardforks.cpp:78`) | The last height still governed by *original* v1 rules; one below the v2 activation height `1009827` (`hardforks.cpp:39`). Seeds `original_version_till_height`. | `HardFork::get_block_version(h)` returns `original_version` (=1) for `h <= till` without a DB lookup (`hardfork.cpp:194–195`); a wrong sentinel mis-dates the v1→v2 boundary → split around that height. | No. |
| `testnet_hard_forks[]` / `num_testnet_hard_forks` / `testnet_hard_fork_version_1_till=624633` (`hardforks.cpp:80–105`) | Same invariants on the testnet schedule; sentinel one below testnet v2 height `624634` (`:85`). Note the deliberate `+86400*180` on the v5 `time` (`:90`) to suppress the update warning across a large gap — affects only `get_state` heuristics, not accept/reject. | Wrong testnet row splits *testnet* (no mainnet value impact; separate table selected by nettype at `blockchain.cpp:310,320–323`). | No. |
| `stagenet_hard_forks[]` / `num_stagenet_hard_forks` (`hardforks.cpp:107–128`) | Same invariants on the stagenet schedule. Stagenet has **no** `*_version_1_till` constant; its ctor passes literal `0` (`blockchain.cpp:308–309`) ⇒ `original_version_till_height=0`, so v1 applies only at the genesis height before the first DB-backed lookup. | Wrong stagenet row splits *stagenet* only. | No. |
| `time` field on every row (`hardforks.cpp:36–126`) | Approximate wall-clock activation; consumed only by `get_state` "are we forked / update needed" heuristics (`hardfork.cpp:326–340`), and by `add_fork`'s strict-increase ordering guard (`:85–86`). **Not** part of the accept/reject decision. | A non-increasing `time` makes `add_fork` reject the row (`:85`, returns false) ⇒ that fork silently dropped from `heights` → stale version (liveness). Wrong-but-increasing `time` only mis-tunes update warnings. | No. |
| `threshold` field (all `0` here) (`hardforks.cpp:36–126`) | Voting supermajority percent; `0` ⇒ pure scheduled activation (no vote). Must be `≤100` or `add_fork` rejects the row (`hardfork.cpp:88`). Feeds `get_voted_fork_index` threshold math `(window*threshold+99)/100` (`:318`). | With `0`, fork activates at `height` regardless of votes; a nonzero value would make activation vote-gated (different consensus behavior). | No. |
| `extern const` declarations (`hardforks.h:43–52`) | The export ABI the consumers link against (`blockchain.cpp`, `cryptonote_core.cpp`, `wallet2.cpp`, `tx_verification_utils.cpp`). | A declaration mismatching the definition is a link/ODR error caught at build, not runtime. | No. |

### Why inflation / double_spend remain `none` here
No emission, reward, supply-cap, key-image, or output state exists in `src/hardforks/`
(`hardforks.cpp:34–128` are numeric schedule literals only). The version these tables supply *gates*
emission/reward rules downstream (e.g. miner-tx validation around `blockchain.cpp:4278`), but the
supply arithmetic and the spent-tracking are evaluated in `cryptonote_core` / `blockchain_db`, with
no in-file check here to remove. There is no source-only path from these constants to creating XMR
or respending an output; the realizable consensus-class effect of a wrong datum is a **chain split**
(version-gate divergence), not an inflation/double-spend.

---

## Cross-check vs breadth page (`out/components/hardforks.md`)

Verified the breadth page's call-chain and citations against source; concur on substance. Findings:

- **Concur** — all key citations re-verified at the pin: ctor seeding `blockchain.cpp:311/313`
  (and stagenet/fakechain literal-`0` ctor at `:308–309`), table-load loops `:322–323` / `:327–328`
  / `:332–333`, `add_fork` strict-ordering guard `hardfork.cpp:80–89`, `do_check` equality gate
  `:111`, `get_current_version` `:360–363`, and the per-block accept/reject site
  `blockchain.cpp:3937–3943`. The `get_current_hard_fork_version()` accessor resolves to
  `m_hardfork->get_current_version()` at `blockchain.h:916` (breadth page references it via
  `:360`; confirmed the inline wrapper too).
- **Concur** — the breadth page's risk vector (chain_split `high`/`rare`, consensus_dos `low`,
  inflation/double_spend/theft/privacy/rpc all `none`) is consistent with this annex; the only
  realizable consensus-class effect of a wrong datum is a version-gate split, and no runtime
  attacker input enters the component.
- **Minor (no contradiction)** — breadth §4/§7 phrase the stagenet path as seeding "via `:327–328`";
  worth making explicit (done here) that stagenet/fakechain take the **`new HardFork(*db,1,0)`**
  ctor at `:308–309` and therefore have **no `*_version_1_till` sentinel** (none is defined in
  `hardforks.cpp` for stagenet). The breadth page does note stagenet lacks the constant in §6/§9;
  this annex states the `original_version_till_height=0` consequence directly.
- **Minor (no contradiction)** — `do_check` carries a **second** clause beyond the equality the
  breadth page emphasizes: `voting_version >= heights[current_fork_index].version`
  (`hardfork.cpp:112`), i.e. the block's `minor_version`/vote must also be at least the active
  version. Both clauses are table-version-derived; this only strengthens the breadth page's "the
  table's `version` is the gate" claim. Recorded for completeness.
- **No discrepancy** affecting any risk label or the chain-split severity.

---

## Provenance
- Model: Claude Opus 4.8 (1M context). Cross-check (second) pass.
- Source read at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`: `src/hardforks/hardforks.cpp`,
  `src/hardforks/hardforks.h` (full); `src/cryptonote_basic/hardfork.cpp` (full);
  `src/cryptonote_core/blockchain.cpp` excerpts (`:300–349`, `:3925–3959`) and grep of
  version-gate call sites; `src/cryptonote_core/blockchain.h:916`.
- Cross-check input read (allowed): `out/components/hardforks.md`.
- Inputs read: `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`,
  `inputs/DISCLOSURE-excerpt.md`.
- Attestation: I did **NOT** read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/
  PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims derive from source
  code and in-tree comments only.
