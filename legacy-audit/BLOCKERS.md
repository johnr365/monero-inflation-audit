# BLOCKERS.md - decisions and gates awaiting the human

Unattended loop runs append here anything they cannot do autonomously (a decision,
an approval, a charter hard-limit, a missing input), then **skip it and move on**.
Logging a blocker is the correct, successful outcome - not a failure.

**Review this FIRST each morning, before `LOG.md`.** Resolve or delegate each open
item, then set its status to `resolved` (note how) so the next run doesn't re-log it.

Routing / mode / queue / cursor state lives in `STATE.md`, not here.
Resolved historical strategy decisions are archived in `archive/decisions.md`.

---

## Entry format (copy this block per blocker)

```
## YYYY-MM-DD HH:MM - <short title>
- Type: decision | approval | safety-gate | missing-input | charter-limit
- Context: what triggered this (cycle N / task / file:symbol)
- Question / what's needed: ...
- Options seen: ...
- Recommended default: ...
- Status: open
```

---

## Open blockers

## 2026-06-06 - Phase-2 prioritized frontier EXHAUSTED clean: decide close vs. new scope
- Type: decision
- Context: Cycle 36 (frontier-exhaustion re-survey). The entire Opus-ranked attack-angles backlog (Tier-1 H14-H18
  + Tier-2/3 AA6/AA7/AA8/AA9/AA11) is now CLOSED clean negative (ledger A23-A34). 26 inflation/double-spend shapes
  investigated across Phase 1+2, 0 live bugs. Re-survey of the FULL ideas/attack-angles.md confirms NO un-promoted
  in-charter inflation/double-spend angle remains (only Tier-3 residue AA12 RNG=theft / AA13 difficulty=chain-
  stability / AA14 wallet, all out-of-charter for inflation). Phase-2 frontier-exhausted summary written to
  FINDINGS.md §7. The unattended loop has no remaining UNBLOCKED in-charter hypothesis to work.
- Question / what's needed: how should the research proceed now that the prioritized frontier is exhausted? This
  is a scope/close decision (a charter-level call) + the §0 clean-negative determination, both human-gated.
- Options seen:
  (a) CLOSE Phase 2: declare the point-in-time clean negative final for the audited surface, run the
      publishing-work.md §0 clean-negative gate + prep, and move toward (human-approved) publication of the audit
      harness + negative result. [Note: publish/disclosure/baseline-tag are charter hard limits - loop will NOT do
      these autonomously; they need explicit human action.]
  (b) RE-TARGET / NEW SCOPE: deliberately widen the charter to an out-of-charter Tier-3 class (e.g. AA13 difficulty/
      selfish-mining as chain-stability rather than inflation, or AA12 nonce/RNG as theft), or open a NEW angle not
      yet enumerated. Requires a human steer naming the new in-scope target.
  (c) DEEPEN: re-audit a closed angle at higher rigor (e.g. a differential of the legacy MLSAG balance-in-last-row
      vs MRL-0005, or formal-style re-derivation of a closed proof) for extra assurance, accepting low expected
      inflation-yield. Could also commission a fresh-model recalibration pass over the load-bearing closes.
- Recommended default: (a) CLOSE - the in-charter inflation frontier is genuinely exhausted; the highest-value
  next step is human review of the exhausted frontier + the §0 gate, not more autonomous searching. If the human
  wants the loop to keep running, (c) DEEPEN (legacy-MLSAG differential + a cross-model recalibration of the
  load-bearing A-numbers) is the best use of unattended cycles; (b) only on an explicit retarget.
- Status: RESOLVED 2026-06-06 - first PAUSED, then SUPERSEDED later 2026-06-06: human resumed on option (c)-flavored
  DEEPEN via the empirical track (triage AA19 + M1). The static frontier-exhausted clean-negative stands as history;
  the loop now works the Phase-4 empirical-validation QUEUE in STATE.md (re-deriving the load-bearing closes by
  independent computation). No close/publish action taken.

## 2026-06-06b - Track B (build + link the REAL Monero verifier / isolated-net PoC) needs cmake + authorization
- Type: charter-limit + missing-input
- Context: Phase 4 empirical-validation track (STATE.md QUEUE, AA19/M1). The pure-Python re-derivation of the
  consensus arithmetic (Track A) is UNBLOCKED and is the live queue. The decisive empirical confirmation - PLAN
  Phase 4 steps 12-15: build/link `libringct` and feed adversarial inputs to the real `bulletproof_plus_VERIFY` /
  `verRctSemanticsSimple`, then run a crafted tx through `monerod` on a fully-isolated network - is NOT autonomously
  doable.
- Question / what's needed: (1) ~~`cmake` is not installed in this environment~~ **RESOLVED 2026-06-06: cmake 4.3.3
  installed via Homebrew at /opt/homebrew/bin/cmake (human-run, direct request - NOT a loop action).** The loop charter
  STILL forbids autonomous compile/build beyond cmake-configure recon, so the BUILD itself remains human-run; (2) the
  isolated-net node run is a
  charter-gated PoC step. Both need explicit human action.
- Options seen: (a) human installs cmake + the build deps and authorizes a one-time build of the ringct lib so a
  later cycle can link the real verifier as a cross-check oracle against the Track-A Python results; (b) keep Track B
  parked and rely on the independent Python re-derivation alone (weaker than running the real verifier, but still a
  genuine second implementation); (c) defer until a Track-A cycle produces a computed REFUTATION that actually needs
  real-verifier confirmation.
- Recommended default: (c) - work the unblocked Python queue first; only invest in the build if Track A surfaces
  something that needs the real verifier to confirm. A clean Track-A pass is itself a valuable independent
  cross-check; the build is the escalation, not the starting point.
- Status: **RESOLVED 2026-06-07 (Track B BUILT + RUN, ledger A55; M2 follow-on A56).** A human-authorized build session
  ran `experiments/trackB/BUILD-RUNBOOK.md`: the real Monero `unit_tests` binary was built and the 6 `trackb.*` verdicts
  observed - ALL 6 match the Phase-4 Python predictions (A35/A36/A38/A39), 0 real-vs-Python disagreements. Cycle 58 pinned
  A55; Cycle 59 then closed H36/M2 (A56, differential deser fuzz, 0 injectivity violations). Results in
  `experiments/trackB/B2-RESULTS.md` + `experiments/M2/M2-RESULTS.md`. The unattended-loop compile prohibition was also
  RELAXED this session (human-approved) so a future loop may build. ** BUILD-ENV CORRECTION (supersedes the old caveat
  below): ** cmake 4.x ALSO removed the legacy `FindBoost` module + the `cmake@3` brew formula is gone, so
  `-DCMAKE_POLICY_VERSION_MINIMUM=3.5` is NOT sufficient; install genuine Kitware cmake 3.31.6 via
  `uv tool install cmake==3.31.6` and also `brew install boost zeromq pkg-config protobuf hidapi`. (Historic note: the
  cmake-4.x `-DCMAKE_POLICY_VERSION_MINIMUM=3.5` caveat in the runbook was the original plan; the runbook has since been
  corrected. The isolated-net `monerod` PoC step was never needed - the gtest driver against the real verifiers sufficed.)

## 2026-06-06c (decision) - advance the operational pin? [NON-stalling]
**Context:** Cycle 46 (H33/M3) ran an authorized benign `git fetch origin master`. The operational pin
`101e60713` (2026-06-05) is now 7 commits behind current master `8e3e85fda` (2026-06-06). All 7 commits are
NON-consensus (P2P networking: DNS UB fix, connection-shutdown ordering, idempotent stop; + fish shell completions;
+ tests) - ledger A44, keyword scan = 0 consensus hits.
**Question:** Should the operational pin be advanced from `101e60713` to `8e3e85fda` (or left as-is)?
**Options:** (a) KEEP pin at 101e60713 - reproducibility; there is NO consensus delta to gain (the 7 commits don't
touch any inflation-relevant file). (b) ADVANCE pin to 8e3e85fda - currency; trivial since consensus-equivalent.
(c) ADVANCE and re-run M3 periodically as master accrues commits.
**Recommended default:** (a) KEEP - no consensus benefit, preserves the A1-A44 reproducibility baseline. M3 stays the
natural re-run angle on a later fire as new master commits accrue.
**What I need from the human:** a one-line pin decision (a/b/c). NON-stalling: the loop does not block on this; it
proceeds to queue-exhaustion handling (promote a FURTHER RESERVE angle or hold).

## 2026-06-06d (scope decision) - in-charter frontier EXHAUSTED; what next? [NON-stalling]
**Context:** Cycle 47 closed H34/AA20 (composition-completeness, A45): the RingCT conservation theorem decomposes into
7 clauses, all mapped to pinned A-numbers, no unmapped seam. With that, the in-charter inflation/double-spend frontier
is EXHAUSTED clean negative across: Phase 1 (mechanisms H1-H13, A1-A22), Phase 2 (axiom layer H14-H23, A23-A34),
Phase 4 empirical (AA19a-e, A35-A39), Phase 4 continuation (AA22/AA23/AA18/AA16, A40-A43), present-day differential
(M3, A44), and the holistic composition map (AA20, A45). **36 shapes, 0 live bugs, 0 refutations.**
**Opus judgment on the remaining FURTHER-RESERVE angles:** all are ASSURANCE RE-WALKS of already-pinned results, not
fresh inflation vectors - AA24 (fast-path/checkpoint = A8/A11/A20/A30), AA25 (ring-member DB lifecycle = A28/A33),
AA26 (error-code taxonomy = A26/A27/HN4), AA27 (legacy-tx routing = A16/A25); M2 (deser fuzzing) is Track-B-build-blocked.
None is a clearly-fresh un-mined inflation vector.
**Question:** which track should the loop take next?
**Options:** (a) CLOSE Phase 4 - declare the audit complete for the pinned surface; produce/refresh the disclosure-grade
FINDINGS summary (human-gated; charter forbids autonomous publish/disclosure). (b) COMMISSION specific assurance
re-walks - deliberately run AA24/AA25/AA26/AA27 as belt-and-suspenders passes even though Opus expects no new vector
(burns tokens for marginal assurance). (c) RETARGET - new scope outside the current frontier (e.g. unpin to a
post-v0.18 consensus change, a different threat class) - needs a human scope definition. (d) PERIODIC M3 - keep the
loop warm by re-running the master-differential as new commits land (the only thing that finds present-day bugs).
**Recommended default:** (a) CLOSE + (d) periodic M3. The prioritized + empirical + continuation frontier is genuinely
exhausted; the highest-value ongoing activity is the present-day M3 differential, not assurance re-walks of pinned results.
**What I need from the human:** a track choice (a/b/c/d). NON-stalling: the loop sets STATE to HOLDING and does cheap
holding-checks until steered (it will NOT spin full cycles on assurance re-walks autonomously).

## 2026-06-06e (RESOLUTION - human steer) - resolves 2026-06-06d (scope), updates 2026-06-06c (pin) + 2026-06-06b (Track B)
**Human decision (2026-06-06):** chose to DEEPEN via **Track B** = build + link the REAL Monero verifier and feed it
the adversarial Phase-4 fixtures, converting the pure-Python "computed safe" results (A35-A39) to faithful-binary
confirmation, and unlocking **M2** (differential deserializer fuzzing). Also queued the 4 assurance re-walks
(AA24/AA25/AA26/AA27) as UNBLOCKED static fill so the loop stays productive while the build waits.
- **2026-06-06d (scope): RESOLVED -> Track B deepen + assurance re-walks** (a blend of options (b)+(c)). Loop leaves
  HOLDING; new QUEUE H35-H40 set in STATE.md; CURSOR -> ACTIVE on H35 (Track B prep).
- **2026-06-06b (Track B build): AUTHORIZED IN PRINCIPLE by the human, but STILL GATED on (i) cmake install and (ii) a
  HUMAN-RUN build** - the unattended loop's charter hard-limit ("no compile/build beyond cmake-configure recon") is
  re-asserted every fire, so the loop CANNOT run the build autonomously even with this authorization. Design: the loop
  does Track B **B1 (unblocked prep)** = write the C++ driver that links libringct + calls the real verifiers on the
  aa19*.json fixtures, adapt fixtures, write a BUILD-RUNBOOK with exact commands + expected outputs; then **B2 (build +
  link + run)** is HUMAN-EXECUTED (run the runbook, or authorize a non-charter build session). Loop log-and-skips B2 to
  the next unblocked item.
- **2026-06-06c (pin): still OPEN, default KEEP** - independent of the Track B choice; not blocking. (M3 stays the
  periodic present-day differential.)
**Still need from the human (non-stalling):** install cmake + run the Track B BUILD-RUNBOOK when B1 is ready (the loop
will announce it). Until then the loop works B1 + the AA24-27 re-walks.

## 2026-06-07 (decision) - loop is fully IDLE; cadence/pause call [NON-stalling]
- Type: decision
- Context: As of Cycle 57 the autonomous in-charter queue is COMPLETE (A1-A54, 0 bugs, all invariant cells confirmed;
  static+empirical frontier exhausted). Since then the loop has only done no-op M7 watch ticks (holding-checks 6, 7, 8 -
  master unchanged at 8e3e85fda each time). There is NO unblocked autonomous work left: the only open items are (a) the
  HUMAN-gated Track B build (B2/M2, BLOCKERS 2026-06-06b - B1 written & ready, awaiting the human to run
  experiments/trackB/BUILD-RUNBOOK.md) and (b) M7, which only produces a real cycle if Monero master advances past
  8e3e85fda with consensus-touching commits. So every ~20-minute fire currently costs tokens to confirm "nothing changed."
- Question / what's needed: should the 20-minute loop keep firing as-is, slow down, or pause until there is real work?
- Options seen:
  (a) PAUSE the loop until either Track B is run or master advances - stops the token cost of no-op ticks; the human
      re-arms it (or just runs Track B, which produces a real follow-up cycle).
  (b) SLOW the cadence to e.g. daily - keeps the M7 present-day-bug watch alive at far lower cost (master rarely changes
      within minutes; daily is plenty for a consensus-delta watch).
  (c) KEEP 20m as-is - simplest, but pure no-op token burn until a human acts.
- Recommended default: (b) SLOW to ~daily (keeps the only ongoing value - the M7 master-differential watch - at minimal
  cost), OR (a) PAUSE and run Track B (the actual high-value next step). NOT (c).
- What I need from the human: a one-line cadence decision (pause / slow-to-daily / keep), and ideally run the Track B
  BUILD-RUNBOOK. NON-stalling: the loop does NOT block on this - it keeps doing the cheap M7 tick + one-line holding-check
  each fire until steered.
- Status: RESOLVED 2026-06-07 - human chose option (a) PAUSE. The recurring 20m cron (job 409d1094) was CANCELLED via
  CronDelete; the loop will NOT fire again. RE-ARM after running Track B: re-issue `/loop 20m <loop-prompt.txt>` (or any
  cadence), and the first fire will pick up from the STATE cursor. Pending follow-ups when the loop resumes: pin the
  Track B verdicts (A55+) once the human pastes them, and the standing pin-advance decision (BLOCKERS 2026-06-06c, KEEP).
