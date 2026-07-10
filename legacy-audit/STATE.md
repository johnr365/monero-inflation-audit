# STATE.md - loop resume capsule (the primary startup read)
Update the CURSOR + OPEN BLOCKERS lines as the LAST step of every cycle, then commit.

MANDATORY STARTUP READS (the whole boot footprint): this file + `tail -n 120 LOG.md` + `audit/invariant-map.md`
(the per-invariant HEAD belief-state). Nothing else is required to start a cycle - NOT full LOG.md, NOT
ledger/hypotheses/checks-coverage (those are on-demand, below).

STARTUP RECONCILE (do this FIRST, before any work): cross-check the CURSOR below against that LOG tail and the
active hypothesis's status. If they disagree (e.g. the newest logged cycle already closed the cursor item),
TRUST the newest logged COMPLETED cycle, fix the CURSOR here, then continue. STATE.md is the fast path, not
infallible - one missed end-of-cycle update must not cause a redo/skip.

PIN: monero 101e607139 (v0.18.0.0-1809), detached HEAD in monero/
CROSS-MODEL MODE (non-Claude fork; see ../PORTING.md): the Phase-mode line below is the ORIGINAL Claude run's cursor.
  A second/different model should prefer VERIFY mode - re-derive a closed assumption from the pin and record
  confirm/dispute/refine in audit/cross-model-review.md (append-only, never overwrite the ledger), starting from the
  ranked audit/replay-queue.md. VERIFY stays on the pin 101e607139; only EXPAND may advance it (= a NEW point-in-time
  result, say so). Tag every judgment with the judging model, e.g. [judge: gpt-5.5] / [judge: opus-4.8].
MODE: Phase 6 (DB-FAITHFULNESS cluster - FRESH in-charter inflation seams; human steer 2026-06-06) running AHEAD of the
  residual Phase 5 (Track B + AA24-27 assurance). Phase 4 (empirical pure-Python, A35-A45) COMPLETE. Phase 6 audits the
  one load-bearing surface only ASSUMED not audited: that the DB faithfully STORES/COMMITS/RETURNS what was validated
  (A28 only trusts DB pairs at verify time). Phase 6 = AA28 commit-atomicity (+AA38 codec +AA35 dup-identity) + AA29
  worker-failure-aggregation + modes M4 (conservation model) / M6 (blind red-team) / M7 (periodic M3). These are FRESH
  vectors and take PRIORITY over the Phase-5 AA24-27 assurance re-walks. Phase 5 residual NOW COMPLETE (2026-06-07):
  Track B B1+B2 DONE (ledger A55, 6/6 verdicts) + M2 DONE (ledger A56, deser fuzz). All faithful-binary; M7 watch only.
PHASE 1: CLOSED clean negative (H1-H13, ledger A1-A22). Do NOT re-audit. Detail -> ideas/hypotheses-phase1.md; report -> FINDINGS.md.

CURSOR -> ACTIVE: Phase 4 empirical validation (RESUMED 2026-06-06 by human steer; Cycle 37 done 2026-06-06). The
  human reviewed the paused frontier and chose the empirical-DEEPEN track (triage AA19 + M1): convert the load-bearing
  reasoning-only closes into INDEPENDENTLY COMPUTED results. The prioritized STATIC frontier stays EXHAUSTED clean
  (26 shapes, 0 bugs, A1-A34) - this is NOT a re-audit of closed angles; it is a different METHOD (computation, not
  reading) applied to the most load-bearing of them. **Cycle 37 CLOSED-CONFIRMED AA19a/H24 (torsion-vs-value, A35,
  18/18); C38 AA19b/H25 (CLSAG scalar canonicality, A36, 14/14); C39 AA19c/H26 (canonical re-encode / balance
  injectivity, A37, 15/15); C40 AA19d/H27 (BP+ batch soundness reduced-form, A38, 9/9 over 200k draws); C41 AA19e/H28
  (multiexp/field edge, A39, 11/11) - all NOT refutations. **AA19a-e EMPIRICAL TRACK COMPLETE (A35-A39, 0 refutations)
  - the 5 load-bearing reasoning-only closes are now independently COMPUTED.** **Cycle 42 CLOSED AA22/H29 (raw-blob-
  length vs canonical-weight, A40); Cycle 43 CLOSED AA23/H30 (miner-tx extra / merge-mining / nonce, A41) - both clean
  negative (consensus weight strict-parsed-or-canonical + deflationary-only; extra opaque + non-monetary, MM/nonce
  PoW-only, the 2eed71e57 delta construction-side).** **Cycle 44 CLOSED AA18/H31 (coinbase / miner-tx structural edges,
  A42, clean negative - cleartext value type-independently summed, RCTTypeNull forbids hidden value, no spending input,
  types whitelisted, unlock+reward exact).** **Cycle 45 CLOSED AA16/H32 (deser entry-point breadth, A43, clean negative -
  every consensus-feeding decode path is strict-before-commit or non-gating-lax bound by a strict hash; lax confined to
  re-parse-of-accepted + A20-gated historical sync; no bypass).** **Cycle 46 CLOSED M3/H33 (differential vs current
  master, A44, clean negative - the pin 101e60713 is consensus-EQUIVALENT to current master 8e3e85fda; the 7 intervening
  commits are all P2P-networking + tooling, zero consensus files; pin-advance = human decision, BLOCKERS 2026-06-06c).**
  >> Phase 4 COMPLETE (A35-A45). Cycle 47 CLOSED AA20/H34 (composition map). Then HUMAN STEER 2026-06-06e: RESUME on
     Phase 5 (Track B + assurance re-walks). The static inflation frontier stays exhausted clean (37 shapes, A1-A45);
     Phase 5 is a different METHOD (faithful-binary confirmation) + low-yield assurance fill, NOT a re-audit. <<
  CURSOR -> STOPPED (2026-06-07, human /loop stop): recurring 20m cron job c4bb56e5 CANCELLED (CronDelete); no fires.
  RESUME = re-issue `/loop 20m <loop-prompt.txt>` (next fire boots this capsule + continues the M7 watch) or take a
  fresh human steer. Was HOLDING; nothing changed - audit COMPLETE & clean (A1-A56, 0 bugs). >> Cycle 58 PINNED Track-B (ledger A55, 6/6
  trackb.* match A35/A36/A38/A39, 0 disagreements). Cycle 59 CLOSED H36/M2 (ledger A56): differential deserializer
  confirmation against the REAL parser - 6/6 m2.* pass, 20k-iter fuzz 0 injectivity violations, confirms A23/A24/A37.
  << ** THE ENTIRE UNBLOCKED IN-CHARTER QUEUE IS NOW COMPLETE: A1-A56, 0 bugs, all invariant cells confirmed; the 5
  load-bearing Phase-4 closes AND the serialization-injectivity close are now faithful-binary confirmed against the
  compiled verifiers/parser. ** NEXT FIRE: revert to a cheap M7 master-differential WATCH tick - `git -C monero fetch`
  + diff pin(101e60713)..master(was 8e3e85fda); if master is unchanged or only P2P/tooling commits, log a one-line
  holding-check and STOP (do NOT spin full cycles - the frontier is exhausted). A consensus-touching commit past
  8e3e85fda is the only thing that warrants a fresh cycle. Optional RESERVE breadth if a future steer wants it:
  broaden the M2 fuzz to v2/RingCT + block blobs (extend monero/tests/unit_tests/m2_driver.cpp; build env is set up).
  [prior PAUSED note: loop was STOPPED until the human ran Track B; old 20m cron 409d1094 CronDelete'd - superseded.]
  CURSOR -> HOLDING: ** AUTONOMOUS IN-CHARTER QUEUE COMPLETE (Cycle 57). ** All AA24-27 assurance re-walks CLOSED clean
  (A51-A54). H40/AA27 CLOSED-NEG C57 (A54): HF16 version/type whitelist admits EXACTLY ONE new-tx construction (v2/BP+);
  every weaker/legacy type rejected by a check_tx_outputs hf-gate; the 2 exception paths are 2 hash-pinned historical
  MLSAG txids (fully verified, not a new-tx vector) + the n_unmixable v1 path (= B4/A50). >> NOTHING UNBLOCKED REMAINS:
  the only open work is (a) H35b/B2 Track B BUILD (human-gated; B1 written & ready, BLOCKERS 2026-06-06b) + H36/M2 (needs
  the build), and (b) H45/M7 master-differential watch (re-run ONLY when master advances past 8e3e85fda). NEXT FIRE: do a
  cheap M7 watch tick (git fetch + diff); if master unchanged, log a one-line holding-check and STOP (do NOT spin full
  cycles - the in-charter static+empirical frontier is exhausted: A1-A54, 0 bugs, all invariant cells confirmed). The
  decisive remaining step is HUMAN-run (Track B build). <<
  **H39/AA26 CLOSED-NEG C56 (A53): no fail-open error channel - every accept-path validator's error/exception/missing-data
  nets to REJECT; the 3 return-true ACCEPT rows reduce to A51/A30/A47; HN4 DB-error fail-closed re-confirmed.
  H38/AA25 CLOSED-NEG C55 (A52): DB ring-member integrity holds across prune/reorg/pop - ring resolution is exact-key
  (amount,amount_index) dupsort so a desync yields a MISSING index (fail-closed reject) never wrong-data; add/remove
  exact inverses (12/12), pop atomic (1 txn, ties A46), prune leaves output tables untouched; folds in AA32+AA30; HN9
  (remove_spent_key silent-skip, deflationary). H37/AA24 CLOSED-NEG C54 (A51): fast-path suppressions compiled-hash-gated,
  attacker-unreachable; coinbase cap + KI-dedup unconditional.** **H35 / Track B B1 DONE C53: the C++ driver + BUILD-RUNBOOK are WRITTEN (experiments/trackB/trackb_driver.cpp
  + BUILD-RUNBOOK.md). >> TRACK B B1 READY - HUMAN: run experiments/trackB/BUILD-RUNBOOK.md to build the real verifier
  and confirm the 6 aa19 verdicts (then a follow-up cycle pins them, ledger A51+). << B2/H35b (build) stays human-gated;
  M2/H36 needs the build.** PHASE 6 ALL CLOSED:
  H41 C48 (A46) DB-faithfulness; H42/AA29 C49 (A47) worker-failure aggregation FAIL-CLOSED; H43/M4 C50 (A48) conservation
  negative-control (8/8 checks necessary, full set sound); H44/M6 C51 (A49) blind red-team (ZERO novel angles); H45/M7
  C52 ESTABLISHED (master unchanged @8e3e85fda, no delta); H46/B4-close C52 (A50) - the LAST open invariant seed cell
  resolved. ** ALL invariant-map cells I1-I8 + B1-B6 are now CONFIRMED; no seeds remain. ** 40 inflation shapes + 2
  audit self-checks, A1-A50, 0 bugs.** Work the QUEUE below top-down, ONE hypothesis/cycle. REMAINING after Phase 6:
  H35/B1 (Track B prep, write-only, UNBLOCKED - the highest-value remaining item: produce the turnkey runbook for the
  human-gated build); then H35b/B2 (human-gated build) + H36/M2 (needs build); the Phase-5 AA24-27 assurance re-walks
  (H37-H40, LOW yield) are LAST; M7 re-runs on demand as master advances.
  ** TRACK B CHARTER NOTE (read before deciding anything is blocked): ** writing the C++ driver/fixtures/runbook and
  cmake-CONFIGURE recon are UNBLOCKED loop work. ONLY the actual build+link+run (cmake build / make / executing the
  driver) is the charter hard-limit (cmake 4.3.3 NOW INSTALLED 2026-06-06, but the build is STILL human-run - the loop's
  "no compile/build" hard limit is re-asserted every fire). The loop does B1 (write-only, NO compile), then log-and-SKIPS
  B2 to the next UNBLOCKED item. Do NOT attempt the build autonomously; do NOT self-block the B1 write work.

  PHASE 6 QUEUE (FRESH in-charter inflation seams - the DB/persistence layer is the one load-bearing surface A1-A45 only
  ASSUMED, not audited; A28 trusts DB pairs at verify time but never that the DB faithfully stores/commits/returns what
  was validated. These take PRIORITY over the AA24-27 assurance re-walks. Detail -> attack-angles.md "PHASE 6". Normal
  Phase-2-style cycles: Opus judges, Sonnet/Explore recon; grep ledger+checks-coverage first to confirm still-unmined):
  H41. [DONE C48 -> CLOSED negative A46; block commit atomic (one LMDB txn, bi_coins in-txn with outputs+KIs), dup-tx
       blocked by 3 DB throws, stored round-trip reduces to A24/A37; resolved B5+B6; HN7 non-inflation regression-watch]
       AA28 + AA38 + AA35 [the DB-faithfulness cluster, ONE cycle] - (AA28) does the
       main-chain commit wrap output-insert + spent-KI-insert + tx/block records + already_generated_coins in ONE LMDB
       txn that ABORTS (not partial-commits) on exception? (AA38) does a tx/output/block STORED in LMDB rehydrate to the
       SAME consensus object that was validated, or can the persistence codec/migration change its meaning? (AA35) can a
       duplicate tx hash in a block, or double-indexing, insert outputs into the output index twice = extra spendable
       outputs? Recon: BlockchainLMDB::add_block / add_transaction_data / output+spent-KI writes; handle_block_to_main_chain
       around m_db->add_block; mdb_txn begin/commit/abort scoping; DB (de)serialization + migrations; dup-tx-hash check.
       WIN = a side-effect written outside the block txn, an exception path that commits partial, a store/re-read meaning
       change, or a double-insert. Expected = LMDB single-txn atomicity + faithful round-trip hold.
  H42. [DONE C49 -> CLOSED negative A47; parallel per-proof verify FAIL-CLOSED everywhere - results default-false,
       strict-AND reduction, worker+inline exception paths both REJECT, legacy ring atomic_flag; output_scan_worker
       swallow fail-closed via DB-fallback; conditional on per-proof verifier correctness A19/A29/A13/A14/A34/A38]
       AA29 [FRESH] - batch-validation failure aggregation across worker threads: does EVERY
       worker failure (thrown+swallowed exception, default valid[i], early-exit, partial-batch) propagate to the block
       verdict? Recon: tools::threadpool / parallel-for in block tx validation; result-vector init; worker catch blocks;
       future/promise handling; post-wait() reduction. WIN = a bad range-proof/signature that a worker miss lets through.
  H43. [DONE C50 -> CLOSED PASS A48; finite model over Z_L x Z_8: all 8 modelled load-bearing checks NECESSARY (drop ->
       inflation counterexample) + full set admits ZERO inflation; validates A6/A7/A13/A14/A18/A19/A24/A28/A30/A31/A34/
       A37/A46; control caught+fixed a double-spend gap in its own first metric. experiments/M4-conservation-model/]
       M4 [pure-Python, audit self-check] - small-model conservation checker.
  H44. [DONE C51 -> CLOSED negative A49; 2 blind clean-context red-teamers (crypto + consensus vantages, ~34 angles),
       Opus novelty-diff vs A1-A48 = ZERO novel angles (all map to existing coverage; 2 crypto "high" angles were
       red-teamer errors re scalarmult8 cofactor-clearing). Residual: B4 seed cell flagged (not tip-reachable, A16).]
       M6 [DELEGATED clean-context, anti-anchor] - fresh-model blind red-team.
  H46. [DONE C52 -> CLOSED negative A50; v1 plaintext balance v1-gated+strict, both sums overflow-guarded, v2 skips the
       plaintext branch (no cleartext bypass of RingCT), v1 not tip-reachable (min_tx_version=2 at hf>=6, tip HF16).
       Resolved invariant-map B4 = the LAST open seed cell. Residual HN8 (v2 input amount not zero-enforced, non-inflation).]
       B4-CLOSE [static, RESERVE assurance - surfaced by M6/A49] - close the last open invariant-map seed cell B4.
  H45. [DONE C52 -> ESTABLISHED; tick clean: master==8e3e85fda, 0 new commits since A44/C46, no consensus delta, no
       cycle. Re-runs on demand as master advances.] M7 [mode, P1 ongoing] - periodic master-differential watcher.

  PHASE 5 RESIDUAL QUEUE (after Phase 6, or H35/B1 opportunistically since it is write-only):
  H35. [DONE C53 -> B1 WRITTEN: experiments/trackB/trackb_driver.cpp (gtest cases mapping aa19a/b/d/e to real-verifier
       calls, mirrors tests/unit_tests/ringct.cpp) + BUILD-RUNBOOK.md (brew/submodule/configure-with-CMAKE_POLICY_VERSION
       _MINIMUM=3.5/make unit_tests/run --gtest_filter=trackb.* + expected-verdict table + B1->B2 fix-up notes). HUMAN:
       run the runbook; B2 records the real verdicts (A51+). aa19c left to A24 serialization tests per runbook.]
       TRACK B / B1 [write-only] - faithful real-verifier confirmation of the Phase-4 results. Build (in
       experiments/trackB/) a standalone C++ driver that #includes the real monero ringct headers and calls
       rct::verRctSemanticsSimple / bulletproof_plus_VERIFY / verRctCLSAGSimple on the EXACT adversarial inputs the
       aa19*.json fixtures encode (torsion T on outPk.mask/pseudoOuts; s+l CLSAG scalars; non-canonical y>=p / overlong
       varint; zero/dup/identity multiexp). Adapt fixtures -> C++ test vectors. Write experiments/trackB/BUILD-RUNBOOK.md
       with the EXACT commands (configure libringct, compile+link the driver, run; cmake 4.3.3 installed - INCLUDE the
       cmake-4.x caveat: if configure errors on cmake_minimum_required<3.5, pass -DCMAKE_POLICY_VERSION_MINIMUM=3.5 or
       `brew install cmake@3`) + the EXPECTED per-input verdict from the Python predictions (uncancelled torsion->REJECT,
       s+l->sc_check REJECT, etc). NO compile in the loop. When B1 is written, log "Track B B1 READY - human: run
       experiments/trackB/BUILD-RUNBOOK.md" and move on.
  H35b. [DONE 2026-06-07 -> CLOSED, ledger A55; human-run build + run, 6/6 trackb.* verdicts match the Phase-4
       Python predictions (A35/A36/A38/A39), 0 disagreements. Real verifiers verRctSemanticsSimple /
       verRctNonSemanticsSimple / bulletproof_plus_VERIFY agree with the model. 2 driver fix-ups (F1 checkKey ->
       isInMainSubgroup; F2 aa19b sc_add no-op -> byte-level non-reducing add). experiments/trackB/B2-RESULTS.md.]
       TRACK B / B2 - build libringct + compile/link/run the driver; assert real verifier == Python prediction.
  H36. [DONE 2026-06-07 -> CLOSED, ledger A56; Cycle 59. Differential deser confirmation against the REAL parser:
       6/6 m2.* cases pass - canonical round-trip is a fixed point + txid stable; overlong-varint/trailing-byte/
       truncation REJECTED; 20k-iter byte-mutation fuzz (5172 accepted) found 0 injectivity violations (every
       accepted blob satisfied tx_to_blob(parse(b))==b). Confirms A23/A24/A37 on the binary. Bounded to a v1 tx
       shape (v2/RingCT + block blobs left to the static argument). experiments/M2/M2-RESULTS.md.]
       M2 - differential deserializer fuzzing (pairs with AA16/AA22): fuzz tx/block bytes through the REAL parser.
  H37. [DONE C54 -> CLOSED negative A51; all fast_check suppressions compiled-hash-gated (attacker-unreachable for novel
       block); coinbase cap + KI-dedup unconditional even in fast zone; S4 is pool-admission-only w/ block-add re-validate;
       confirms A8/A11/A20/A30, matches M6/A49.] AA24 [static, assurance] - checkpoint/compiled-hash fast-path boundary.
  H38. [DONE C55 -> CLOSED negative A52; ring resolution exact-key (amount,amount_index) dupsort = missing-not-wrong
       (fail-closed), add/remove exact inverses 12/12, pop atomic 1-txn (A46), prune leaves output tables untouched;
       folds AA32+AA30; HN9 remove_spent_key silent-skip deflationary; out-of-charter prune_outputs offline utility.]
       AA25 [static, assurance] - DB-sourced ring-member integrity across prune/reorg/pop (behind A28/A33).
  H39. [DONE C56 -> CLOSED negative A53; no fail-open channel - check_tx_inputs 13 return-false + 0 catches (propagate),
       handle_block_to_main_chain 2 catches both reject, scan_outputkeys 6 catches all reject, check_tx_semantic/outputs/
       miner all error->false, CATCH_ENTRY_L0(...,false); 3 return-true ACCEPT rows reduce to A51/A30/A47; HN4 DB-error
       fail-closed re-confirmed.] AA26 [static, assurance] - consensus-critical error-code taxonomy (beyond A26/A27/HN4).
  H40. [DONE C57 -> CLOSED negative A54; HF16 whitelist admits exactly v2/BP+ (every weaker type rejected by a
       check_tx_outputs hf-gate incl CLSAG by v16 forbid-BP); 2 exceptions = 2 hash-pinned historical MLSAG txids
       (fully verified) + n_unmixable v1 path (=B4/A50); unknown types hard-abort fail-safe. LAST assurance re-walk.]
       AA27 [static, assurance] - legacy-tx-type residual at HF16 (version-routing exception paths, behind A16/A25).
  ORDER NOTE: work the Phase-6 H41-H45 FRESH seams first (H41 the DB-faithfulness cluster is the lead), then the residual
  Phase-5 items. H35/B1 (write-only Track B prep) can be slotted opportunistically. H35b/H36 stay human-gated. The
  AA24-27 assurance re-walks (H37-H40) are LAST - low fresh yield (EXPECTED to confirm pinned results; grep ledger+
  checks-coverage first per cycle; a computed refutation would be the win). Cheap P3 assurance residue (AA33 constant
  coherence, AA34 coinbase dispatch, AA36 historical-sync inherited state) sits below even those - promote only if idle.
  Charter hard limits unchanged (no publish/disclosure/baseline-tag autonomously; the Track B BUILD is the human gate).

## HOLDING-TALLY (post-Cycle 47) - [SUPERSEDED 2026-06-06e by the Phase-5 resume above; do NOT run holding-checks]
The loop was HOLDING after Cycle 47 (frontier exhausted, 37 shapes, A1-A45). The human steer 2026-06-06e RESUMED it on
Phase 5 (Track B + AA24-27); CURSOR is now ACTIVE (H35). This tally is frozen history.
- Holding-checks: 5 (latest 2026-06-06) - both blockers (2026-06-06c pin-advance, 2026-06-06d scope) still OPEN, no
  human steer; M3 re-checked: master unchanged at 8e3e85fda (0 new commits since Cycle 46). USEFUL one-time work this
  fire: refreshed the derived FINDINGS.md to the Phase-4 milestone (was stale at 26 shapes/A1-A34; now 37 shapes/
  H1-H34/A1-A45, new §8 Phase-4 + frontier-exhausted). FINDINGS is now reviewer-ready; further fires are pure no-ops.
  ** SCOPE STEER (read this before deciding anything is blocked): ** pure-Python / standalone re-implementations of the
  consensus ARITHMETIC (ed25519 group ops, scalar canonicality, Pedersen/commitment algebra, the balance byte-equality)
  are IN-SCOPE and UNBLOCKED read-only audit work - they are interpreted, build nothing, touch no network, run no
  exploit. ONLY building/linking the real Monero binaries (libringct / bulletproof_plus_VERIFY / verRctSemanticsSimple)
  or any monerod / isolated-net run is the charter+toolchain BLOCKER (no cmake installed; see BLOCKERS.md 2026-06-06b)
  - log-and-SKIP that, do NOT self-block the Python work. Charter hard limits still apply (no publish/disclosure/
  baseline-tag autonomously).
[ARCHIVED 2026-06-06: the prior PAUSED / HOLDING-TALLY cursor and its holding-check next-fire instruction are
  SUPERSEDED by the Phase-4 resume above. Do NOT run holding-checks; do NOT re-run the frontier re-survey. The
  Cycle-36 result (entire Opus-ranked STATIC frontier AA1-AA11 closed clean, A23-A34, no un-promoted in-charter
  static angle) stands as history in FINDINGS.md §7 + LOG Cycle 36.]
QUEUE (Phase 4 empirical validation - work top-down, ONE hypothesis/cycle; all items pure-Python/standalone, UNBLOCKED):
  Phase goal: re-derive the load-bearing closes by INDEPENDENT COMPUTATION so each moves from "reasoned safe" to
  "computed safe." Every cycle persists its script to experiments/<id>/ + a control/mutation/target fixture to
  fixtures/ (PLAN Phase 4 corpus discipline), records an A-number note in audit/assumption-ledger.md, updates the AA19
  status line in ideas/attack-angles.md, and logs a normal cycle entry. A computed REFUTATION of any close = promote it
  to a live hypothesis immediately (that is the win condition of this phase).
  1. [DONE C37 -> CLOSED-CONFIRMED A35, 18/18, NOT a refutation] H24 / AA19a - TORSION vs VALUE (re-validates
     A2/A5/A34; the one intentional check-absence = no prime-order check
     on outPk.mask/pseudoOuts). Independent ed25519 in pure Python: (i) confirm rct::H is prime-order (l*H==O);
     (ii) build a real order-8 torsion T (8*T==O, 4*T!=O, l*T!=O); (iii) run the EXACT balance test (sum pseudoOuts ==
     sum outPk + fee*H, via re-encoded byte-equality) and show uncancelled torsion -> REJECT, cancelled torsion ->
     pass-but-value-component-identical; (iv) show scalarmult8 clears torsion so the BP+ input is torsion-independent
     (8*(C+T)==8*C); (v) attempt a torsion-based value shift and demonstrate ZERO degrees of freedom in the
     H-coefficient. DECISIVE - the highest-yield item; do it FIRST.
  2. [DONE C38 -> CLOSED-CONFIRMED A36, 14/14, NOT a refutation] H25 / AA19b - CLSAG SCALAR canonicality (re-validates
     A29): compute that s and s+l give the identical group op,
     that sc_check rejects s>=l, and that the key image is independent of every signature scalar (no malleable second
     signature survives verify).
  3. [DONE C39 -> CLOSED-CONFIRMED A37, 15/15, NOT a refutation] H26 / AA19c - CANONICAL re-encode / balance
     INJECTIVITY (re-validates A23/A24): round-trip (serialize->parse->
     re-serialize) txid stability; non-canonical point (y>=p) + overlong varint rejected; two-blobs-one-txid shown
     impossible for the accepted set.
  4. [DONE C40 -> CLOSED-CONFIRMED REDUCED-FORM A38, 9/9 over 200k draws, NOT a refutation] H27 / AA19d - BP+ BATCH
     soundness (re-validates A13/A14), REDUCED-FORM: the local random batch weight skGen()
     makes an invalid proof non-maskable by valid neighbors (a forced MSM==identity needs a discrete log). A FAITHFUL
     full BP+ verify needs the real verifier (Track B / blocked) - do the structural/random-weight argument
     numerically here and note the faithful-verify part as the build-gated follow-on; do NOT attempt to build.
  5. [DONE C41 -> CLOSED-CONFIRMED A39, 11/11, NOT a refutation; AA19a-e TRACK COMPLETE] H28 / AA19e - multiexp /
     field EDGE (re-validates A34): straus/pippenger on zero / duplicate / identity points;
     field decode rejects non-canonical. Lowest yield (vendored ref10), keep LAST.
  --- then CONTINUATION (in-charter STATIC audit residuals, promoted 2026-06-06 to keep the loop fed; normal
      Phase-2-style cycles, Opus judges + Sonnet recon; grep ledger+checks-coverage to confirm still-unmined first): ---
  6. [DONE C42 -> CLOSED negative A40; consensus weight strict-parsed-or-recomputed-canonical, deflationary-only]
     H29 / AA22 - raw blob length vs canonical parsed tx weight (HN3/A24 residual): does ANY consensus size/weight/fee
     decision use the raw wire blob length while validation/hash use the canonical parsed tx? UNBLOCKED.
  7. [DONE C43 -> CLOSED negative A41; extra opaque + non-monetary, MM/nonce PoW-only, delta construction-side]
     H30 / AA23 - miner-tx extra / merge-mining / nonce coupling: concrete un-audited delta (recent-deltas row 9,
     2eed71e57 tx_extra off-by-one); does any parsed extra feed reward/accounting rather than only identity/PoW? UNBLOCKED.
  8. [DONE C44 -> CLOSED negative A42; cleartext value type-independently summed, RCTTypeNull no hidden value, no
     spending input, types whitelisted, unlock+reward exact] H31 / AA18 - coinbase / miner-tx structural edges (output
     type, extra, unlock; beyond the A18 total bound). UNBLOCKED.
  9. [DONE C45 -> CLOSED negative A43; breadth complete: strict-before-commit or non-gating-lax bound by strict hash,
     lax confined to re-parse-of-accepted + A20-gated historical sync, no bypass] H32 / AA16 - deserialization
     entry-point breadth: does EVERY consensus-feeding decode path funnel through strict parse or match HN3's
     uniform-lax split-safe argument? Completeness check, pairs with AA22. UNBLOCKED.
  10. [DONE C46 -> CLOSED negative A44; pin 101e60713 == master-7, the 7 commits all P2P/tooling/tests, zero consensus
     files; master tip now 8e3e85fda; pin-advance = human decision BLOCKERS 2026-06-06c] H33 / M3 - differential vs
     current master (advance-the-pin mode): diff pin..master for post-pin consensus regressions = the only item that can
     find a present-day bug. NEW point-in-time result (two-pin discipline, state it in LOG/STATE); first step is a benign
     `git -C monero fetch` + diff (a repo read, NOT the live Monero P2P network); do NOT advance the operational pin
     without a human note. UNBLOCKED.
  FURTHER RESERVE (promote on demand if the loop burns through 1-10; mapped in attack-angles.md "Further reserve"):
     AA20 (composition differential), AA26 (error-code taxonomy), AA25 (ring-member DB lifecycle), AA24 (checkpoint
     fast-path re-walk), AA27 (legacy-tx-type residual), M2 (deser fuzzing, needs Track-B build).
  BLOCKED follow-on (do NOT attempt; pre-logged): Track B = build+link the REAL Monero verifier + isolated-net PoC
  (PLAN Phase 4 steps 12-15). Needs cmake install + human authorization (BLOCKERS.md 2026-06-06b). When an unblocked
  item is done, name Track B as its empirical-completion gate and move on.
  AA12/AA13/AA14 remain OUT-OF-CHARTER for inflation. (FCMP++ is fully out of scope - not a candidate.)
  done: H14/AA1 (C23, A23 - key-image encoding canonical) · H15/AA3 (C24 core A24 + C26 residuals A25 - deser
        canonical-strict, injective parse, variant-tag rejected, lax overloads split-safe; HN3) ·
        H16/AA4+AA10 (C27 core A26 + C28 residuals A27 - no inflation in non-determinism/fail-open; output-key
        resolution + hf-version + reorg-weight state all deterministic/chain-derived; HN4) ·
        H17/AA5 (C29, A28 - ring (pubkey,commitment) pairs DB-sourced + mixRing==DB asserted; no pre-RCT/RCT type
        confusion; existence/count/maturity hard-enforced; HN5 + 2 non-inflation observations) ·
        H18/AA2 (C30, A29 - CLSAG s_i/c1 sc_check-canonical at verify; key image independent of all sig scalars;
        no scalar byte-compare gates consensus) ·
        H19/AA6 (C31, A30 - mempool/block caches honor only correctly-bound entries; double-spend check never
        skipped by a cache hit; fluffy + kept_by_block re-validate fully at block-add; HN6) ·
        H20/AA7 (C32, A31 - cross-mechanism arithmetic at extremes sound: penalty is a scaled product not a
        subtraction, overflow direction always deflationary, balance sum is EC-point with ~180-bit mod-l margin) ·
        H21/AA8 (C33, A32 - HF-transition window sound: activation block validated under NEW rules via HardFork::add
        height+1 lookahead, carried pool txs re-validated at boundary, inflation invariants hf-INDEPENDENT so no
        weaker construction rides N->N+1; every mainnet boundary checkpoint-pinned, none upcoming) ·
        H22/AA9 (C34, A33 - reorg/alt-chain asymmetry sound: alt-block path DEFERS all per-tx value-conservation
        validation but the reorg executor re-runs the IDENTICAL full gauntlet on every alt block via
        handle_block_to_main_chain :1184 with rollback-on-failure; alt storage != consensus state; residuals HN2/HN6
        non-consensus or re-checked at swap; regression-watch only) ·
        H23/AA11 (C35, A34 - deep primitives sound on the consensus accept path: live multiexp edge-safe + BP+
        MSM==identity over scalarmult8-cleared prime-order points + random batch weight non-forgeable; canonical
        encoding/injective equality; hash-to-point x8-cofactor-cleared + KI subgroup separate A6; the lone absence
        = value-free torsion H1/A2/A5; trusted-vendored ed25519, upstream bug out-of-charter)

OPEN BLOCKERS: NONE. Track B B2 (BLOCKERS.md 2026-06-06b) is RESOLVED + PINNED (ledger A55, Cycle 58 2026-06-07):
  human-run build of the real Monero unit_tests binary, 6/6 trackb.* verdicts match A35/A36/A38/A39, 0 disagreements
  (experiments/trackB/B2-RESULTS.md). The only remaining in-charter item is H36/M2 (now UNBLOCKED). BUILD ENV NOTE for
  any re-run: cmake 4.x dropped the legacy FindBoost module (and `brew install cmake@3` no longer exists), so the
  runbook's -DCMAKE_POLICY_VERSION_MINIMUM=3.5 is insufficient; install Kitware cmake 3.31.6 via `uv tool install
  cmake==3.31.6` and build with PATH="$HOME/.local/bin:$PATH" (boost/zeromq/pkg-config/protobuf/hidapi also installed).

CYCLE RULES (full methodology in PLAN.md - cold ref, read only if discipline unclear):
- Controlled breadth: 1 judged hypothesis/cycle, up to 2 independent recon sweeps.
- Opus judges (promote/kill/close, crypto); Sonnet/Explore subagents do mechanical recon, tagged as evidence.
- Promote the active angle to a full hypotheses.md entry; record the verdict in audit/assumption-ledger.md (A-number).
- When an angle closes/partials, ALSO update its status line in ideas/attack-angles.md (the AA entry), not just here.
- Log one concise cycle entry in LOG.md (cycle template) + a belief-state line.
- Persist findings + update this CURSOR line, then commit locally (never push). Disk is the only source of truth.

ON-DEMAND READS (only as the active task names them):
  ideas/attack-angles.md (full backlog; read the matching AA section IF the active H entry does not exist yet) ·
  ideas/hypotheses.md (active H14+ entry, IF present) · ideas/hypotheses-phase1.md (closed H1-H13, by H-number) ·
  audit/assumption-ledger.md (by A-number) · audit/checks-coverage.md
  [LOG tail AND audit/invariant-map.md are MANDATORY, not on-demand - see top]
