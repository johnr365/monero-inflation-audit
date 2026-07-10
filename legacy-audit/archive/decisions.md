# archive/decisions.md - resolved strategy decisions & superseded routing banners

> Archived from BLOCKERS.md during the Cycle 25 housekeeping restructure (SIMPLIFY-PLAN.md). These are
> RESOLVED historical decisions, kept for provenance. Live routing/mode state now lives in `STATE.md`;
> open blockers in `BLOCKERS.md`. Nothing here is action-pending.

---

## Superseded EXPANSION-MODE banner (was BLOCKERS.md top, Cycle 21-24)

> ## ▶️ EXPANSION MODE (as of Cycle 21, 2026-06-06) - READ FIRST
> Human steer received: **expand the audit, don't close it.** Phase 1 (H1-H13, ledger A1-A22) closed the
> *enumerated per-mechanism* consensus surface (range, balance, CLSAG equation, key-image subgroup, version
> routing, block-money, caching) - all affirmatively sound, 0 live bugs, `FINDINGS.md` delivered. **Phase 2 =
> the depth/breadth layer:** a prioritized attack-surface backlog now lives in **`ideas/attack-angles.md`**
> (AA1-AA14, 3 tiers). The meta-learning driving it: every per-mechanism check passed, so the residual risk is
> in the **primitives, encodings, and interactions previously treated as axioms**.
>
> **Current sub-state (Cycle 24):** Phase-2 queue EXECUTING. Run-mode = controlled breadth (1 judged
> hypothesis/cycle, up to 2 independent recon sweeps). Queue progress:
> **H14/AA1 = CLOSED (C23, A23)** - key-image encoding canonical, no double-spend.
> **H15/AA3 = CORE CLOSED (C24, A24)** - deser canonical-strict (overlong varint / trailing byte / bad RCT-type
> all rejected by the shared deterministic parser; store/relay safe; parse injective). 2 RESIDUALS open ->
> NEXT: (a) variant-tag canonicality for `txin_v`/`txout_v`; (b) reachability of the lax serialize_noeof /
> serialize_base overloads + which fn parses a block's per-tx blob. Clear these, THEN ->
> **H16/AA4+AA10** (non-determinism + Lens-D fail-open sweep) -> **H17/AA5** (ring/output validity) ->
> **H18/AA2** (scalar canonicality). AA13 parked. `FINDINGS.md` = Phase-1 result, NOT final.
>
> **Loop note (updated Cycle 23):** the Phase-2 queue is actively executing - this is NOT a no-op/hold state.
> On the next fire: read this banner + `ideas/attack-angles.md` + `ideas/hypotheses.md` (the H14+ queue) + LOG.md,
> then CONTINUE the queue at the next unmined item (currently the **H15/AA3 residuals** - variant-tag canonicality
> + lax-overload/block-tx reachability; H14 closed C23, H15 core closed C24). Promote it to a
> full hypothesis entry, run up to 2 independent recon sweeps, Opus-judge, ledger it, log the cycle. PLAN.md is
> the methodology reference. NOTHING in Phase 1 (H1-H13) needs re-auditing. Keep going top-down through
> H15 -> H16 -> H17 -> H18 across cycles until the queue is exhausted or a human re-steers.

(Superseded by STATE.md's MODE / PHASE / CURSOR / QUEUE lines, Cycle 25.)

---

## RESOLVED 2026-06-06 - Strategy review: RingCT-centric inflation surface exhausted; next vector (Cycles 13-21)

## 2026-06-06 07:00 - Strategy review: RingCT-centric inflation surface is exhausted clean; confirm next vector
- Type: decision
- Context: Cycle 13. As of now ALL ranked hypotheses H1-H11 are closed and the four systematic search lenses are
  mined out: ranked-hypotheses, recency/git-delta (Lens E), spec-vs-code (Lens F BP+ transcript+batch), version-
  routing (H5), and the disclosure-shape idiom pass (Lens F pt3, A17 - no new consensus analog). 12 inflation/
  double-spend shapes closed, 0 live bugs. Both inflation pillars (range I5 + balance I6 at tx level), double-spend
  (I1/I2), verification-cache coverage, and RCT-type routing are affirmatively sound for the live CLSAG/BP+ path.
- Question / what's needed: which research vector should the next phase pursue now that the RingCT-centric surface
  is cleared? This is a genuine steering decision - I am proceeding on the unblocked default below, but flag it for
  your confirmation/redirection in the morning.
- Options seen:
  (a) **Block-level money arithmetic (H12, my default, UNBLOCKED, starting next cycle):** coinbase reward bound,
      fee summation across a block, emission/tail schedule, uint64 overflow. `checks-coverage.md` §B is still only
      "seed" - genuinely un-inventoried, consensus-critical, every-block reachable. The disclosure pass redirected
      here (amount-arithmetic is the one consensus-weighted idiom family left). RECOMMENDED FIRST.
  (b) CLSAG/MLSAG signature algebra - deeper than the key-image subgroup check (H7); the linear structure of the
      CLSAG verification equation, challenge construction, key-image generator binding.
  (c) Key-image linkability / cross-tx - whether two txs can share a spend without colliding key images.
  (d) tx_extra / serialization parse-vs-verify edges - e.g. the recently-fixed off-by-one `2eed71e57` (recent-deltas
      row 9) and whether any tx_extra/length parsing desyncs nodes or affects a consensus-relevant field.
  (e) Strategy pivot: write a DISCLOSURE-READINESS / negative-results summary (what was checked, what was affirmatively
      proven sound, with the assumption-ledger as the evidence base) - useful even with no bug, and a natural
      milestone now that the main surface is cleared.
- Recommended default: (a) now (unblocked, read-only); (e) soon as a milestone deliverable; then (b)/(d) as the next
  hypothesis-generating vectors. Proceeding with (a) next cycle unless you redirect.
- **UPDATE 2026-06-06 (Cycle 14): option (a) H12 is now DONE - block-level money conservation CLOSED clean (A18), no
  inflation; 2 non-inflation hardening notes logged.** So ALL of (a) and every ranked hypothesis H1-H12 are closed.
  The four systematic lenses are fully spent. Sharpened recommendation: do **(e) the disclosure-readiness /
  negative-results writeup** next (highest-value milestone now that the surface is cleared - it packages ledger
  A1-A18 into a reviewable deliverable). After (e), continuing the hunt REQUIRES genuinely new attack-surface
  ideation - (b) CLSAG/MLSAG algebra is the strongest fresh candidate. The next unattended cycle will default to
  starting (e) unless you redirect. **This is the key morning decision: package the negative result, or push into a
  new attack class?**
- **UPDATE 2026-06-06 (Cycle 15): option (b) CLSAG ring-sig algebra is now DONE - H13 CLOSED (A19), CLSAG verification
  sound (binds full ring + I + D + C_offset + message; corroborated by the Aumasson&Vennard audit).** This was the one
  genuine remaining audit gap (the ring-sig equation), so the (e) negative-results writeup is no longer premature and
  is now the well-justified default next move. Fresh hunting candidates that REMAIN un-audited (if you prefer to keep
  hunting over writing up): the MULTISIG signing path (`proveRctMG`/multisig key aggregation - different code from the
  single-signer verifier we audited), and stealth-address / one-time-output-key derivation edge cases. The next
  unattended cycle will DEFAULT to starting (e) the writeup unless you redirect to multisig/stealth-address.
- **UPDATE 2026-06-06 (Cycle 16): option (e) is now DELIVERED - `FINDINGS.md` written (negative result + affirmative
  soundness I1-I9 + the 2 hardening notes + coverage boundaries), and `audit/invariant-map.md` finalized (all
  invariants confirmed).** The consensus inflation/double-spend audit of this target is COMPLETE with a clean negative.
  Remaining choices for the human (no unblocked consensus-inflation hypothesis remains):
  (i) **Accept the negative result**; forward HN1/HN2 to MRL as a low-priority hardening note. RECOMMENDED.
  (ii) 100%-closure pass over the explicitly out-of-scope edges (legacy MLSAG balance-in-last-row differential vs
       MRL-0005; multisig key-aggregation path) - low expected yield for *inflation* specifically.
  (iii) Re-point the harness at a DIFFERENT target: a newer monero pin (audit the delta since this commit), or a
        different consensus component (difficulty adjustment, timestamp/median-time, block-weight/long-term-median),
        or a different protocol entirely.
  Absent steer, the next unattended fire has no remaining in-scope hypothesis to pursue and should either polish/
  HTML-render `FINDINGS.md` for your review or idle. **This is the key morning decision: accept & report, deepen the
  out-of-scope edges, or re-target.**
- **UPDATE 2026-06-06 (Cycle 17): the one unverified load-bearing claim is now VERIFIED (A20).** Legacy RCT types are
  doubly-unreachable for new inflation with ~1M-block margin (compiled hash-of-hashes covers to height 3,661,823 +
  checkpoint reorg-gate at 3,661,900; last legacy-permitted height = 2,689,607). This makes option (ii)'s MLSAG-
  deepening MOOT for inflation (no attacker-chosen legacy block can ever be accepted), and removes the last hand-waved
  step in FINDINGS.md. The audit is now AIRTIGHT for this target. Remaining strategic choices unchanged: (i) accept &
  report HN1/HN2 upstream [RECOMMENDED]; (iii) re-target a new pin/component/protocol. There is no unblocked in-scope
  inflation hypothesis left to pursue. Next unattended fire, absent steer, should HTML-render FINDINGS.md for review
  or idle.
- **RESOLVED 2026-06-06 (Cycle 21): human chose to EXPAND (neither accept-close nor re-target).** Built the
  Phase-2 attack-surface backlog `ideas/attack-angles.md` (AA1-AA14). Phase 1's clean negative stands as the
  baseline; Phase 2 drills the axiom layer (primitives/encodings/interactions). Next: human prioritizes the
  backlog, then the loop zooms in (promote AA1/AA3/AA4... to H14+ and run the cycle).
- Status: resolved (expand) - see EXPANSION MODE banner above; backlog prioritized, Phase-2 queue executing (STATE.md).
