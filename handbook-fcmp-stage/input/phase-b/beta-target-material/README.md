# fcmp-audit/ — FCMP++ inflation/double-spend bug-finding exercise

This folder holds **phase 3** of the research arc: the adversarial bug-finding exercise that works the
FCMP++ delta handbook's ranked inspection plan. It is the FCMP++ analogue of the legacy audit (now in
`../legacy-audit/`).

## What this is (and is not)

- **Input (already built, do not rebuild here):** the FCMP++ **delta handbook** in
  `../handbook-fcmp-delta/` — especially `inflation-inspection-plan.md` (the ranked ACTIVE targets),
  backed by `component-diff.md`, `interfaces.md`, `consensus-delta.md`, `invariant-regression.md`, and
  `cross-scheme-spent-set.md` (Target #1 = CLOSED).
- **This folder's job:** take each ACTIVE target (T2, T-ISOG, T-OXIDE-SOUND, …), inspect the real source,
  and record a **verdict per target: refuted / candidate / closed** (like the legacy 59-cycle audit).
  It does NOT re-map the fork; it cashes in the map.

## Pins & source (from the delta handbook)

- FCMP++ target: `8ed2f782517db08bd6069517b7dcc2959b816e69` = `v0.19.0.0-beta.2.0`. Diff base
  `BASE = 230de379498039b5ca229ab80d4dd04812bb33cd`. Off-tree proof crypto: `monero-oxide@0e438aed`.
- Read-only worktrees: fork at `$STAGING/monero-fcmp`; proof crypto at
  `$STAGING/monero-oxide`.

## Execution order (from inflation-inspection-plan.md)

1. **T2** — pseudoOut↔C̃ balance/commitment binding (TOP). 2. **T-ISOG** — unaudited isogeny consts.
3. consolidation: **T-DS / T-VERID / T-FAST / T-COINBASE**. 4. **T-OXIDE-SOUND** — ZK-soundness core.
5. **T-CURVETREE-DB / T-HASHTOPOINT**.

## Safety (binding — see ../DISCLOSURE.md)

Discovery-and-disclosure only. **No network execution ever** (no mainnet/testnet/stagenet/stressnet).
Phase A is static. Any Phase-B dynamic check is private/local only and gated on a build feasibility
question (`../handbook-fcmp-delta/open-questions.md`). **If any target yields a credible
inflation/double-spend candidate: STOP, log it in `BLOCKERS.md` (this folder) as a `safety-gate`, and
follow `../DISCLOSURE.md` — the human handles disclosure.**

## Files

- `BLOCKERS.md` — this exercise's decisions/gates awaiting the human (FCMP++-only; the legacy run's
  blockers stayed in `../legacy-audit/BLOCKERS.md`).
- per-target verdict notes — added as each target is worked.
