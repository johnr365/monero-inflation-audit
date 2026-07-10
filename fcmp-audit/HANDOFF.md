# HANDOFF — FCMP++ bug-finding exercise (read this first on a fresh session)

> **Canonical summary of record: [`FINAL-STATUS.md`](FINAL-STATUS.md).** Read that first for the frozen
> verdict table, pins, commit trail, and disclosure stance. The one open residual is
> [`B-OXIDE-SOUND-CORE-resolution.md`](B-OXIDE-SOUND-CORE-resolution.md) (external evidence required, not
> a bug). This HANDOFF retains the live orientation + per-target working notes below.

Single entry point for the **bug-finding phase** (phase 3). Read this, then
`../handbook-fcmp-delta/inflation-inspection-plan.md` (the ranked plan you're executing) and this folder's
`README.md`. Charter: find + responsibly disclose an inflation/double-spend bug in Monero's FCMP++ release.
100% AI-executed. Discovery-and-disclosure only — see `../DISCLOSURE.md`.

## Where we are (the three-phase arc)

1. **Legacy handbook** — DONE/sealed (verdict ADEQUATE). In `../handbook/`.
2. **FCMP++ delta handbook** — DONE (Phase-A static map). In `../handbook-fcmp-delta/`. Produced the ranked
   inspection plan + the regression matrix (41 STILL-HOLDS / 30 NEEDS-RE-PROOF / **0 BROKEN**). Inspection
   **target #1 (cross-scheme spent-set replay) = CLOSED/designed-out** (`cross-scheme-spent-set.md`).
3. **THIS PHASE — FCMP++ bug-finding exercise. ✅ COMPLETE (2026-06-22).** All 9 ACTIVE targets have
   verdict files. **8 REFUTED/killed/designed-out + 1 PARTIAL KILL** (T-OXIDE-SOUND: integration
   refuted, irreducible ZK core → blocker `B-OXIDE-SOUND-CORE`). **No inflation/double-spend candidate
   found.** Verdict files: `T2-balance-binding.md`, `T-ISOG-isogeny-consts.md`, `T-DS-keyimage-torsion.md`,
   `T-VERID-cache-soundness.md`, `T-FAST-checkpoint-skip.md`, `T-COINBASE-leaf-commitment.md`,
   `T-OXIDE-SOUND-zk-core.md`, `T-CURVETREE-DB-faithfulness.md`, `T-HASHTOPOINT-keyimage-generator.md`.
   **Update:** T-ISOG `fe_msqrt2b` residual now CLOSED (behavioral round-trip, `repro/tisog_torsion.py`)
   → T-ISOG fully refuted, 6/6 constants verified.
   **Remaining for human:** discharge `B-OXIDE-SOUND-CORE`. A deep-research pass (done 2026-06-22,
   `research/oxide-soundness-literature.md`) pinned it down: base Bulletproofs peer-reviewed-established
   (Bünz 2017/1066); GBP + divisor-dlog soundness are self-disclaimed community notes (Cypher Stack /
   Bassa); **load-bearing gap = Cypher Stack's Mar-2025 review (id=258) flagged MAJOR issues in the
   divisor-dlog proof "to address before on-chain deployment," resolution UNCONFIRMED**, plus the
   uncompleted end-to-end composition proof (CCS !449) and unpinned Veridise audit (VAR_Monero_250407).
   Confirm those against the release/RC tag (beta.2.0 not frozen; monero-oxide movable pin).
   **PROGRESS: T2 REFUTED (`T2-balance-binding.md`); T-ISOG REFUTED-for-inflation
   (`T-ISOG-isogeny-consts.md`); T-DS REFUTED (`T-DS-keyimage-torsion.md`, KI subgroup gate runs on
   every novel-block insert path before insert, same bytes; absorbs the `fe_msqrt2b` residual).
   T-VERID REFUTED; T-FAST REFUTED; T-COINBASE REFUTED (`T-COINBASE-leaf-commitment.md`, coinbase
   leaf = verifier-recomputed zeroCommitVartime(capped plaintext amount), never outPk.mask, identical
   on live/import/migrate/query). **Consolidation pass DONE.** NEXT = T-OXIDE-SOUND (deep ZK, large
   effort — may span several loop iterations), then T-CURVETREE-DB/T-HASHTOPOINT.
   T-OXIDE-SOUND = PARTIAL KILL (`T-OXIDE-SOUND-zk-core.md`): strands (b) shared-i_blind + (c)
   layers/tree/lengths REFUTED at integration; strand (a) divisor-dlog+GBP per-proof soundness is
   irreducible → logged as blocker `B-OXIDE-SOUND-CORE` (needs MRL/academic soundness cite or formal
   audit; NOT a bug). NEXT = T-CURVETREE-DB, then T-HASHTOPOINT (last two, low residual).**

## Repo layout (after the 2026-06-22 reorg)

- `../handbook/`, `../handbook-fcmp-delta/` — the two maps (stay at root).
- `../legacy-audit/` — the legacy 59-cycle audit (its STATE/PLAN/LOG/FINDINGS/audit/ideas/etc.). Reference
  input, not this phase's state.
- `fcmp-audit/` (here) — this exercise. `README.md` (orientation), `BLOCKERS.md` (THIS phase's safety-gate
  log — the legacy one is not reused), `HANDOFF.md` (this file). **Record per-target verdicts here** (one
  file per target, e.g. `T2-balance-binding.md`).
- `../CLAUDE.md` / `../AGENTS.md` / `../DISCLOSURE.md` — shared charter/policy.

## Pins, source trees, gotchas

| role | value |
|---|---|
| FCMP++ target | `8ed2f782517db08bd6069517b7dcc2959b816e69` = `v0.19.0.0-beta.2.0` |
| diff BASE (merge-base) | `230de379498039b5ca229ab80d4dd04812bb33cd` = `v0.18.0.0-1468` |
| off-tree proof crypto | monero-oxide @ `0e438aed2cce5c0ab8a935916c1a89bb0077f97f` (Cargo git dep, NOT a submodule) |

- **Read-only worktrees (survive reboots, outside the repo):** fork at `$STAGING/monero-fcmp`
  (full files @ beta.2.0); proof crypto (blobless clone) at `$STAGING/monero-oxide` @ `0e438aed`.
  - If they're gone, recreate (cloning public source is zero-risk per DISCLOSURE; no execution):
    `git -C ../monero worktree add --detach $STAGING/monero-fcmp 8ed2f782517db08bd6069517b7dcc2959b816e69`
    and `git clone --filter=blob:none https://github.com/monero-oxide/monero-oxide $STAGING/monero-oxide && git -C $STAGING/monero-oxide checkout 0e438aed2cce5c0ab8a935916c1a89bb0077f97f`
- The in-repo `../monero/` is the audit pin and DIRTY — for FCMP++ reads use the worktrees above, or
  `git -C ../monero diff 230de379… 8ed2f782… -- <path>` for the delta.
- **Diff FCMP++ against BASE, never the audit pin** (raw audit-pin↔fork diff = 341 commits of reverse-noise).

## How to run the exercise

For each ACTIVE target, in the plan's order:
1. Pull its **anchors / risk hypothesis / kill criterion / validation method** from
   `../handbook-fcmp-delta/inflation-inspection-plan.md`.
2. Trace the real source (fork worktree + monero-oxide) end-to-end. Many targets already have a *static
   refutation* in the plan — your job is to confirm or break the **residual** it leaves (the cross-layer
   binding / unaudited primitive the refutation assumes).
3. Write a verdict file in `fcmp-audit/` (`refuted` with the proof, `closed`, or `candidate`).
4. **If a credible inflation/double-spend candidate appears: STOP.** Log it in `fcmp-audit/BLOCKERS.md` as a
   `safety-gate` and follow `../DISCLOSURE.md` — the human handles disclosure. No PoC against any network, ever.

## Execution order (9 targets, 5 steps — from the plan)

1. **T2** (TOP) — pseudoOut↔C̃ balance/commitment binding. 2. **T-ISOG** — unaudited isogeny consts.
3. consolidation: **T-DS / T-VERID / T-FAST / T-COINBASE**. 4. **T-OXIDE-SOUND** — ZK-soundness core.
5. **T-CURVETREE-DB / T-HASHTOPOINT**.

## DONE — T2 (REFUTED/killed)

See `T2-balance-binding.md`. One-source-of-truth confirmed end-to-end: balance-summed
`rv.p.pseudoOuts` bytes → `rct2pt` (pure reinterpret) → FFI → `read_partial` stores them verbatim
as C̃ → circuit `incomplete_add_pub(C̃, c_blind, C)` binds C̃ to a tree-member C with a **G-axis
(blinding) only** offset (G = Ed25519 basepoint per `FCMP_PARAMS`, not amount-H). Size guard
(`check_fcmp_pp_expanded_tx` pseudoOuts==vin==key_images) runs on BOTH single-tx and batch paths.
Residuals (a)/(b)/(c) all closed; deep gadget soundness deferred to **T-OXIDE-SOUND** (not a T2 gap).

## NEXT — consolidation pass: T-DS / T-VERID / T-FAST / T-COINBASE

Low-residual, mostly-static confirmation (batchable). Per the plan §"Suggested execution order" #3.
Each has a RESIDUAL-VERIFY in `inflation-inspection-plan.md`: T-DS = confirm the unconditional KI
subgroup gate (`cryptonote_core.cpp:1117`) gates every spent_keys-insert path on the same bytes
(also absorbs the T-ISOG `fe_msqrt2b` torsion residual); T-VERID = verID fresh-recompute/compare,
populate-after-verify, no stale-root reorg seed; T-FAST = `fast_check` only skips baked-checkpoint
historical blocks, tip always fully verified; T-COINBASE = every coinbase leaf commitment is
`zeroCommitVartime(amount)` on the capped plaintext amount on live/import/migrate paths. Then
T-OXIDE-SOUND (deep ZK), then T-CURVETREE-DB / T-HASHTOPOINT.

## DONE — T-ISOG (REFUTED for inflation): unaudited isogeny / field constants

The genuinely un-refuted primitive (NOT covered by the verdicts pass). Anchors from the plan:
`crypto/crypto-ops-data.c:42-46` — six fe constants (`fe_a_sub_d,fe_a0,fe_ap,fe_msqrt2b,fe_a_inv_3,
fe_c`) carry an unresolved `TODO: double check these consts`; consumed at
`fcmp_pp/fcmp_pp_crypto.cpp:150,162,186,212,279` (Ed↔Wei isogeny for the curve-tree leaf);
`fcmp_pp_crypto.cpp:261-264` `torsion_check_vartime` self-labeled "unvetted, needs academic review."
**Kill criterion:** independently recompute the six constants from the Ed25519↔Wei25519 isogeny
params, confirm byte-equality with `crypto-ops-data.c`, and confirm `point_to_ed_derivatives` /
`fe_ed_derivatives_to_wei_x_y` implement the correct injective map. Phase-A = derive symbolically and
compare; Phase-B (only with build) = arithmetic round-trip harness vs a reference. No network.

## (historical) START HERE — T2 (execute-ready)

**Claim to break:** an attacker balances a tx with one commitment while proving curve-tree membership of a
*different* commitment → unbalanced/forged output value = inflation. (SAL imposes no algebraic constraint on
C̃; `sal/mod.rs:339` only transcripts it.)

**Anchors (trace these end-to-end):**
- balance check: `rctSigs.cpp:1438-1442` — `equalKeys(sumPseudoOuts, sumOutpks)` (runs unconditionally for
  FCMP++ via `is_rct_bulletproof_plus`).
- `pseudoOuts` routing: `rctSigs.cpp:1466-1468` (`rv.p.pseudoOuts` → `rct2pt` → `pseudo_outs` slice).
- C̃ handling: `fcmp_pp/fcmp_pp_types.cpp:258-259` (C̃ omitted from proof bytes), `:315` (C̃ `memcpy`'d from
  `pseudo_outs` into `C_tilde`).
- FFI: `monero-oxide/ringct/fcmp++/src/lib.rs:208-216,255-263` (`read_partial` → `Input::new`).
- circuit binding: `monero-oxide/crypto/fcmps/src/circuit.rs:144-148`
  (`incomplete_add_pub(C̃, c_blind, C)` then `tuple_member_of_list`).
- size guard: `cryptonote_core/tx_verification_utils.cpp:73-74` (in `check_fcmp_pp_expanded_tx`, defined at
  `:53`; asserts `pseudoOuts.size()` == inputs).

**Already shown (static, in the plan — I6/A21/A45/B3 REFUTED):** one source of truth — the same
`pseudo_outs` bytes flow rctSigs → `C_tilde` → `Input` → circuit, which constrains `C̃ = C + c_blind·G`
against a tree member, and rerandomization is **G-axis-only** so the H-axis (amount) of C̃ equals the leaf C.
No desync path found statically.

**Residual to close (this is the actual T2 work):**
- (a) confirm `c_blind` enters on **G only** for *every* path incl. batch (`prove.cpp` rerandomize).
- (b) confirm `incomplete_add_pub` has no completeness/soundness gap at equal-x (`gadgets/mod.rs`) that lets
  `c_blind` absorb an H-component.
- (c) re-confirm no proof/batch variant lets `pseudoOuts.size()` ≠ inputs (a summed-but-unbound slot).

**Kill criterion:** prove that for every reachable verify path, the exact bytes summed by `equalKeys` are the
exact bytes constrained to a tree-member C with only a G-axis offset (H-axis/amount component of every summed
pseudoOut == that of a real in-tree commitment). If shown → T2 killed.

**Validation:** Phase-A = re-read the anchors and trace the `pseudo_outs` pointer with no transform other than
`rct2pt`/`memcpy`/`read`. Phase-B (only if build feasible, local-only, no network) = unit-harness
`incomplete_add_pub` + rerandomization on crafted points for amount-axis isolation.

## Safety & caveats (always)

- Discovery/disclosure only. Never run against mainnet/testnet/stagenet/any public FCMP++ stressnet. Cloning
  public source / web reading is zero-risk; *execution* is not. Candidate → STOP + `fcmp-audit/BLOCKERS.md`
  safety-gate + `../DISCLOSURE.md`.
- **Re-validation caveat:** beta.2.0 consensus is NOT frozen and monero-oxide is pinned by a movable Cargo
  rev. Any final sign-off must re-run against the release/RC tag when it exists.

## Key commits (all on `main`)

- `8cc3a31` — the 5 delta deliverables + README/open-questions (the map you're executing).
- `8ccd33a` — delta HANDOFF updated (Phase-A done).
- `4d4d573` — the reorg (legacy-audit/ + fcmp-audit/; refs fixed; .gitignore re-anchored). 274 pure renames,
  0 deletions — verified.
