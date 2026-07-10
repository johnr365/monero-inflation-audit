# HANDOFF — Monero handbook → FCMP++ delta (Phase-A; historical entry point)

> **➡️ The active phase is now the FCMP++ bug-finding exercise. Fresh sessions should start at
> `../fcmp-audit/HANDOFF.md`.** This document covers the now-COMPLETE delta-handbook build (Phase A) and
> remains the reference for how the map was produced. Read it for context, not as the next-action guide.

Everything below is on-disk and grounded; pins/commits are exact. Charter: find + responsibly disclose an
inflation/double-spend bug in Monero (see `../README.md`, `../DISCLOSURE.md`). 100% AI-executed.

## TL;DR — where we are

Three-phase arc:
1. **Legacy AI Codebase Handbook — DONE & sealed.** Verdict **ADEQUATE** (the legacy inflation audit's
   coverage of its charter is complete, confirmed by an independent blind map).
2. **FCMP++ delta — DONE (Phase A static).** Step 0 gate=GO-WITH-CAVEAT; all deliverables built & committed
   (`50615d4`, `8cc3a31`): `cross-scheme-spent-set.md`, `component-diff.md`, `interfaces.md`,
   `consensus-delta.md`, `invariant-regression.md` (41 STILL-HOLDS / 30 NEEDS-RE-PROOF / **0 BROKEN**),
   `inflation-inspection-plan.md` (ranked), `README.md`, `open-questions.md`. **Target #1 (cross-scheme
   spent-set replay) = CLOSED/designed-out.** All 28 NEEDS-RE-PROOF elements **statically REFUTED**.
3. **FCMP++ bug-finding exercise — NEXT (this is where a fresh session starts).** Work
   `inflation-inspection-plan.md` ACTIVE targets adversarially, classifying each closed/refuted/candidate.
   The live hunt = the primitives/bindings the static refutations *assume but do not prove*: **T2**
   (pseudoOut↔C̃ balance/commitment binding across the C++↔Rust FFI, TOP), **T-ISOG** (new unaudited
   isogeny consts with a dev "double check" TODO at `crypto-ops-data.c`, genuinely un-refuted),
   **T-OXIDE-SOUND** (divisor-dlog / GBP soundness core in monero-oxide). See the plan for the full ranking.

GPT-5.5 has **COMPLETED** its independent verification of the legacy handbook (commit `74bb9cd`): verdict
**ACCEPT-WITH-CORRECTIONS** — cleared for use as the FCMP++ yardstick. It already **applied** its 2 localized
fixes (A57 checkpoint-count wording; `relations.md` edge provenance) to the handbook/ledger; **neither changes
the coverage verdict** (still 25/25 in-charter COVERED). Output: `handbook/crosswalk/gpt-5.5-targeted-verification.md`.
Nothing required before FCMP++ work — just skim it to confirm the corrections are sound.

## Key commits (all on `main`)

- `3d9e5f9` — sealed blind handbook (27 component pages + 8 deep annexes + index/relations/component-map/README)
- `acc0910` — cross-walk (matrix + verdict + gaps)
- `742792e` — finalized handbook ledger
- `906f8b2` — gap **G1** resolved → audit **A57** → verdict CONDITIONAL→**ADEQUATE**
- `74bb9cd` — GPT-5.5 handbook verification: verdict **ACCEPT-WITH-CORRECTIONS**; also applied 2 localized fixes
  (A57 checkpoint-count wording; `relations.md` provenance) — neither verdict-changing. File:
  `handbook/crosswalk/gpt-5.5-targeted-verification.md`
- `7983532` — the four planning docs committed for provenance
- `3b6878f` — FCMP++ Step 0: `handbook-fcmp-delta/diff-base.md` (gate) + this HANDOFF (latest commit)

## Pins & baseline — CRITICAL, read carefully

| role | commit | describe |
|---|---|---|
| Handbook/audit baseline | `101e607139dd26e1b58006ac1d4b9c86b8c7c418` | `v0.18.0.0-1809-g101e60713` |
| FCMP++ target (beta.2.0) | `8ed2f782517db08bd6069517b7dcc2959b816e69` | `v0.19.0.0-beta.2.0` |
| **DIFF BASE = merge-base** | `230de379498039b5ca229ab80d4dd04812bb33cd` | `v0.18.0.0-1468-g230de3794` (2026-04-20) |

- **The fork branched at BASE (1468), NOT at our handbook pin (1809).** `fork = BASE + 120` commits (the
  FCMP++ work — diff against BASE to isolate it). `audit-pin = BASE + 341` commits the fork lacks (the drift).
- **Diff FCMP++ against BASE, never against the audit pin** (a raw audit-pin↔fork diff = 341 commits of
  reverse-noise).
- The fork remote (`seraphis-migration/monero`) is already added in `monero/` as `fcmp`; tag
  `v0.19.0.0-beta.2.0` is fetched. Recompute BASE with `git -C monero merge-base 8ed2f782… 101e6071…`.
  (The proof crypto is **not** a git submodule — it's Cargo deps from `monero-oxide@0e438aed`; see the
  corrected "What FCMP++ actually is" section below.)

## Step 0 result — gate = GO-WITH-CAVEAT (full detail in `diff-base.md`)

- **Why CAVEAT not GO:** the 341-commit drift (BASE→pin) touches 68 consensus files at the *line* level.
- **Why not STOP:** no consensus *RULE* changed across the drift — the HF table has 16 rows at the pin; the
  next hard fork is FCMP++ (HF17) itself. Both BASE and pin are HF16-era. So the handbook's invariants
  (I1–I8, B1–B6, A1–A57) hold equally at the fork's base; the drift is refactor/perf/wallet noise.
- **The handling:** use the handbook as the invariant + component-map reference; for the 68 drifted consensus
  files (listed in `diff-base.md`), **re-anchor `file:line` citations against BASE/fork** when the regression
  pass touches them. Reasoning carries; coordinates get re-checked. NOT a re-pin, NOT a handbook redo.
- **Re-pin alternative declined:** newer fork dev-branches are rebased past our pin (would erase drift) but are
  unstable, not frozen tags. beta.2.0 stays the target. Revisit if a beta.3/RC tag appears. Note beta.2.0 will
  be rebased before mainnet release → a final confirmatory pass should run against the release/RC tag.

## What FCMP++ actually is (confirmed from source)

- **3 new component trees:** `src/fcmp_pp/`, `src/carrot_core/`, `src/carrot_impl/`.
- **Core proof crypto is OUTSIDE `src/`** (a `git diff -- src/` MISSES it), wrapped by a **Rust crate**
  `src/fcmp_pp/fcmp_pp_rust/` via FFI. **CORRECTION (verified at beta.2.0, see `cross-scheme-spent-set.md`):
  the proof crypto is NOT the `external/fcmp-plus-plus` submodule** — that `.gitmodules` entry (→
  `kayabaNerve/fcmp-plus-plus.git`) is **vestigial; the fork tree has no gitlink for it**. The crypto is
  pulled as **Cargo git deps from `github.com/monero-oxide/monero-oxide` @ rev
  `0e438aed2cce5c0ab8a935916c1a89bb0077f97f`** (crates `monero-fcmp-plus-plus`,
  `full-chain-membership-proofs`, `helioselene`, `ec-divisors`, …; pinned in
  `src/fcmp_pp/fcmp_pp_rust/Cargo.{toml,lock}`). `external/mx25519` (→ jeffro256) IS a real submodule. **The
  delta must recurse into monero-oxide@0e438aed** (cloned blobless at `$STAGING/monero-oxide`).
- **New hard fork HF17:** `HF_VERSION_FCMP_PLUS_PLUS = 17`, Carrot = 17, plus HF17 rules `REJECT_UNLOCK_TIME`/
  `REJECT_LARGE_EXTRA`/`REJECT_MANY_MINER_OUTPUTS`. New RCT type `RCTTypeFcmpPlusPlus`, gated via
  `is_rct_fcmp`/`get_fcmp_tx_tree_root` in `blockchain.cpp`. Mainnet HF17 height is a *placeholder* in beta.2.0
  (not yet dated) — transition/mixed-tx logic IS present and analyzable.
- Delta size: 222 `src/` files changed, 65 consensus files. Heaviest: carrot_impl, carrot_core, wallet,
  fcmp_pp, crypto, cryptonote_core, cryptonote_protocol, cryptonote_basic, ringct.

## Immediate next actions (in order)

The delta (Phase A) is DONE. The next phase is the **bug-finding exercise** on the ranked plan. Start here:

1. **Read `inflation-inspection-plan.md`** (the capstone). It splits targets into ACTIVE (rank-ordered live
   hunt) and CLOSED/RESOLVED. Then read `invariant-regression.md` for the per-element verdicts the plan folds.
2. **Work the ACTIVE targets adversarially**, top-down, classifying each closed/refuted/candidate (like the
   legacy 59-cycle audit). The static refutations already done are dispositive *on their own terms*; the value
   left is independently confirming the cross-layer bindings / unaudited primitives they assume:
   - **T2 (TOP)** — pseudoOut↔C̃ balance/commitment binding across the C++↔Rust FFI seam. Confirm the
     `pseudoOuts` the C++ balance check sums (`rctSigs.cpp:1442`) is byte-identical to the C̃ fed into
     `fcmps::Input::new` on *every* path, and that rerandomization is amount-axis-isolated.
   - **T-ISOG** — the new, unaudited isogeny/field consts with the dev `// TODO: double check these consts`
     at `crypto-ops-data.c` (`fe_a_sub_d`/`fe_a0`/`fe_ap`/`fe_msqrt2b`, added by the fork). Verify against the
     reference/spec; a wrong-but-bijective map → membership proof for a non-existent output = inflation.
   - **T-OXIDE-SOUND** — the divisor-dlog / generalized-bulletproofs soundness core in monero-oxide@0e438aed
     (largest effort; the irreducible thing every verdict assumed).
   - Then T-DS (key-image torsion gate on the Rust path), T-COINBASE, T-CURVETREE-DB, T-HASHTOPOINT.
3. **Safety:** if any target yields a credible inflation/double-spend candidate, **STOP** and follow
   `DISCLOSURE.md` (log to `fcmp-audit/BLOCKERS.md` as a `safety-gate`). Phase A is static. Phase B (empirical, local-only)
   is optional and gated on a build — see `open-questions.md`; **no public-network execution ever.**
4. **Re-validation caveat:** beta.2.0 consensus is not frozen and monero-oxide is pinned by a movable Cargo
   rev. Before any final sign-off, re-run the static binding checks against the release/RC tag.

## Environment / gotchas a fresh session needs

- **`monero/` is at the audit pin but DIRTY** (`tests/unit_tests/` has audit drivers m2/trackb). For
  pin-faithful source reads use `git show <commit>:<path>` or the **clean worktree at
  `$STAGING/monero`**. Don't trust `git status` being empty.
- **Staging lives OUTSIDE the repo at `$STAGING/`** (survives reboots): the *authoritative*
  handbook `PROGRESS.md`, plus the cross-walk generators `elements.txt` + `crosswalk_gen.py`. `handbook/PROGRESS.md`
  in the repo is a committed snapshot.
- The revised FCMP plan is `archive/fcmp-delta-plan.tmp.md` (Step-0 diff-base GATE, ranked seam targets incl. the
  cross-scheme spent-set #1, the legacy-invariant regression pass, ranking = severity × seam-proximity).
- Beware: the **legacy inflation audit** (the 59-cycle effort) now lives in **`legacy-audit/`**
  (`STATE.md`/`PLAN.md`/`LOG.md`/`FINDINGS.md`/`audit/`/`ideas/` etc.) — it is the cross-walk's input, not
  this delta's state. This HANDOFF + `handbook-fcmp-delta/` (the delta map) + `fcmp-audit/` (the bug-finding
  exercise) + the `*.tmp.md` plans are the handbook/FCMP work's state.

## Open decisions for the human steer

- Confirm **GO-WITH-CAVEAT** (recommended) vs re-pinning to a newer rebase branch.
- Design research depth: quick `WebSearch` sweep vs the thorough `deep-research` skill.
- Charter stays **inflation/double-spend only** (out-of-charter surface is ranked in `handbook/crosswalk/gaps.md`).

## Safety (always)

Discovery-and-disclosure only. Never run against mainnet/testnet/stagenet/any public FCMP++ stressnet. If a
credible inflation/double-spend candidate appears, STOP and follow `DISCLOSURE.md` (log to `fcmp-audit/BLOCKERS.md` as a
`safety-gate`, human handles disclosure). Cloning public source / web reading is zero-risk; *execution* is not.
