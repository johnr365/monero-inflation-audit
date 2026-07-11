# diff-base.md — FCMP++ delta Step 0 (diff base determination + GATE)

## GATE: GO-WITH-CAVEAT

Proceed with the delta, using `BASE` (below) as the diff base and the sealed handbook as the
invariant/component reference — **but** re-anchor line citations for the 68 drifted consensus files
(listed below) against `BASE` when the regression pass touches them, and **recurse into the FCMP++
submodules** (the core crypto is outside `src/`). Reasoning and the data are below; the GO-WITH-CAVEAT
(not GO) is because the handbook baseline is 341 upstream commits *ahead* of where the fork branched,
and (not STOP) because no consensus *rule* changed across that gap.

## Pins

| role | ref | describe | date |
|---|---|---|---|
| Handbook/audit baseline | `101e607139dd26e1b58006ac1d4b9c86b8c7c418` | `v0.18.0.0-1809-g101e60713` | ~2026-06 |
| FCMP++ target (beta.2.0) | `8ed2f782517db08bd6069517b7dcc2959b816e69` | `v0.19.0.0-beta.2.0` | — |
| **BASE = diff base** (merge-base) | `230de379498039b5ca229ab80d4dd04812bb33cd` | `v0.18.0.0-1468-g230de3794` | 2026-04-20 |

`git fetch` of the fork tag confirmed the tag → commit pin exactly. `merge-base(fork, audit-pin) ==
merge-base(fork, origin/master) == BASE`, so the fork branched from monero-project master at `BASE`.

## Fork ↔ baseline relationship (the gate's crux)

- The audit pin is **NOT** an ancestor of the fork — they diverged at `BASE`.
- `fork = BASE + 120 commits` (the FCMP++/Carrot work). → **primary diff = `BASE..FORK`.**
- `audit-pin = BASE + 341 commits` of upstream master the fork does not have. → **drift confound = `BASE..PIN`.**
- So a raw `audit-pin..fork` diff would have been polluted by the reverse of 341 unrelated commits — exactly
  what Step 0 exists to prevent. **Do not diff against the audit pin.**

## Primary diff — FCMP++ changes (`BASE..FORK`, the fork's own 120 commits)

- **222 `src/` files changed.** Large, consensus-heavy — the expected high-value delta.
- **3 NEW component trees:** `src/fcmp_pp/` (C++ FFI + a Rust crate `fcmp_pp_rust/`), `src/carrot_core/`
  (16 .h / 13 .cpp), `src/carrot_impl/` (22 .h / 14 .cpp / 1 .inl).
- **Core crypto lives OUTSIDE `src/`** (a `git diff -- src/` MISSES it):
  - **CORRECTION (verified at beta.2.0 — supersedes the original submodule claim below; see
    `cross-scheme-spent-set.md`):** the FCMP++ proof crypto is **NOT** the `external/fcmp-plus-plus`
    submodule. That `.gitmodules` entry (→ `kayabaNerve/fcmp-plus-plus.git`) is **vestigial — the fork tree
    has no gitlink for it** (`git ls-tree v0.19.0.0-beta.2.0 external/` lists only gtest/mx25519/randomx/
    rapidjson/supercop). The crypto is pulled as **Cargo git deps from
    `github.com/monero-oxide/monero-oxide` @ rev `0e438aed2cce5c0ab8a935916c1a89bb0077f97f`** (crates
    `monero-fcmp-plus-plus`, `monero-fcmp-plus-plus-generators`, `full-chain-membership-proofs`,
    `generalized-bulletproofs`, `helioselene`, `ec-divisors`, `monero-ed25519`; pinned in
    `src/fcmp_pp/fcmp_pp_rust/Cargo.{toml,lock}`). Blobless clone for review at
    `$STAGING/monero-oxide`.
  - `external/mx25519` → `github.com/jeffro256/mx25519` IS a real submodule.
  - (removed: `external/miniupnp`.)
  - **The delta must recurse into monero-oxide@0e438aed** (+ mx25519), not into the absent
    `external/fcmp-plus-plus`.
- **65 consensus files touched** by FCMP++, incl. `blockchain.cpp`, `cryptonote_core.cpp`, `tx_pool.cpp`,
  `tx_verification_utils.cpp`, a new `cryptonote_tx_utils.{cpp,h}` pair, `cryptonote_format_utils.cpp`,
  `ringct/*` (7 files), `crypto/generators.{cpp,h}` (new), `crypto-ops.c`, `cryptonote_config.h`,
  `checkpoints.cpp`, `blockchain_db/*`.
- Heaviest dirs: `carrot_impl` (38), `carrot_core` (30), `wallet` (24), `fcmp_pp` (22), `crypto` (12),
  `cryptonote_core` (11), `cryptonote_protocol` (10), `cryptonote_basic` (9), `serialization` (7), `ringct` (7).

## Activation status

- FCMP++ activates at a **new hard fork, HF17** — `HF_VERSION_FCMP_PLUS_PLUS = 17` (Carrot also 17; plus new
  HF17 rules `REJECT_UNLOCK_TIME`, `REJECT_LARGE_EXTRA`, `REJECT_MANY_MINER_OUTPUTS`).
- It is a **new RCT type** `RCTTypeFcmpPlusPlus`, gated in `blockchain.cpp` via `is_rct_fcmp` /
  `get_fcmp_tx_tree_root`, with reorg/verification-ID handling for FCMP++ inputs.
- The fork's mainnet HF table adds rows 17 (height 2689609) and 18 (2689610) — **placeholder heights**
  (HF16+1/+2, placeholder timestamps), i.e. mainnet activation is **defined but not yet dated** in beta.2.0;
  testnet/stressnet activate it. → **target #2 (mixed-tx/transition) is LIVE in the code and analyzable.**

## Drift confound — `BASE..PIN` (the 341 upstream commits the fork lacks)

- 195 `src/` files changed; **68 are consensus files** — including the inflation spine (`rctSigs.cpp`,
  `rctTypes.cpp`, `bulletproofs_plus.cc`, `multiexp.cc`, `blockchain.cpp`, `tx_pool.cpp`,
  `tx_verification_utils.cpp`, `cryptonote_format_utils.cpp`, all of `lmdb/`, `serialization/*`,
  `cryptonote_protocol/*`).
- This is why the verdict is GO-WITH-**CAVEAT**: the handbook baseline (1809) is not the legacy code the fork
  forked from (1468); for these 68 files the handbook's line citations are 341 commits "ahead."

### Why this is GO-WITH-CAVEAT, not STOP

**No consensus RULE changed across the drift.** At the audit pin the mainnet HF table has exactly 16 rows;
the next hard fork is FCMP++ (HF17) itself, which exists only in the fork. HF16 has been the consensus tip
since 2022. So `BASE`(1468) and the handbook pin(1809) are **both HF16-era with identical consensus rules** —
the 341 commits were refactors / perf / wallet / tooling / p2p touches to consensus *files*, not rule
changes. Therefore the handbook's documented invariants (I1–I8, B1–B6, A1–A57) hold equally at `BASE`, and
the handbook remains a valid invariant + component-map reference. The only cost is line-citation drift for the
68 files, handled by the caveat. Component ownership is unaffected (no dir reorg in the drift).

### The caveat (carry into the regression pass)

When `invariant-regression.md` evaluates any legacy element whose enforcing symbol is in one of the 68 drifted
files, **re-anchor its `file:line` against `BASE` (or `FORK`), not the handbook pin** — the symbol may have
moved. The handbook's *reasoning* still applies; only the coordinates drift. (Recommended confirmatory step,
optional: an A44-style consensus-keyword scan over the 341 drift commits to upgrade "no rule changed" from
structural argument to verified — low expected yield given the no-HF-between argument.)

## Re-pin alternative considered (and declined for now)

The fork's dev branches carry newer-master rebases (e.g. `fcmp++-stage-backup-7-3-26`, based on a July-2026
master ≥ the audit pin, which would erase the drift). But those are **unstable dev branches, not frozen
tags**; beta.2.0 is the latest *tag*. Per the plan's frozen-consensus preference, beta.2.0 remains the right
stable target; the drift is cheaply handled by the caveat above. Revisit if a beta.3/RC tag appears with a
base ≥ the audit pin — that would upgrade the gate to clean GO.

## Scope deltas to fold back into the plan (hedges → facts)

- New components: `fcmp_pp`, `carrot_core`, `carrot_impl` (confirmed).
- Core crypto = Cargo git deps from `monero-oxide` @ `0e438aed` (NOT the vestigial `external/fcmp-plus-plus`
  submodule; correction above) + the real submodule `external/mx25519`, wrapped by
  `src/fcmp_pp/fcmp_pp_rust/` (Rust/Cargo) via FFI (`fcmp_pp_rust/fcmp++.h`). The delta MUST cover these.
- FCMP++ = HF17, RCT type `RCTTypeFcmpPlusPlus`; transition logic present (gate target #2 live).
