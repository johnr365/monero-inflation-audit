# handbook-fcmp-delta — Monero FCMP++ inflation/double-spend delta

This directory is the **FCMP++ delta layer** over the sealed legacy handbook
(`$REPO/handbook/`). The legacy handbook maps Monero's
consensus components and records the anti-inflation/double-spend invariant set (I1–I8, B1–B6,
A1–A57) established by the accompanying legacy audit against the **pre-FCMP++** code. This delta determines whether each of those
invariants survives the FCMP++/Carrot release, maps the new attack surface, and produces a
ranked inspection plan for the live inflation/double-spend hunt.

**Charter (inherited).** Find and responsibly disclose an INFLATION or DOUBLE-SPEND bug in
Monero — creating XMR from nothing, or de-facto double-spending. **Defensive only.** Discovery
and responsible disclosure through the private channels in [`../DISCLOSURE.md`](../DISCLOSURE.md)
is success — never first in the public MRL Matrix channel; exploitation is out of scope. All work
is performed by AI for continuation by future AI sessions.

## Pins (both ends of the diff + the off-tree proof crypto)

| role | commit / rev | describe |
|---|---|---|
| **BASE** (diff base = merge-base) | `230de379498039b5ca229ab80d4dd04812bb33cd` | `v0.18.0.0-1468-g230de3794` (HF16-era; the commit the fork branched from) |
| **FORK** (FCMP++ target) | `8ed2f782517db08bd6069517b7dcc2959b816e69` | `v0.19.0.0-beta.2.0` (FCMP++/Carrot, HF17) |
| Legacy handbook / audit baseline | `101e607139dd26e1b58006ac1d4b9c86b8c7c418` | `v0.18.0.0-1809-g101e60713` (sealed; 341 commits *ahead* of BASE on master) |
| Off-tree Rust proof crypto | monero-oxide @ `0e438aed2cce5c0ab8a935916c1a89bb0077f97f` | crates: monero-fcmp-plus-plus, …-generators, full-chain-membership-proofs, generalized-bulletproofs, helioselene, ec-divisors, monero-ed25519 |

### Paths
- Main repo holding BOTH BASE and FORK: `$REPO/monero`
- Fork source worktree (read full files at beta.2.0): `$STAGING/monero-fcmp`
- monero-oxide proof crates (read-only clone): `$STAGING/monero-oxide`
- Legacy handbook (sealed, verdict ADEQUATE): `$REPO/handbook/`

### Diff commands (read-only)
```
# component diff BASE..FORK
git -C $REPO/monero diff --find-renames \
  230de379498039b5ca229ab80d4dd04812bb33cd 8ed2f782517db08bd6069517b7dcc2959b816e69 -- <paths>
# name-status only:  add --name-status
# deletions only:    add --diff-filter=D
```

## Step-0 diff base (why BASE, not the handbook pin)

The fork is NOT a descendant of the handbook audit pin — they diverged at BASE.
`fork = BASE + 120 commits` (the FCMP++/Carrot work) ⇒ **primary diff = `BASE..FORK`.**
`audit-pin = BASE + 341 commits` of upstream master the fork lacks ⇒ diffing against the pin
would be polluted by the reverse of 341 unrelated commits. **Gate = GO-WITH-CAVEAT:** proceed
with BASE as the diff base and the handbook as the invariant/component reference, but re-anchor
`file:line` for the 68 drifted consensus files against BASE/FORK when touched. **No consensus
RULE changed across the 341-commit drift** (BASE and the handbook pin are both HF16-era), so the
handbook's reasoning carries; only line coordinates drift. Full reasoning: `diff-base.md`.

## Methodology

1. **Step 0 — diff base + gate** (`diff-base.md`): establish BASE, confirm the fork↔baseline
   relationship, locate the off-tree crypto (monero-oxide, not the vestigial
   `external/fcmp-plus-plus` submodule), set the GO-WITH-CAVEAT gate.
2. **Target #1 gate** (`cross-scheme-spent-set.md`): decide whether cross-scheme spent-set
   replay is live. Result: **CLOSED / designed-out** — the FCMP++ linking tag IS the legacy key
   image, unified table, checked before the type branch.
3. **Delta mapping**: per-component changed/added/removed/moved code mapped to legacy handbook
   components (`component-diff.md`); function-level legacy↔FCMP++ seams (`interfaces.md`); the
   accept/reject control flow end-to-end (`consensus-delta.md`).
4. **Invariant regression** (`invariant-regression.md`): classify every legacy invariant as
   STILL-HOLDS / NEEDS-RE-PROOF / BROKEN against the delta. Result: 0 BROKEN, ~41 STILL-HOLDS,
   ~30 NEEDS-RE-PROOF (relocation/delegation, no rule removed).
5. **Adversarial verdicts**: independently re-examine every NEEDS-RE-PROOF/BROKEN element from
   source for a still-a-concern verdict. Result: all returned **REFUTED** (equivalent-or-stronger
   replacement; no enforcing check absent on a reachable consensus path). These are folded into
   the plan as RESIDUAL-VERIFY, not open re-proofs.
6. **Capstone plan** (`inflation-inspection-plan.md`): rank inspection targets by
   `semantic risk = handbook severity × seam-proximity` (size scales effort, not rank); seed
   target #1 = CLOSED, target #2 = TOP; add proof-soundness items, removed-checks findings, and
   every regression-matrix item with its adversarial verdict folded in.

## Ranking function

`semantic risk = handbook severity of the affected legacy component (index.md heatmap)
× seam-proximity (a legacy↔FCMP++ boundary or a consensus accept/reject decision ranks highest)`.
**Delta SIZE scales inspection EFFORT, not rank.**

## Safety limits (binding on every session)

- **Read-only analysis.** You MAY run `git`/`grep`/`read` over the repos above.
- **You must NOT build**, and **must NOT run any network command or any node/daemon**.
- **No execution against any network, ever.** Any Phase-B dynamic check is a local, offline,
  isolated harness ONLY, and only if a build is feasible (see `open-questions.md`); it is never a
  prerequisite for a static finding.

## Carrot scope bound

Carrot address derivation, output scanning, view-tags, Janus, and privacy mechanics are
OUT-OF-CHARTER for inflation. Carrot is in-charter ONLY where it affects amount commitments,
balance, or spend authorization. OOC surface is catalogued for completeness, not deep-audited.

## How to read this delta (suggested order)

1. `README.md` (this file) — pins, method, safety.
2. `diff-base.md` — the gate and why BASE is the diff base.
3. `cross-scheme-spent-set.md` — Target #1 (CLOSED) + the key-image binding chain.
4. `component-diff.md` — per-component delta + the cross-component inflation seam roll-up table.
5. `interfaces.md` — the function-level legacy↔FCMP++ seams (SEAM-0 … SEAM-9 + watch-points).
6. `consensus-delta.md` — the block/tx accept-or-reject control flow, TARGET #2 at the line.
7. `invariant-regression.md` — the I/B/A regression matrix (STILL-HOLDS / NEEDS-RE-PROOF).
8. **`inflation-inspection-plan.md`** — the capstone ranked target list (start the hunt here).
9. `open-questions.md` — unresolved assumptions, build/bring-up feasibility, re-validation caveats.

## Index of delta documents

| file | purpose |
|---|---|
| `README.md` | This overview: pins, Step-0 base, methodology, safety, reading order, index. |
| `diff-base.md` | Step 0: diff-base determination + GATE (GO-WITH-CAVEAT). |
| `cross-scheme-spent-set.md` | Target #1 gate — CLOSED/designed-out; key-image binding chain. |
| `component-diff.md` | BASE..FORK delta mapped onto handbook components; new-surface; seam roll-up. |
| `interfaces.md` | FCMP++/Carrot ↔ legacy consensus seams (function-level, file:line both sides). |
| `consensus-delta.md` | Block/tx accept-or-reject path delta; where each decision lives. |
| `invariant-regression.md` | Legacy I1–I8 / B1–B6 / A1–A57 regressed against the delta. |
| `inflation-inspection-plan.md` | **Capstone**: ranked inspection targets + kill criteria + validation. |
| `open-questions.md` | Unresolved assumptions, dynamic-check feasibility, beta-not-frozen caveat. |

## Current state (one line)

Step 0 + Target-#1 gate + full delta map + regression matrix + adversarial verdicts complete.
**Target #1 CLOSED; 0 BROKEN invariants; all NEEDS-RE-PROOF elements statically REFUTED.** The
live hunt is the capstone plan's ACTIVE targets, led by **T2 (pseudoOut↔C̃ balance binding)**,
**T-ISOG (unaudited isogeny constants)**, and **T-OXIDE-SOUND (divisor-dlog/GBP soundness)** —
the bindings/primitives the static refutations assume but do not themselves prove.
