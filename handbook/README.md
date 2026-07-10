# AI Codebase Handbook — Monero `src/`

A component-first map of the Monero source tree, built to sit **orthogonal** to a threat-model-first
inflation audit: where the audit indexes code by which anti-inflation property a symbol enforces, this
handbook indexes the codebase **as an artifact** — every `src/` module, its purpose, its relations, and
a risk label for *all* critical bug classes — so the two axes can be cross-walked.

## Baseline pin (load-bearing)

Everything here is pinned to commit `101e607139dd26e1b58006ac1d4b9c86b8c7c418`, which
`git describe` resolves to `v0.18.0.0-1809-g101e60713` — an upstream `master` snapshot **1809 commits
past** the `v0.18.0.0` release tag. It is **not** the `v0.18.0.0` release; do not call it that. A
downstream FCMP++ delta plan depends on this map being built against this exact baseline.

## What this is — and is NOT (framing guard)

This handbook is a **coverage map and second axis**, **not a proof of correctness**. It shows where
attacker-controlled bytes can reach a consensus decision, where risk concentrates, and where an audit
did or did not look — and it guides follow-up. It does **not** prove the absence of bugs in any
component. Because it is AI-authored from source, it may carry shallow call-graph errors, over-broad
severity, or brittle line citations (mitigated, not eliminated, by the schema/citation/contamination
checks). A `med`/`high` cell means "this is where to look," not "a bug exists"; a `none` cell means
"no source-visible path was found here," not "provably safe." Severity is anchored to a consistent
counterfactual — *the impact if this specific enforcing check were absent* — not to the labeller's
residual unease.

## Build method — blind-from-code, then cross-walk

For the coverage cross-walk to be a trustworthy yardstick, the map had to be built **blind**: the
page-building agents read **source + in-tree comments only**, firewalled from the existing audit
artifacts (`FINDINGS.md`, `audit/`, `ideas/`, `LOG`/`STATE`/`BLOCKERS`/`PLAN`, `TRIAGE-*`,
`experiments/`, `repro/`, the `gpt-5.5-retest/` tree) **and** from the cryptographic research papers
(which encode threat models the blind premise excludes). The handbook was authored in an isolated
staging tree, contamination-scanned, and **git-committed before** any audit artifact was read — the
commit timestamp is the integrity anchor. The firewall is **behavioral/detective**, not an OS sandbox:
the forbidden files stayed on the same filesystem; the contamination scan and the commit-seal are the
actual controls. The cross-walk (`crosswalk/`, produced in a later phase) is the only part that reads
the audit.

## Granularity

One page per `src/` subdir (module breadth). The **8 consensus-critical** subdirs — `cryptonote_core`,
`ringct`, `cryptonote_basic`, `blockchain_db` (merged with `lmdb`), `serialization`, `crypto`,
`hardforks`, `checkpoints` — plus the loose-files page `_src-root` (the **9th deep** page; holds
`cryptonote_config.h` with `MONEY_SUPPLY` and the emission constants) are **deep**: they drill to
file/function/symbol/line and carry a symbol annex in `deep/` (except `_src-root`). The other 18
components are **shallow** (module breadth only).

## How to read it

- **`index.md`** — master table: one row per component with the per-bug-class risk heatmap, plus a
  roll-up. Start here.
- **`components/*.md`** — 27 component pages (26 subdir + `_src-root`). Each has YAML front-matter
  (machine-extractable labels: `owned_paths`, `depth`, `consensus_critical`, 7 risk classes) and fixed
  second-level sections: Purpose, Key files & symbols, Public surface, Inbound/Outbound relations, Key data
  structures, Consensus reachability, Trust boundaries, **Per-bug-class risk** (each non-`none` label
  justified with cited `attacker_input → effect`, `enforcing_check`, `boundary_condition`), Open
  questions, Provenance.
- **`deep/*.symbols.md`** — 8 symbol/line-depth annexes for the consensus-critical components:
  caller→callee call-chains down to the accept-or-reject decision, and per-symbol risk rows.
- **`relations.md`** — the module dependency edge-list (CMake `target_link_libraries` + cross-component
  `#include`), mechanically extracted.
- **`component-map.json`** — the machine-readable file→component ownership manifest (the union of every
  page's `owned_paths`); every file under `src/` resolves to exactly one component. This is the bridge a
  downstream FCMP++ delta plan consumes to map changed files to legacy components.
- **`risk-taxonomy.md`** / **`page-template.md`** — the bug-class definitions/scales and the page schema
  the build followed.

## The 7 critical bug classes

`inflation` · `double_spend` · `chain_split` · `consensus_dos` · `theft_keycompromise` ·
`privacy_leak` · `rpc_wallet_rce_dos`. Out-of-charter classes (wallet/rpc/privacy/theft) are *expected*
to read as "uncovered" by an inflation-only audit — that is a feature of the cross-walk, not a defect.

## Provenance

Authored 100% by AI (Anthropic Opus orchestration + deep pages; Sonnet shallow-page fan-out), blind
from source at the pin. This is defensive research: discovery-and-disclosure only.
