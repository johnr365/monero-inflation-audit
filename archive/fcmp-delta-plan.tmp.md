# Plan: FCMP++ Delta Handbook And Inflation Inspection Map

## Summary

Create this only after the current Monero AI handbook is completed and sealed (it is: verdict ADEQUATE,
commits `3d9e5f9`/`acc0910`/`906f8b2`). The FCMP++ deliverable is a **delta document, not a second full
handbook**: it compares the FCMP++/Carrot fork against the sealed legacy handbook baseline, identifies where
new code interfaces with legacy consensus and wallet paths, and turns those deltas into an
inflation/double-spend inspection plan. The highest-value bugs in a fork this size live **at the seams**
(legacy↔FCMP++ boundaries, the migration/transition window, and removed legacy checks), so the method is
built to drive straight at those.

Baseline inputs:
- **Legacy baseline** = the sealed handbook for Monero pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
  (`v0.18.0.0-1809-g101e60713`). NOTE this is the handbook/audit baseline; it is **not** assumed to be the
  commit the FCMP++ fork branched from — Step 0 below verifies that empirically and quantifies any drift.
- **FCMP++/Carrot source pin** = default `seraphis-migration/monero` tag `v0.19.0.0-beta.2.0` / commit
  `8ed2f782517db08bd6069517b7dcc2959b816e69`. **Prefer the most recent tag whose CONSENSUS RULES ARE FROZEN
  (release-candidate / release) over an early beta** — beta consensus can still move, and analyzing a moving
  target wastes effort. If a frozen-consensus tag exists when work begins, re-pin to it and record the exact
  tag/commit plus whether its consensus is considered stable.
- **No live-network execution.** Never run against Monero mainnet, testnet, stagenet, or any public FCMP++
  stressnet. Any dynamic testing is private/local only and follows `DISCLOSURE.md`.

## Key Deliverables

A separate directory `handbook-fcmp-delta/` (sibling to `handbook/`; this delta is deliberately **not** blind
— it reads the legacy handbook by design — so it carries no seal):

- `README.md`: both pins, the Step-0 diff base, methodology, safety limits, how to read the delta.
- `diff-base.md`: the merge-base determination and noise measurement from Step 0 (the foundation everything
  else rests on).
- `component-diff.md`: per-component summary of changed / added / removed / **moved** / behaviorally
  re-routed code, with each changed file mapped to a legacy component or marked new-component surface.
- `interfaces.md`: exact boundaries where FCMP++/Carrot code enters legacy code paths (the seams).
- `consensus-delta.md`: changed block/tx accept-or-reject paths, HF gates, DB migration, mempool admission,
  reorg/rollback.
- `invariant-regression.md`: the legacy-invariant regression matrix (every in-scope I/B/A classified
  STILL-HOLDS / NEEDS-RE-PROOF / BROKEN — see the cross-walk step).
- `inflation-inspection-plan.md`: ranked inspection targets (the ranking function below), each with
  component, file/symbol anchor, risk hypothesis, kill criterion, suggested local-only validation method.
- `open-questions.md`: unresolved assumptions, including build/bring-up feasibility.

## Method

Use the sealed legacy handbook as the component map, then diff FCMP++ source against the correct base by
component. Do not rebuild the whole handbook unless the fork has reorganized the code enough that component
ownership is no longer reliable (see New-component handling).

### Step 0 — establish the correct diff base FIRST, then STOP at the gate (before any other deliverable)

The audit pin and the FCMP++ tag live in **different repositories with divergent histories**; a raw two-pin
diff captures all incidental upstream drift, not the fork's intent, and would drown the FCMP++/Carrot changes
in noise. Produce `diff-base.md` and **nothing else** until the gate below passes.

**Scope note — look beyond `src/`. [CONFIRMED at beta.2.0]** The new crypto is a Rust library pulled as
**Cargo git deps from `monero-oxide` @ rev `0e438aed`** (NOT the vestigial `external/fcmp-plus-plus`
submodule — it has no gitlink; see `diff-base.md` correction) plus the real submodule `external/mx25519`,
wrapped by the C++ FFI crate `src/fcmp_pp/fcmp_pp_rust/`. So diff
`src/` **and** any other path linked into the daemon/wallet/crypto/consensus/DB/RPC builds; detect
submodule/gitlink changes and recurse into them (diff the submodule's own commits); include CMake/Cargo build
wiring in the scope so a new consensus-linked library is not missed.

1. Add the fork as a remote and fetch (with submodules): `git -C monero remote add fcmp https://github.com/seraphis-migration/monero && git -C monero fetch --recurse-submodules fcmp`.
2. Find the fork's divergence point: `BASE=$(git -C monero merge-base 8ed2f78251… <fork's tracked upstream-master tip; fallback 101e6071…>)`. Record `BASE`. Prefer the fork's own upstream ancestor; the audit pin is only a fallback second argument.
3. **Primary diff = FCMP++ tip vs BASE** over the full scope: `git -C monero diff --name-status --find-renames --submodule=diff $BASE 8ed2f78251…`. This isolates the fork's own changes.
4. **Separately** record BASE-vs-audit-pin drift: `git -C monero diff --stat 101e607139… $BASE`. Upstream drift between the handbook baseline and the fork base — benign if small, a confound if it touches consensus files.
5. **Determine FCMP++ activation status** (it bounds reachability for target #2): is FCMP++ behind a build flag, testnet-only, or scheduled as a mainnet HF in this tag? Record it — this decides whether the mixed-tx/transition target is *live* or *latent*.
6. **Measure signal** in `diff-base.md`: changed-file and **consensus-file** counts for (3) vs (4).
7. Merge-base-unavailable fallback (shallow/rewritten history): path-based recursive diff between two clean worktrees over the full scope — but record that it includes un-subtractable upstream drift and treat every change as suspect until confirmed FCMP++-intentional.

**Consensus-file set** (for the noise measurement) = the files owned by the handbook's 9 deep components —
`cryptonote_core, ringct, cryptonote_basic, blockchain_db (+lmdb), serialization, crypto, hardforks,
checkpoints` plus the `_src-root` constants (`cryptonote_config.h` etc.). Read these globs straight from
`handbook/component-map.json` rather than hand-listing them.

### Step 0 GATE — STOP and assess; this is a human decision point, not an auto-proceed

Write an explicit `GATE:` verdict at the top of `diff-base.md` and **do not create any other deliverable
(`component-diff.md`, etc.) until it reads GO or GO-WITH-CAVEAT.** Branches:

- **GO** — BASE-vs-audit-pin drift is small and touches **zero** consensus files, and the FCMP++-vs-BASE diff
  is a plausible size for a single fork (not a whole-master rebase). → Proceed; the audit pin is a clean
  baseline.
- **GO-WITH-CAVEAT** — drift is modest and touches a **bounded, enumerated** set of consensus files. → Proceed,
  but list those files in `diff-base.md`, carry them as a documented confound, and flag every legacy I/B/A
  element that cites them for **mandatory** extra scrutiny in the regression pass (their baseline reasoning may
  rest on lines that drifted).
- **STOP** — any of: drift is large or broadly touches consensus; merge-base unavailable; or the FCMP++-vs-BASE
  diff is implausibly huge (the fork was rebased onto a far-newer/older master, so the audit pin is the wrong
  baseline). → **Halt. Do not start Phase A.** Surface a re-pin decision to the human steer: either re-pin the
  handbook to `BASE` (and re-validate the handbook against it) or re-select the FCMP++ target, then re-run
  Step 0. Record the chosen resolution before resuming.

### Independence boundary (mirror the blind discipline)

- Build `component-diff.md`, `interfaces.md`, and `consensus-delta.md` from **only** the sealed handbook plus
  FCMP++ source/diffs.
- Only **after** those source-derived deltas exist do you bring in prior audit artifacts
  (`legacy-audit/audit/`, `legacy-audit/ideas/`, `legacy-audit/FINDINGS.md`) — and then in the
  **structured regression pass** below, not as vague "shaping."

### New-component handling

- FCMP++ adds whole new source trees. **[CONFIRMED at beta.2.0]** these are `src/fcmp_pp/` (C++ FFI +
  the Rust crate `fcmp_pp_rust/`), `src/carrot_core/`, and `src/carrot_impl/`, plus the off-tree Rust crypto
  (`monero-oxide@0e438aed`). These are not in the legacy `component-map.json`. For each: add a delta-component entry + a mini risk page, and extend a
  **delta-local** component map. **Do not mutate the sealed legacy `handbook/component-map.json`.**
- Track separately any consensus logic that **moved out** of a legacy component into a new one (e.g. spend
  validation migrating `ringct` → `fcmp_pp`). A move is itself a high-risk delta — never net it out as a
  deletion plus an unrelated addition.

### Carrot scope bound (keep the delta inflation-focused)

- Carrot (the new addressing/output scheme) is **in-charter only** where it affects amount commitments,
  balance, or spend authorization. Address derivation, output scanning, and view-tag/privacy mechanics are
  **out-of-charter** for inflation (same disposition the legacy handbook gave stealth addresses, FINDINGS §5).
  Record them in `component-diff.md` for completeness; do not deep-audit them.

## Primary inspection targets (ranked)

**Ranking function** for every inflation-relevant delta: rank by **semantic risk = handbook severity of the
affected legacy component (from `handbook/index.md` heatmap) × seam-proximity** (a change at a legacy↔FCMP++
boundary, or to a consensus accept/reject decision, ranks highest). **Delta size scales inspection EFFORT, not
rank** — a 3-line change to a balance/dedup/overflow check outranks a 2,000-line logging refactor. The
following seams are **mandatory top-priority targets regardless of diff size** — they are where a fork's
supply bugs historically hide:

1. **Cross-scheme spent-set continuity — de-facto inflation, hypothesis #1. → RESOLVED: CLOSED / designed-out
   (see `handbook-fcmp-delta/cross-scheme-spent-set.md`).** FCMP++ does **not** introduce a separate
   nullifier: the linking tag **IS** the legacy key image (`txin_to_key.k_image`, `L = x·Hp(O)`), written to
   the **same unified `spent_keys` LMDB table** and checked by `have_tx_keyimg_as_spent` **before** the
   RCT-type branch. The key image is invariant across schemes because the hash-to-point variant is bound to
   the output's immutable on-chain target type (legacy→biased, carrot→unbiased), `I = Hp(O)` is committed in
   the consensus curve-tree leaf and bound by the membership proof, and the verifier never recomputes `Hp(O)`.
   *Kill criterion (met):* a single shared spent-set key both schemes check at admission. Keep only a
   one-line regression assertion (`I1/I2`, `A6–A9`, `B5/B6` STILL-HOLD under nullifier=key-image semantics).
2. **Mixed-tx / HF transition window.** Can legacy ring-sig inputs and FCMP++ inputs coexist in one tx or one
   block? Is balance/commitment summed correctly across both schemes? Is the legacy ring-sig verification path
   **fully disabled** at/after the FCMP++ HF, or does reachable dead code remain? Reuse legacy lens **A32/H21**
   (activation block validated under new rules; carried-over txs re-validated).
3. **Removed-or-weakened legacy checks — mandatory pass over diff DELETIONS.** A fork removes legacy checks
   "now handled by FCMP++." Walk every **deleted** line in the high-risk components (`ringct`,
   `cryptonote_core`, `blockchain_db`, `cryptonote_basic`): for each removed check (range proof, balance
   equality, key-image dedup, overflow guard, version/type gate), confirm an **equivalent-or-stronger**
   replacement exists in the FCMP++ path. Reuse legacy lens **A11** (removed-rule regression).
4. **FCMP++ proof verification soundness** (the replacement for ring-sig spend validation): the membership
   proof binds the real on-chain output set; amount/commitment binding; batch/aggregation soundness;
   point/scalar canonicality of the new curve(s). This is the FCMP++ analog of **I3/I5/A13/A14/A19/A34**.
5. **Balance / commitment / fee / coinbase** under the new scheme — the **I6/B1/B2/B3** analog. Confirm the
   conservation equation still holds and the coinbase/emission caps are unchanged or correctly adapted.
6. **DB schema / migration / reorg** (`blockchain_db` delta): does the migration preserve the spent-set and
   output-index invariants (**A28/A46/A52**) across the upgrade, and across a reorg that spans the FCMP++ HF
   boundary?

## Cross-walk step: legacy-invariant regression pass

After the source-derived deltas are written, walk the legacy assurance set as a **regression matrix**
(`invariant-regression.md`). For each `I1–I8`, `B1–B6`, and each **CLOSED A-number** whose cited files fall in
a **changed** component:

- Does the FCMP++ change touch the symbol that enforced it?
- Does the change invalidate the element's reasoning (enforcing check moved/removed, the type it assumed is
  gone, a new tx version routes around it)?
- Classify each: **STILL-HOLDS** (cite why) | **NEEDS-RE-PROOF** (the element's reasoning no longer applies
  to the new code) | **BROKEN** (the enforcing check was removed/weakened with no replacement → candidate
  finding, escalate per DISCLOSURE.md).

Every NEEDS-RE-PROOF / BROKEN becomes a ranked inspection task. Expect the RingCT-specific elements
(`A1–A21`, `A34–A39`, `I3–I6`) to dominate NEEDS-RE-PROOF since FCMP++ changes the spend/commitment machinery
they reason about; check whether `A57` (HF schedule) gains a new version row, and whether the double-spend
elements (`I1/I2`, `A6–A9`, `B5/B6`) still bind under nullifier semantics.

## Phasing and validation feasibility

- **Phase A (static, default):** all deltas + the inspection plan are produced from source + diffs only — **no
  build required**, mirroring the legacy handbook discipline.
- **Phase B (empirical, optional, later):** a ranked inspection task may call for private/local dynamic
  validation. FCMP++ pulls in heavy new (likely Rust) crypto, so a working build is non-trivial and is its own
  scoped sub-task in `open-questions.md`, **not** a precondition for Phase A. Any dynamic test is private/local
  only per `DISCLOSURE.md` — no public network, ever. (This mirrors the audit's reason-first / Track-B-empirical-later split.)

## Test And Acceptance Criteria

The delta is complete when:
- **The Step 0 GATE was reached and recorded** in `diff-base.md` (`GO` / `GO-WITH-CAVEAT` / `STOP`), no other
  deliverable was created before it read GO/GO-WITH-CAVEAT, and any `STOP` was resolved (re-pin) before Phase A.
- **`diff-base.md` records the merge-base `BASE`**, the FCMP++ activation status, and quantifies
  BASE-vs-audit-pin drift (with consensus-file counts); the primary diff is taken against `BASE`, not a raw
  two-pin diff.
- Every changed FCMP++ source file maps to a legacy handbook component or is explicitly marked new-component
  surface (in the **delta-local** map; the sealed legacy `component-map.json` is untouched), and every
  **moved** consensus path is tracked as a move.
- Every changed consensus-reachable path has a cited legacy entry point and an FCMP++ replacement/extension
  point.
- The **removed-checks pass** (target #3) is complete over deletions in the four high-risk components.
- The **legacy-invariant regression matrix** classifies every in-scope I/B/A as STILL-HOLDS / NEEDS-RE-PROOF /
  BROKEN, with the BROKEN/NEEDS-RE-PROOF set feeding the ranked plan.
- Every inflation-relevant delta has an inspection task with: component, file/symbol anchor, risk hypothesis,
  kill criterion, suggested local-only validation method — **ordered by the ranking function**.
- The document distinguishes consensus risk from wallet/privacy/RPC-only risk (Carrot bound applied).
- No recommendation requires mainnet/testnet/stagenet/public-stressnet or any public-network execution.

## Assumptions

- The legacy handbook is sealed and ADEQUATE at pin `101e607139` (`v0.18.0.0-1809-g101e60713`); it is the
  component map and the regression baseline. **Its being the fork's diff base is NOT assumed — Step 0 verifies it.**
- FCMP++ analysis happens after the handbook seal so the handbook is a stable baseline.
- The initial FCMP++ target is `v0.19.0.0-beta.2.0`; prefer a frozen-consensus tag if one exists when work
  begins, and re-pin (recording the exact tag/commit + consensus-stability) before starting.

## Safety

This is defensive, discovery-and-disclosure research. If any inspection surfaces a credible
inflation/double-spend candidate in the FCMP++ code, **stop and follow `DISCLOSURE.md`** (private report,
local-only PoC, AI-usage disclosure, embargo). Do not run against any public network at any point.
