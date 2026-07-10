# B-OXIDE-SOUND-CORE discharge attempt — 2026-06-22 (deep-research pass #2)

Targeted follow-up to `oxide-soundness-literature.md`. Goal: try to **discharge** the three open
external sub-questions (a)/(b)/(c) of `../B-OXIDE-SOUND-CORE-resolution.md` against the public record.
Method: deep-research workflow — 5 search angles, 15 primary sources fetched, 63 claims extracted, 25
adversarially verified (3-vote, 2/3 to kill); 24 confirmed, 1 refuted. Latest primary evidence: Aug 2025.

**Bottom line: NOT discharged.** The implementation/circuit audits came back clean, but the per-proof
*soundness* concern (a) has **no documented resolution**, and the end-to-end composition proof (c)
**remains open**. `B-OXIDE-SOUND-CORE` stays OPEN — now with sharper evidence on *why*.

## (a) Divisor-dlog MAJOR issues — NO documented resolution found  🔴 [load-bearing]

- **Confirmed (3-0):** Cypher Stack's "Veridise Logarithmic Derivative Review" (MoneroResearch.info
  **id=258**, Salazar/Slaughter/Szramowski, 2025-03-14) found Bassa's proof "plausible" but with "both
  minor and **major** issues … nontrivial challenges to the validity of the approach [Eag22] … should be
  carefully addressed before considering on-chain deployment." Verbatim from the primary source.
- **Confirmed (3-0):** the reviewed artifact — Bassa's note "On the Use of Logarithmic Derivatives in
  Eagen's Proof of Sums of Points" (`repo.getmonero.org/.../VAR_Monero_Logarithmic_Derivatives_Final.pdf`)
  — is dated **2024-11-09**, i.e. it **predates** the March-2025 review. PDF metadata + raw grep: zero
  occurrences of "cypher"/"revision"/"changelog"/"2025". It is the document *being reviewed*, **not a
  response to the review**, and formalizes only the log-derivative computation — it **defers** the actual
  special-soundness argument to a separate Veridise report ("the soundness proof given in [1] … can be
  adapted").
- **NEW, confirmed (3-0):** Bassa's own note, **Section 6 "An Implicit Assumption and a Potential
  Vulnerability,"** flags a soundness-critical implicit assumption (`0 ≤ n_i < p` on divisor
  multiplicities) and a concrete attack shape: because log-derivatives reduce exponents mod p, "a
  malicious prover can replace some of the coefficients `n_i` by the corresponding negative numbers
  `−(p − n_i)` … and obtain an argument which the verifier will accept." This is the *prover's own*
  flagged potential vulnerability — independent of, and consistent with, the Cypher Stack MAJOR-issue
  concern. (In the deployed system this is the assumption the bit-decomposition/range discipline must
  enforce; it is exactly the kind of "validity of the approach" gap id=258 warned about.)
- **Confirmed (3-0):** the central result being relied on is Bassa **Theorem 1** — the protocol is
  `13kq`-out-of-`(#E(Fq))²`-special-sound, witness extractable from `13kq` accepting transcripts (k=255
  FCMP++ instantiation, from kayabaNerve's May 2024 manuscript). (One sub-claim on the exact `13kq`
  parameter carried a 2-1 dissent though the text was verified verbatim.)
- **Context (3-0):** the review was *tasked* at the MRL meeting of **2024-12-04** (issue #1119, agenda
  item 5, "Proposed"), ~3 months before publication.
- **Synthesized (absence-of-evidence, medium confidence):** across all searched primary sources, **no
  revised Bassa proof, no Cypher Stack re-review confirming resolution, and no MRL/Veridise statement**
  that the MAJOR issues were discharged before release could be found. The June-2025 Veridise audit
  *defers to* (does not re-prove) this gadget — see (b).

## (b) Veridise audit VAR_Monero_250407 — pinned; clean BUT scoped to implementation, not soundness  🔶

- **Confirmed (3-0):** **VAR_Monero_250407 (V3, 2025-06-03**, prepared for MAGIC Grants; conducted
  **Apr 7 – May 2 2025**, 12 person-weeks / 3 analysts; authors **Alp Bassa, Benjamin Sepanski, Petr
  Susil**) found **0 critical / 0 high / 0 medium / 0 low, + 1 Warning + 1 Informational**, **both Fixed
  and validated** (Warning = V-FCMP-VUL-001 "Duplicate program constructs").
  - **Refuted (0-3):** the stronger claim that it reported "0 at every level including 0 mitigated" — it
    did have the 1 Warning + 1 Info. Do not overstate it as a null audit.
- **Confirmed (3-0) — the load-bearing scope limit:** the audit covered the **implementation /
  arithmetization** of the FCMP++ membership-proof circuit (folders `circuit-abstraction`, `ec-gadgets`,
  `src`; commits `78754718`–`6dc3332b`). The **sub-circuits' soundness (incl. divisor/dlog) was NOT
  re-proven here** — Section 7.1.1: "The soundness … was established by Veridise in [3]. For further
  details we refer to [1-3]." So this audit **defers to exactly the Bassa notes that id=258 flagged** —
  it does **not** discharge (a). A clean implementation audit ≠ discharged per-proof soundness.
- **Confirmed (3-0):** a follow-on **gadgets/circuit review** (MAGIC Grants, announced **2025-08-05**)
  found the same 1 Warning + 1 Info (both addressed) and the analysts "developed soundness proofs of
  **several components** of the protocol" — explicitly **per-component, not a single end-to-end
  composition proof**. *Caveat:* it shares VAR_Monero_250407's metrics/archive URL, so it may be the
  **same engagement re-announced**, not a distinct second audit.

## (c) End-to-end composition soundness proof — does NOT exist (still open)  🔴

- **Confirmed (3-0):** CCS MR **!449** (kayabaNerve/Luke Parker, 2024-04-13, 2000 XMR) still shows
  **"Completed 0 of 9 milestones"** (active payouts ~1,351.91/2,000 XMR through May 2026, yet the
  milestone counter remains 0). **Milestone 1** = the divisor-dlog soundness proof (MAGIC/Veridise);
  **milestone 3** = "Prove the composition to be unlinkable, unforgeable, and non-malleable" — a
  **distinct, separately-tracked, still-uncompleted** deliverable. No single completed end-to-end
  composition-soundness document was found.
  - **Caveat:** "0 of 9" is a CCS payout/sign-off counter, not a measure of substantive work — the
    per-component Bassa/Veridise artifacts exist outside it. "Milestone 3 incomplete" means **no single
    signed-off end-to-end composition proof**, not "no composition work at all."

## Net effect on B-OXIDE-SOUND-CORE

| sub-q | before this pass | after this pass |
|---|---|---|
| (a) Mar-2025 MAJOR issues resolved? | unconfirmed | **OPEN — no documented resolution found; Veridise defers rather than re-proves; prover's own Section-6 vuln flag stands** |
| (b) Veridise audit findings? | unpinned | **PINNED — 0/0/0/0 + 1 Warn + 1 Info, both Fixed; but scope = implementation only, soundness deferred to (a)** |
| (c) end-to-end composition proof? | unconfirmed | **OPEN — no such document; CCS !449 milestone 3 uncompleted** |

**Conclusion:** the discharge attempt **did not** discharge `B-OXIDE-SOUND-CORE`. The clean
implementation audits do not touch the per-proof soundness gap; that gap (a) and the composition proof
(c) remain genuinely open in the public record. This **strengthens** the case for keeping the blocker
OPEN. Still **not a bug** and **not a disclosure item** — it is a known-open community/MRL soundness
question, and confirming it stays open is the expected result of a status check, not a discovery.

## Caveats / residual uncertainty (from the pass)

1. (a) is an **absence-of-evidence** finding (medium confidence) — it cannot prove no *private/unpublished*
   resolution exists; the workspace already tracks this as a human/external item.
2. **Evidence window ends Aug 2025.** Any Sept-2025 → mid-2026 development (e.g. a post-release Cypher
   Stack re-review, a milestone-3 writeup) would **not** be captured here. ← primary thing a future
   re-run should target.
3. VAR_Monero_250407 (Jun 2025) and the "gadgets/circuit review" (announced Aug 2025) may be the **same**
   engagement — sources are ambiguous.
4. Whether the Cypher Stack "address before on-chain deployment" caveat was **formally signed off by MRL
   before the FCMP++ release**, and where that decision is recorded, is unresolved — a good target for
   the release/RC retest gate.

## Sources (primary)

- Cypher Stack review (id=258): `moneroresearch.info/index.php?action=resource_RESOURCEVIEW_CORE&id=258`
- Bassa log-derivatives note: `repo.getmonero.org/-/project/54/uploads/bfe9f49326a843ef1c9466e30a5d42c8/VAR_Monero_Logarithmic_Derivatives_Final.pdf`
- Bassa dlog special-soundness proof (id=252/259): `moneroresearch.info/.../downloadAttachment&id=252&resourceId=259`
- MRL meeting #1119 (2024-12-04): `github.com/monero-project/meta/issues/1119`
- Veridise audit V3: `veridise.com/wp-content/uploads/2025/06/VAR_Monero_250407_fcmp___V3.pdf`
- Veridise archive entry: `veridise.com/audits-archive/company/monero-research-lab/magic-grants-monero-fcmp-2025-06-03/`
- MagicGrants gadgets/circuit announcement (2025-08-05): `magicgrants.org/2025/08/05/Veridise-Gadgets-Circuit`
- CCS !449 / proposal: `repo.getmonero.org/monero-project/ccs-proposals/-/merge_requests/449` ; `ccs.getmonero.org/proposals/fcmp++-research.html`
