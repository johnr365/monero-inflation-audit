# FCMP++ Audit Final Status

**The canonical frozen summary of record** for the FCMP++ inflation/double-spend bug-finding exercise
(phase 3). `HANDOFF.md` points here for the summary; this file does not duplicate HANDOFF's live
next-actions. For the one residual blocker's full detail see `B-OXIDE-SOUND-CORE-resolution.md`.

## Summary

**Static bug-finding pass complete; no inflation/double-spend candidate found; one external
cryptographic-soundness blocker (`B-OXIDE-SOUND-CORE`) remains.**

All 9 ACTIVE targets from the ranked inspection plan were verdicted: **8 refuted / killed / designed-out
+ 1 partial kill** (T-OXIDE-SOUND — integration refuted, irreducible per-proof ZK soundness core logged
as `B-OXIDE-SOUND-CORE`). The cross-scheme spent-set replay target (#1) was previously closed/designed-out
in the delta handbook. No safety-gate (credible inflation/double-spend candidate) was raised.

## Methodology

- **100% AI-executed.** A human directed scope/priorities only; all reading, reasoning, hypothesis
  generation/ranking, and verdict-writing was done by AI. Per the workspace charter (`../README.md`).
- **Static-only.** No build, no execution against any network (mainnet/testnet/stagenet/stressnet) —
  ever. Offline finite-field arithmetic over public constants was the only computation performed (the
  two T-ISOG calculators). Cloning public source / web reading is zero-risk per `../DISCLOSURE.md`.
- Run as an autonomous `/loop` with dynamic self-pacing, working the delta handbook's
  `inflation-inspection-plan.md` target order; one verdict file per target.

## Pins

| role | value |
|---|---|
| FCMP++ target (audit subject) | `8ed2f782517db08bd6069517b7dcc2959b816e69` = `v0.19.0.0-beta.2.0` |
| diff BASE (merge-base) | `230de379498039b5ca229ab80d4dd04812bb33cd` = `v0.18.0.0-1468` |
| off-tree proof crypto | monero-oxide @ `0e438aed2cce5c0ab8a935916c1a89bb0077f97f` (Cargo git dep, NOT a submodule) |
| read-only worktrees | fork `$STAGING/monero-fcmp`; proof crypto `$STAGING/monero-oxide` |

**Caveat:** beta.2.0 consensus is **not frozen** and monero-oxide is a **movable** Cargo rev. Any final
sign-off must re-validate against the release/RC tag when one exists (see Release/RC Retest Gate).

## Commit Trail (audit provenance)

`25c9739` (9 target verdicts) → `122628b` (T-ISOG `fe_msqrt2b` closure + deep-research pinning
`B-OXIDE-SOUND-CORE`) → `c7be687` (repro-ref fix + cleanup) → `b21c231` (T-ISOG repro scripts embedded
as committed artifacts) → `e69ac5a` (pruned spent GPT-5.5 phase-1 plan) → `8201cbd` (next-steps plan) →
`0471ce7` (archived spent planning docs) → *this commit* (resolution docket + final status).

## Target Verdicts

| target | verdict | artifact | residual |
|---|---|---|---|
| Target #1 / cross-scheme spent-set | closed / designed-out | `../handbook-fcmp-delta/cross-scheme-spent-set.md` | none known |
| T2 | refuted | `T2-balance-binding.md` | proof-system soundness deferred to `B-OXIDE-SOUND-CORE` |
| T-ISOG | refuted (**6/6 constants**, `fe_msqrt2b` closed behaviorally) | `T-ISOG-isogeny-consts.md` | `torsion_check_vartime` approach lacks published academic review (fail-safe, KI-backstopped); + release/RC revalidation |
| T-DS | refuted | `T-DS-keyimage-torsion.md` | checkpoint fast path delegated to T-FAST |
| T-VERID | refuted | `T-VERID-cache-soundness.md` | release/RC revalidation |
| T-FAST | refuted | `T-FAST-checkpoint-skip.md` | honest-binary/deployment assumption |
| T-COINBASE | refuted | `T-COINBASE-leaf-commitment.md` | release/RC revalidation |
| T-OXIDE-SOUND | partial kill (integration refuted) | `T-OXIDE-SOUND-zk-core.md` | `B-OXIDE-SOUND-CORE` (ZK core) |
| T-CURVETREE-DB | refuted | `T-CURVETREE-DB-faithfulness.md` | release/RC revalidation |
| T-HASHTOPOINT | refuted / designed-out | `T-HASHTOPOINT-keyimage-generator.md` | future output variants must remain exhaustive |

## Candidate / Safety-Gate Status

**None.** No credible inflation/double-spend candidate was found; `BLOCKERS.md` records **zero**
safety-gates. The only `BLOCKERS.md` entry is `B-OXIDE-SOUND-CORE`, a `missing-input` (external evidence),
explicitly **not a bug**.

## Residual Blocker

**`B-OXIDE-SOUND-CORE`** — per-proof ZK soundness of the divisor-dlog gadget composed with Generalized
Bulletproofs + IPA. Cannot be established or refuted by source reading; every other verdict assumes this
verifier is sound. Status: **OPEN — external proof/audit evidence required.** A discharge attempt
(2026-06-22, deep-research pass #2) did **not** discharge it: (a) the Mar-2025 Cypher Stack (id=258)
MAJOR issues have **no documented resolution** — the Jun-2025 Veridise audit (VAR_Monero_250407: clean,
0 crit/high/med/low + 1 Warn + 1 Info) covers **implementation only** and *defers* divisor-dlog
soundness to the flagged Bassa notes; (c) no end-to-end composition proof exists (CCS !449 milestone 3
uncompleted). Evidence window ends Aug 2025 → future re-run targets Sept-2025→mid-2026 + the release/RC
tag. Full docket, evidence table, and per-sub-question status:
**→ `B-OXIDE-SOUND-CORE-resolution.md`** (pass detail: `research/oxide-soundness-discharge-2026-06-22.md`).
Live blocker entry: `BLOCKERS.md`. **Still not a bug; no disclosure action warranted.**

## Artifacts

- `research/oxide-soundness-literature.md` — the soundness literature status (cited; 18 sources,
  adversarially verified), evidence base for the resolution docket.
- `research/oxide-soundness-discharge-2026-06-22.md` — the discharge attempt (deep-research pass #2; 15
  primary sources, 24/25 claims verified): per-sub-question outcome, confirming `B-OXIDE-SOUND-CORE`
  stays OPEN.
- `research/tisog-repro-scripts.md` — the two T-ISOG calculators committed **verbatim** (fenced, with
  expected output): `tisog_check.py` (exact constant recompute) and `tisog_torsion.py` (behavioral
  torsion round-trip over known Ed25519 points). Both are pure finite-field arithmetic over public
  constants — no tx/proof construction, no acceptance harness, no network runner.
- Runnable copies of the two calculators are local-only in the gitignored `repro/` (DISCLOSURE policy
  unchanged); the embedded markdown copies make the audit reproducible from the committed repo.
- Per-target verdict files (one per row in Target Verdicts above).

## Release/RC Retest Gate

The audit snapshot is **not** a final release. Before any final sign-off, re-validate against the
release/RC tag + the monero-oxide rev it pins, because:
- beta.2.0 (`8ed2f78…`) consensus is **not frozen**;
- monero-oxide (`0e438aed…`) is a **movable** Cargo git rev, not a submodule pin.

This gate applies to **every** "release/RC revalidation" residual in the Target Verdicts table and to
`B-OXIDE-SOUND-CORE` sub-question (d).

## Disclosure Notes

- **No public/live-network execution** was performed (static analysis + offline arithmetic over public
  constants only).
- **No inflation/double-spend candidate is recorded; no disclosure action is warranted.**
  `B-OXIDE-SOUND-CORE` is a **known-open community/MRL** cryptographic-soundness item, **NOT a discovery
  of this project** — it requires external evidence to discharge, not a vulnerability report.
- If a credible candidate appears in later work, follow `../DISCLOSURE.md` (log a `safety-gate` in
  `BLOCKERS.md`; the human owns disclosure to the Monero Research Lab; no PoC against any network, ever).
- This project is **100% AI-executed**; any report or communication arising from it must disclose that
  up front.

## Conclusion

The FCMP++ static inflation/double-spend bug-finding pass is **complete with no candidate found**,
conditional on the per-proof proof-system verifier (`B-OXIDE-SOUND-CORE`) being cryptographically sound —
an external soundness question that is a known-open community/MRL item, not a finding of ours, and whose
discharge is a human/external task tracked in `B-OXIDE-SOUND-CORE-resolution.md`. All work is committed to
`main`.
