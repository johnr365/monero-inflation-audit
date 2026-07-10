# FCMP++ proof-system soundness — literature status (for B-OXIDE-SOUND-CORE)

Distilled from a deep-research pass (2026-06-22; 18 sources fetched, 88 claims, 25 adversarially
verified 2/3-vote, 0 refuted). Purpose: move the inflation-audit blocker `B-OXIDE-SOUND-CORE`
(per-proof ZK soundness of divisor-dlog + GBP, assumed by every other verdict) from "fully open" to
"established components cited + remaining gap pinned." This is a *literature/citation* status, not a
new proof.

**Bottom line:** the soundness stack is **partly peer-reviewed-established, partly formally-argued in
community notes, and partly genuinely still-open.** The deepest strand (the divisor-dlog argument)
has a soundness proof attempt that **Monero's own reviewers flagged with MAJOR issues "to be
addressed before on-chain deployment"** (March 2025); whether those were resolved by the
beta.2.0/mid-2026 snapshot is **not confirmed**. So `B-OXIDE-SOUND-CORE` is a *real* residual, not a
formality.

## Per-strand status

### Base Bulletproofs (IPA + arithmetic-circuit) — ESTABLISHED, peer-reviewed ✅
Inner-product argument + arithmetic-circuit protocol have perfect completeness, statistical ZK, and
computational witness-extended-emulation / soundness under the discrete-log assumption (Thm 1, Thm
4/5; forking lemma via [BCC+16]). Peer-reviewed (CRYPTO / IEEE S&P 2018). These are *arguments*
(computationally sound) — a DL break forges out-of-range proofs ⇒ undetectable inflation, but that is
the standard DL assumption.
- **Cite:** Bünz, Bootle, Boneh, Poelstra, Wuille, Maxwell, "Bulletproofs," IACR ePrint **2017/1066**.
- (The 2025 "Bulletproofs for R1CS" completeness-soundness-gap note, ePrint 2025/327, concerns a
  later R1CS variant, NOT Thm 5 — does not refute the base result.)

### Generalized Bulletproofs (the FCMP++ arithmetic-circuit system) — FORMALLY ARGUED, not peer-reviewed ⚠️
GBP (Bulletproofs + Pedersen vector commitments, the curve-trees/FCMP++ system) had **no prior
proof** ("never been proven secure"). Cypher Stack (CCS-funded) produced a standalone proof (Jan
2025): perfect SHVZK, computational witness-extended-emulation, completeness under a witness
restriction. **In doing so they found and FIXED a real provability defect** — the original design did
not admit a CWEE proof (extractor obtained a vector-commitment opening with a non-vanishing
H-component that isn't a valid witness); fix = extend generators (G,H) → (G,H,H). Self-disclaimed as
**not peer-reviewed**, "may contain errors."
- **Cite:** Cypher Stack, *Generalized Bulletproofs* security proof (github.com/cypherstack/
  generalized-bulletproofs; CCS proposal ccs.getmonero.org/proposals/cypherstack-gbp-security-proofs.html);
  corroborated by B.G. Goodell, MoneroResearch.info "Security Review – Generalized Bulletproofs" (id=236).

### Divisor / Weil-reciprocity dlog gadget (Eagen) — the crux; proof attempt with MAJOR open issues ⚠️🔴
Eagen's ECIP technique (the EC gadget; dlog "bits" deliberately **not** {0,1}-constrained, soundness
on the divisor evaluation identity, valid while multiplicities < field characteristic) is an
**un-peer-reviewed preprint** that proves only honest-verifier soundness with **no formal
special-soundness/extractor theorem**.
- **Cite (construction):** L. Eagen, "Bulletproofs++/EC IP via divisors," IACR ePrint **2022/596**
  (MoneroResearch.info id=269, "Peer reviewed: N").
A formal special-soundness proof for the FCMP++ dlog PoK gadget was later supplied (Bassa/Veridise):
`13kq`-out-of-`(#E(Fq))²`-special-sound ⇒ knowledge error ≈ `13k/q` via Attema et al. (CRYPTO 2021 /
TCC 2022). **But** a March-2025 Cypher Stack review (Salazar, Slaughter, Szramowski) found it
"plausible" yet containing "both minor and **major** issues," several of which "pose nontrivial
challenges to the validity of the approach … **should be carefully addressed before considering
on-chain deployment**," and explicitly disclaims any guarantee of correctness.
- **Cite (proof):** A. Bassa (Veridise), divisor-dlog special-soundness note, MoneroResearch.info
  id=252/259. **Cite (critical review):** Cypher Stack, "Veridise Logarithmic Derivative Review,"
  MoneroResearch.info **id=258** (2025-03-14).

### Full FCMP++ composition (curve-trees + divisor-dlog + GBP + SAL) — PENDING/FUNDED, no confirmed end-to-end proof 🔴
As of CCS MR **!449** (kayabaNerve, Apr 2024), *both* the divisor-dlog soundness proof *and* a proof
that the full composition is unlinkable/unforgeable/non-malleable were **funded milestones** ("0 of 9
completed"), i.e. **no completed composition-soundness proof existed** at proposal time. The component
notes above are partial fulfillments; an end-to-end composition-soundness document is **not confirmed
to exist**.
- **Cite:** CCS proposal MR !449 (repo.getmonero.org/.../merge_requests/449;
  ccs.getmonero.org/proposals/fcmp++-research.html).

### Audit status (mid-2026) — partially pinned 🔶
A Veridise FCMP++ audit exists — **VAR_Monero_250407** (June 2025; veridise.com/.../
VAR_Monero_250407_fcmp___V3.pdf; MagicGrants/MRL engagement) — covering cryptographic components, with
follow-on Veridise gadgets/circuit work (MagicGrants, Aug 2025). Full findings/severities and whether
any audit remains in progress at mid-2026 are **not fully pinned** by verified claims.

### Isogeny torsion-check (`torsion_check_vartime`, Ed25519↔Wei25519) — no published academic review found 🔴
None of the verified claims surfaced a published academic review of this specific optimization
(self-labeled "needs academic review" in-source; cf. monero PR #9436). **Note:** our own T-ISOG closed
the *constant correctness* (incl. `fe_msqrt2b`) behaviorally, and T-DS shows the check is fail-safe +
backstopped by the unconditional C++ KI subgroup gate — so this item is **not consensus-critical for
inflation/double-spend**, only an un-reviewed optimization.

## Remaining gap (what `B-OXIDE-SOUND-CORE` now precisely is)

1. The **divisor-dlog soundness proof's MAJOR issues** (Cypher Stack review id=258, Mar 2025) —
   resolution status by beta.2.0/mid-2026 **unconfirmed**. This is the load-bearing item.
2. **End-to-end composition soundness** (CCS !449 milestone 3) — completion/writeup **unconfirmed**.
3. **Veridise audit (June 2025)** — full findings/severity and any in-progress follow-up **not pinned**.
4. GBP + divisor proofs are **community technical notes, self-disclaimed, not peer-reviewed**.

## Caveats (from the research pass)
- Snapshots: GBP proof Jan 2025; Bassa note + critical review Mar 2025; Veridise audit Jun 2025. The
  "mid-2026" resolution state is **not** confirmed.
- Only the *base* Bulletproofs paper is peer-reviewed; all FCMP++-layer results are community notes.
- "Eagen scoped to honest-verifier soundness only" carried a 2-1 verifier vote (slightly less certain).
- The "Veridise Logarithmic Derivative Review" (id=258) was authored by *Cypher Stack* reviewers
  reviewing *Veridise*-affiliated Bassa's note — don't conflate the firms.

## Open follow-ups (could not be closed by web research)
- Veridise VAR_Monero_250407 full findings + any mid-2026 in-progress audit.
- Whether the Mar-2025 "major issues" were resolved before mainnet deployment.
- Whether a single end-to-end FCMP++ composition-soundness document now exists.
