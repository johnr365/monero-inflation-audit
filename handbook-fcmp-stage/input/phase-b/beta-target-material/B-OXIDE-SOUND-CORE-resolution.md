# B-OXIDE-SOUND-CORE Resolution

The single unresolved blocker from the FCMP++ static bug-finding pass. This is a **narrow,
evidence-grounded resolution docket** — it builds on the deep-research soundness pass already done
(`research/oxide-soundness-literature.md`), it does **not** restart a literature hunt. It tracks the
remaining *external-discharge* questions only.

Related: `BLOCKERS.md` (the live blocker entry), `T-OXIDE-SOUND-zk-core.md` (the integration verdict
that delegates here), `research/oxide-soundness-literature.md` (the cited evidence base),
`research/oxide-soundness-discharge-2026-06-22.md` (the 2026-06-22 discharge-attempt pass — see below).

## Question

Is the **per-proof cryptographic soundness** of the FCMP++ membership/spend proof established — i.e.
does the verifier provably reject a proof that does not correspond to a real, in-tree, correctly-valued
output? Concretely: the soundness of the **divisor / Weil-reciprocity discrete-log gadget** (Eagen
ECIP; `crypto/fcmps/ec-gadgets/src/dlog.rs`, bits deliberately NOT {0,1}-range-constrained) composed
with the **Generalized Bulletproofs** arithmetic-circuit proof + IPA (`crypto/generalized-bulletproofs/`).

**Why it is load-bearing:** every other FCMP++ verdict in this audit (T2, T-DS, T-VERID, T-FAST,
T-COINBASE, and T-OXIDE-SOUND strands b/c) *assumes* this per-proof verifier returns `false` on a bad
proof. Static review confirmed the gadgets are **wired as the published construction intends**
(consistent-dlog guarantee, shared-`i_blind` clone, fail-closed `Result` verifiers, deterministic
verifier-built tape) — but that is *integration correctness*, not *soundness*. Soundness cannot be
established or refuted by source reading; it requires a proof/audit cite. Hence: external discharge.

## Current Status

**OPEN — external proof/audit evidence still required. A discharge attempt (2026-06-22, deep-research
pass #2) did NOT discharge it; it sharpened and reinforced the gap.**

Not "fully open" and not a formality. Two deep-research passes have moved this from "unknown" to
"components cited, gap precisely pinned, discharge attempted and failed." The gap is real: the deepest
strand's soundness proof had **reviewer-flagged MAJOR issues "to be addressed before on-chain
deployment"** (Cypher Stack id=258, Mar-2025), and the 2026-06-22 discharge pass found **no documented
resolution** in the public record — the later Veridise audit *defers to* (does not re-prove) that
gadget, and the end-to-end composition proof remains uncompleted. This is a known-open community/MRL
item, **NOT a discovery of ours** — see Disclosure note in `FINAL-STATUS.md`.

**Discharge-attempt outcome (2026-06-22 → `research/oxide-soundness-discharge-2026-06-22.md`):**
- (a) **OPEN** — no revised Bassa proof, no Cypher Stack re-review, no MRL/Veridise statement of
  resolution found; the reviewed Bassa note predates the review (2024-11-09) and its own Section 6
  flags a concrete potential vulnerability (`−(p−n_i)` coefficient substitution). Veridise's Jun-2025
  audit Section 7.1.1 explicitly *defers* divisor-dlog soundness to the Bassa notes rather than
  re-proving it.
- (b) **PINNED / answered** — Veridise VAR_Monero_250407 (V3, 2025-06-03): 0 crit/high/med/low + 1
  Warning + 1 Info, both Fixed. **But scope = circuit implementation/arithmetization only**; soundness
  deferred to (a). A clean implementation audit does **not** discharge the per-proof soundness concern.
- (c) **OPEN** — no single end-to-end composition-soundness document exists; CCS !449 milestone 3
  ("prove the composition unlinkable/unforgeable/non-malleable") is still uncompleted ("0 of 9").
- (d) **still pending** — release/RC pin does not exist yet; evidence window of the pass ends Aug 2025.

The net is that the discharge attempt *strengthened* the case for keeping this OPEN.

## Evidence Collected

Pre-populated from `research/oxide-soundness-literature.md` (deep-research pass 2026-06-22; 18 sources,
88 claims, 25 adversarially 2/3-vote-verified, 0 refuted). **Do not re-derive — cite this.**

| Layer | Status | Cite |
|---|---|---|
| **Base Bulletproofs** (IPA + arithmetic circuit) | **Peer-reviewed, established floor** ✅. Perfect completeness, statistical ZK, computational WEE/soundness under DL (forking lemma via [BCC+16]). These are *arguments* — a DL break ⇒ undetectable inflation, but that is the standard DL assumption. | Bünz, Bootle, Boneh, Poelstra, Wuille, Maxwell, "Bulletproofs," IACR ePrint **2017/1066** (CRYPTO/IEEE S&P 2018) |
| **Generalized Bulletproofs** (the FCMP++ circuit system) | **Formally argued, NOT peer-reviewed** ⚠️. Had *no* prior proof; Cypher Stack (CCS-funded, Jan 2025) produced one and in doing so **found + fixed a real CWEE provability defect** (extractor got a vector-commitment opening with non-vanishing H-component → fix: generators (G,H)→(G,H,H)). Self-disclaimed "may contain errors." | Cypher Stack *Generalized Bulletproofs* proof (github.com/cypherstack/generalized-bulletproofs); MoneroResearch.info **id=236** (Goodell review) |
| **Divisor / Weil-reciprocity dlog gadget** (Eagen ECIP) — **the crux** | **Construction un-peer-reviewed, HV-soundness only** ⚠️. A formal special-soundness proof was later supplied (Bassa/Veridise: `13kq`-of-`(#E(Fq))²`-special-sound ⇒ knowledge error ≈ `13k/q` via Attema et al.) **BUT** Cypher Stack's **Mar-2025 review (id=258)** found it "plausible" yet with "both minor and **MAJOR** issues … nontrivial challenges to the validity of the approach … should be addressed before … on-chain deployment." 🔴 | Construction: Eagen, IACR ePrint **2022/596** (MRI id=269, "Peer reviewed: N"). Proof: Bassa, MRI **id=252/259**. Critical review: Cypher Stack, "Veridise Logarithmic Derivative Review," MRI **id=258** (2025-03-14) |
| **Full FCMP++ composition** (curve-trees + dlog + GBP + SAL) | **No confirmed end-to-end proof** 🔴. CCS MR **!449** (kayabaNerve, Apr 2024) had both the dlog soundness proof *and* the full-composition unforgeability/unlinkability proof as **funded, uncompleted milestones** ("0 of 9"). Component notes are partial fulfillments; a single end-to-end document is not confirmed to exist. | CCS MR **!449** (repo.getmonero.org/.../merge_requests/449) |
| **Audit (mid-2026)** | **Partially pinned** 🔶. A Veridise FCMP++ audit exists — **VAR_Monero_250407** (Jun 2025; MagicGrants/MRL) + follow-on Veridise gadgets/circuit work (Aug 2025). Full findings/severities and any in-progress status at mid-2026 not fully pinned. | Veridise **VAR_Monero_250407** |

## Open Sub-Questions (what external discharge still requires)

Status as of the 2026-06-22 discharge pass (`research/oxide-soundness-discharge-2026-06-22.md`). Each is
an external-confirmation question, not a static-analysis task — answerable by a human with access to
MRL/Veridise/Cypher Stack status, not by more source reading.

- **(a) [LOAD-BEARING] — STILL OPEN.** Were the Cypher Stack **Mar-2025 (id=258) MAJOR issues** in the
  divisor-dlog special-soundness proof **resolved** before the release/RC snapshot? Discharge pass found
  **no documented resolution** (no revised proof / re-review / sign-off); Veridise's Jun-2025 audit
  defers to rather than re-proves the gadget; the Bassa note's own Section 6 flags an `−(p−n_i)`
  coefficient-substitution vulnerability. This is the item the whole blocker hinges on. **Re-run target:
  Sept-2025 → mid-2026 (outside the pass's Aug-2025 evidence window).**
- **(b) — ANSWERED (does not discharge (a)).** Veridise FCMP++ audit **VAR_Monero_250407** (V3,
  2025-06-03): 0 crit/high/med/low + 1 Warning + 1 Info, both Fixed/validated; conducted Apr 7–May 2
  2025; authors Bassa/Sepanski/Susil. **Scope = circuit implementation/arithmetization only** (Section
  7.1.1 defers sub-circuit soundness to the Bassa notes). Follow-on gadgets/circuit review (announced
  2025-08-05) = same metrics, per-component proofs, possibly the same engagement re-announced.
- **(c) — STILL OPEN.** No completed **end-to-end FCMP++ composition** soundness proof exists; CCS !449
  milestone 3 ("unlinkable/unforgeable/non-malleable") is uncompleted ("0 of 9"). The per-component
  Veridise proofs exist but do not constitute a single end-to-end composition document.
- **(d) — PENDING (no pin yet).** Pin the exact **release/RC code + monero-oxide rev** the discharge
  applies to (beta.2.0 is not consensus-frozen; monero-oxide is a movable Cargo git rev — see Release/RC
  Retest Gate). Also: confirm whether MRL formally signed off the "address before on-chain deployment"
  caveat before release, and where that decision is recorded.

### Low-severity sub-item folded in here (was homeless)

- **(e) `torsion_check_vartime` lacks published academic review.** The Ed25519↔Wei25519 torsion-check
  optimization (`fcmp_pp/fcmp_pp_crypto.cpp:261-264`) is self-labeled "unvetted, needs academic review"
  (cf. monero PR #9436); the deep-research pass found **no published review** of this specific
  optimization. **NOT consensus-critical for inflation/double-spend:** our own **T-ISOG** closed the
  constant-correctness behaviorally (incl. `fe_msqrt2b`, 6/6) and **T-DS** shows the check is *fail-safe*
  and backstopped by the unconditional C++ key-image subgroup gate run on every spent-keys insert path.
  Recorded here only so it is tracked, not lost — low severity, not a blocker discharge requirement.

## Content boundaries (do not redo here)

- Do **not** re-audit T2, T-DS, T-VERID, T-FAST, T-COINBASE, T-CURVETREE-DB, T-HASHTOPOINT — all
  refuted, see their verdict files.
- Source-level **integration** correctness (shared-`i_blind`, layers/tree/lengths, fail-closed verifiers)
  is covered and **refuted** in `T-OXIDE-SOUND-zk-core.md`. This docket is about *cryptographic
  soundness evidence + final sign-off*, not the integration bindings.

## Release/RC Retest Gate

Discharge applies to a specific code state. The audit snapshot is **not** a final release:
- FCMP++ target `8ed2f782517db08bd6069517b7dcc2959b816e69` = `v0.19.0.0-beta.2.0` — **consensus NOT
  frozen**.
- Off-tree proof crypto monero-oxide @ `0e438aed2cce5c0ab8a935916c1a89bb0077f97f` — a **movable Cargo
  git rev**, not a submodule pin.

Any final sign-off on (a)–(d) must be re-confirmed against the **release/RC tag + the monero-oxide rev
it pins** once those exist.

## Conclusion

`B-OXIDE-SOUND-CORE` is the **only** unresolved item from the FCMP++ static audit and is **not a bug**
— it is a limit of static analysis: the per-proof ZK soundness of an un-peer-reviewed cryptographic
construction whose deepest strand had reviewer-flagged MAJOR open issues at the last verifiable
snapshot. It is a **known-open community/MRL soundness item**, not a discovery of this project, so it
warrants **no disclosure action** under `../DISCLOSURE.md`. Discharge is a human/external task: confirm
sub-questions (a)–(d) against the release/RC tag. Until then the FCMP++ verdict stands as: *no
inflation/double-spend candidate found via static analysis, conditional on this per-proof verifier
being sound.*
