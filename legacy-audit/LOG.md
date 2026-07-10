# LOG.md - lab notebook

> Operating the loop: see `RUNBOOK.md` (how it's scheduled + caveats) and `loop-prompt.txt`
> (the exact relaunch command - `pbcopy < loop-prompt.txt`). Session-only cron; relaunch if the session dies.


Pinned commit: **`101e607139dd26e1b58006ac1d4b9c86b8c7c418`** (`v0.18.0.0-1809-g101e60713`,
committed 2026-06-05) - `monero/` is in detached HEAD at this commit. All `file:symbol`
references below are against this pin. To advance the pin: record new hash here, `git -C
monero checkout --detach <hash>`, note the bump.

Reference convention: cite `file::symbol` (+ line as convenience); lines decay if the pin moves.

---

## Cycle 1 - 2026-06-05 - Model: Opus 4.8 (1M) - Target: Phase 0 bootstrap + Phase 1 seed

Starting question: nothing bootstrapped (no clone, no LOG, empty BLOCKERS) - run Phase 0,
then seed the Phase 1 belief state.

Files inspected (recon, pinned commit):
- `src/ringct/rctSigs.cpp` - `verRctSemanticsSimple` batch @1344, single @1477; `verBulletproofPlus` @163 (single) / @170 (batch).
- `src/ringct/bulletproofs_plus.cc` - `bulletproof_plus_VERIFY` core batch overload @799; single delegators @1106/@1115.
- `src/cryptonote_core/tx_verification_utils.cpp` - `expand_tx_and_ver_rct_non_sem` @46; dispatch @361.
- `src/cryptonote_core/blockchain.cpp` - `check_tx_inputs` @3027/@3329; double-spend `have_tx_keyimg_as_spent` @123, called @3220; `validate_miner_transaction` @1379 (calls `get_block_reward` @1408); `prevalidate_miner_transaction` @1345.

Observation:
- Phase 0 complete: dir tree created; `monero` cloned (full history, 203M .git) and pinned at detached HEAD; `DISCLOSURE.md` written first (artifact-safety gate); `BLOCKERS.md` scaffold present.
- The BP+ verify core is the batch overload (`bulletproof_plus_VERIFY` @799); single-proof entry points delegate into it. This makes **single-vs-batch (Lens C) structurally central from the start** - there is effectively one verify path and it is the batched one.

Invariant impact: seeds the invariant map; confirms the BP+ spearpoint entry points exist as PLAN predicted.

Assumption updates: opened the starting ledger (see `audit/assumption-ledger.md`) - none closed yet; all seed assumptions are `open`.

Hypotheses opened/closed: seeded 5 proto-hypotheses (see `ideas/hypotheses.md`); none promoted or killed yet.

Priority change: none yet. Next cycle = Lens A first real trace (tx entry -> `bulletproof_plus_VERIFY`), per PLAN Phase 2.

Delegation used: 2 Sonnet `Explore` sweeps (BP+ pre-math guard inventory; tx-input consensus-check inventory w/ version gating). Their raw reads stayed out of main context; only summaries returned. Facts tagged Sonnet-sourced (re-check, not closed).

Seeds produced: `invariant-map.md`, `checks-coverage.md` (input checks + negative-space bypasses), `ideas/hypotheses.md` (H1-H6), `bp-plus-verification-path.md` (Lens A anchors w/ line ranges).

New leads from Sonnet inventory (Opus-flagged, unverified):
- H1: BP+ feeds point bytes into FS transcript (bulletproofs_plus.cc:840-866) BEFORE scalarmult8 decode/cofactor-clear (:931-939). Encoding-vs-verify.
- H6: ring-sig verification skipped on verID cache hit (blockchain.cpp:3526-3545). Mempool-vs-block.
- Negative space: PER_BLOCK_CHECKPOINT fast_check + unmixable carve-outs exist but NOT reachable for new inflation (deprioritised).

Next smallest action (Opus, next cycle): resolve H2 - read `verRctSemanticsSimple` (rctSigs.cpp:1344/1477), confirm `proof.V` is byte-identical to the commitments summed in the balance block (:1415-1418). Then start H1 algebraic mapping. H6 is cheap - trace `make_input_verification_id` inputs.

Belief-state update: 6 proto-hypotheses opened, 0 closed; invariant map seeded (I1-I8, B1-B6); no confidence high enough to close anything. Phase 0 + Phase 1 seed COMPLETE.

## Cycle 2 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H2 (range-vs-balance: same commitments?)

Starting question: does the BP+ range proof bind the same commitments the balance equation sums?
Files inspected (Opus-read): `rctSigs.cpp::verRctSemanticsSimple` :1344-1475 (balance :1403-1419, range dispatch :1421-1438); `cryptonote_format_utils.cpp::expand_transaction_1` :150-194 (V reconstruction); confirmed `rctTypes.h` :265-279 (FIELD(V) omitted) via Sonnet. Delegated the V-binding locate to 1 Sonnet sweep; confirmed the lynchpin line myself.

Observation / RESULT: **H2 closed (naive gap) by construction.** `proof.V` is omitted from the wire format and rebuilt on every parse: `V[i]=scalarmultKey(outPk[i].mask, INV_EIGHT)` (:170), verifier `scalarmult8(V)` recovers exactly `outPk[i].mask`. Same commitment the balance sums. Attacker cannot supply an independent V. -> ledger A1, A3 (confidence high); A4 (legacy BP same).

Invariant impact: I5<->I6 binding holds for BP+. The cheap, obvious inflation door is shut.

Assumption updates: opened ledger (A1 closed, A2 open, A3 closed, A4 strengthened). Frontier moved.

Hypotheses opened/closed: H2 weakened (naive closed); H1 SHARPENED + promoted to rank 1 with a precise sub-question (is `outPk.mask` canonicality/prime-order-checked before the balance sum? the `mask·1/8` then `8·V` round-trip clears torsion, so balance sums raw mask, range proof constrains cleared form).

Priority change: H1 (torsion/canonicality of outPk.mask) is now top; H6 (verID cache, cheap) second.

Next smallest action: resolve A2/H1 - grep+read outPk/ctkey deserialization for any `ge_frombytes`/canonical/main-subgroup check on `mask`; determine if torsion can ride on outPk.mask into the raw balance `equalKeys`.

## Cycle 3 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H1/A2 (is outPk.mask subgroup-checked? can torsion inflate?)

Starting question: is `outPk[i].mask` validated prime-order/canonical before the balance sum, and can a torsion component ride it into `equalKeys` to inflate?

Recon (2 parallel Sonnet/Explore sweeps, re-check tag): (1) deserialize path - `rct::key` is `BLOB_SERIALIZER` raw 32 bytes (`rctTypes.h`:772/399); no validation at parse. (2) decode primitives - `addKeys` calls `ge_frombytes_vartime` (`rctOps.cpp`:438/458/461) = curve + canonical(y<p) check, **NO** cofactor/torsion check (`crypto-ops.c`:1333-1423); `equalKeys` is a 32-byte memcmp (`rctOps.cpp`:552). `isInMainSubgroup` exists (`rctOps.cpp`:428) but is wallet/multisig-only, never on `verRct*`. Balance sums raw decoded masks, re-encodes via `ge_p3_tobytes`, byte-compares.

RESULT (Opus crypto judgment): **H1 KILLED as an inflation vector; A2 closed.** The subgroup check is genuinely absent, but torsion is value-free: group `Z/8l ≅ Z/l × Z/8`, amount lives only in the prime-order subgroup (`H`,`G` not pure-torsion). Full-group balance (true point equality via re-encoded canonical compare) factors into INDEPENDENT (a) l-part = the real value-conservation equation, enforced identically with/without torsion, and (b) a value-free torsion side-constraint. Range proof constrains `8·V = M_l` = exactly the l-projection the balance sums ⇒ no value divergence. Aligns with known Monero torsion analysis (not novel). -> ledger A2 closed, A5 added (both high confidence).

Invariant impact: I6 balance binding holds against torsion. I4/I5 unaffected.

Hypotheses opened/closed: H1 killed (Cycle 3). **H7 opened + PROMOTED to rank 1:** torsion's real surface is the KEY IMAGE (`KI` vs `KI+T` distinct bytes ⇒ re-spend = de-facto inflation) unless consensus rejects key images outside the prime-order subgroup. Directly resolves invariant-map I2 (still `?`).

Priority change: H7 (key-image subgroup check) now top; H6 (verID cache) second; H3/H4/H5 unchanged.

Delegation used: 2 Sonnet Explore sweeps (outPk.mask deserialize+check inventory; addKeys/equalKeys/ge_frombytes decode semantics). Raw reads stayed out of main loop; facts tagged Sonnet-recon, the verdict is Opus-judged.

Next smallest action (next fire): resolve H7 - trace `check_tx_inputs` + ring-sig verify (`rctSigs.cpp` MLSAG/CLSAG) + `cryptonote_core` for any `key_image` subgroup check (`scalarmult`/`*l`/`isInMainSubgroup`/`ge_frombytes`); determine if it runs before double-spend indexing for EVERY accepted version/RCT type, or if a (version,type) cell skips it.

Belief-state update: H1 & H2 closed (2 inflation shapes ruled out: range-vs-balance naive + torsion-on-mask). 1 hypothesis killed, 1 opened (H7). Top open = H7 key-image torsion (in scope: double-spend = de-facto inflation). No live bug yet; frontier is sharp and in-scope. No blockers logged (all work read-only/unblocked).

## Cycle 4 - 2026-06-05 - Model: Opus 4.8 (1M) - Target: H7 (key-image subgroup check) + fetch paper corpus + wire Lens F

Starting question (H7): is the input key image rejected when outside the prime-order subgroup, on the consensus path, before double-spend indexing, for every accepted version/type?

Human steer this session: (a) finish H7, then run the recent-code-change (git-delta) check; approved fetching a curated crypto-paper corpus; asked that the papers be wired in so the "check against them" idea isn't lost.

Recon (2 parallel Explore/Sonnet sweeps, re-check tag): (sweep A, KI subgroup check) the explicit check EXISTS - `check_tx_inputs_keyimages_domain` (`cryptonote_core.cpp`:1073) `scalarmultKey(ki, curveOrder())==identity()`, every input, every version/RCT type, no hf gate; reached via `ver_non_input_consensus -> check_tx_semantic`, NOT inside `Blockchain::check_tx_inputs`. Flagged skip-paths: `nic_verified_hf_version` cache (`tx_pool.cpp`:160), `PER_BLOCK_CHECKPOINT` fast_check (`blockchain.cpp`:4056/4061), `kept_by_block` (:703). (sweep B, ring-sig binding) CLSAG (`rctSigs.cpp`:901/972) & MLSAG (:490/505) decode `I` via `ge_frombytes_vartime` (no order check), reject only identity -> ring-sig does NOT self-enforce subgroup; the explicit check is load-bearing. Current tip HF16 routes new txs to CLSAG/BP+ only; legacy MLSAG types reachable only for historical-block sync.

RESULT (Opus judgment): **H7 naive form CLOSED** - the textbook torsion double-spend is shut on the normal path (correct check, unconditional, load-bearing). -> ledger A6 (check exists), A7 (ring-sig doesn't enforce -> load-bearing). **Sharpened residual promoted as H8** (ledger A8): the load-bearing check sits in the semantic/pool layer, and caches/fast-paths skip that layer, so I2's safety reduces to a COVERAGE invariant - *every tx joining a tip main-chain block must actually run `ver_non_input_consensus`*. Opus prior = moderate-high SAFE (checkpoint hashes pinned vs injection; `extra_block_txs` get explicit `:4061` call when `!fast_check`; popped txs pre-validated) but NOT certain; the `nic_verified_hf_version` cache machinery is under-audited and OVERLAPS H6 -> merge H8+H6 for one joint confirming sweep.

Paper corpus: fetched 11 items into `research/papers/` (Zero-to-Monero 2.0, BP+ 2020/735, CLSAG 2019/654, Bulletproofs 2017/1066, MRL-0005, CLSAG audit [Aumasson/Vennard], BP+ audit, 3 disclosure writeups: 2017 key-image, 2018 burning-bug, 2018 multiple-counting/0.13 inflation). Wired in: `research/papers/README.md` (manifest + paper->hypothesis map + standing TODOs) and **PLAN.md Lens F (spec-vs-implementation differential)** so the corpus is recovered every cycle, not orphaned.

Invariant impact: I2 = confirmed-with-caveat (check correct but coverage open). I1 unaffected.

Hypotheses opened/closed: H7 closed (naive). H8 opened + promoted rank 1, merged with H6. New cross-cutting Lens F.

Delegation used: 3 Sonnet subagents (1 general-purpose paper fetch; 2 Explore recon sweeps). Raw reads/downloads stayed out of main loop; only summaries + manifest returned. Recon facts tagged Sonnet-sourced; verdict Opus-judged.

Next smallest action (next fire): (1) per user steer, run the **Lens E git-delta check** - `git -C monero log` over consensus-critical files since the last ~2 hard forks, re-rank remaining hypotheses by recency-of-change; (2) H8+H6 joint sweep - trace `nic_verified_hf_version` set-sites + fluffy-block missing-tx ingestion to confirm the KI-check coverage invariant. Do the git-delta first (cheap, reprioritizes everything).

Belief-state update: 3 inflation/double-spend shapes now closed (H1 torsion-on-mask, H2 range-vs-balance naive, H7 KI-subgroup-check-exists). Frontier moved from "is there a check" to "is the check always reached" (H8+H6, coverage/caching) - squarely in the under-audited block-vs-mempool interaction territory. Paper corpus + Lens F now enable spec-vs-code differential. No live bug yet; no blockers (all read-only). Per user direction next cycle leads with the git-delta lens.

## Cycle 5 - 2026-06-05 - Model: Opus 4.8 (1M) - Target: Lens E git-delta (what consensus code changed recently) - per user steer

Starting question: which consensus-validation code changed most recently (since HF15, ~2022-07), so we audit fresh/regression-prone code before the stable crypto core?

Recon (1 Sonnet/Explore git-history sweep, read-only `git log/show`, re-check tag): ranked ~12 recent consensus commits + the verification-caching lifecycle. Full durable table -> `audit/recent-deltas.md`.

RESULT (Opus judgment): **STRIKING CONVERGENCE - our reasoned top lead (H8/H6 caching coverage) IS the freshest, most-churned consensus code.** `tx_verification_utils.cpp` (the home of the load-bearing KI check's caller `ver_non_input_consensus`) was BORN 2025-03 (`c069c04ed`, which added the `nic_verified_hf_version` skip) and REWORKED 2026-01 (`40eb82873`, DB-backed `input_verification_id`, 5mo before pin, with a self-documented stale-hash fragility warning). Recency + reasoning point at the same code => H8/H6 doubly-confirmed rank 1.

Two NEW recency leads opened: **H9** = `2210f8518` (2026-05-01, ONE MONTH before pin) "make h2d fallible" - amount-decode fallibility, is failure propagated through all verRct callers? **H10** = three removed consensus rules (`0fc5e87f2` BP-count rule, `ff4e86dc4` range-proof-types + serialization-bug fix, `51a72c120` pruned-tx skip) - Lens E differential per removal. Demoted: H3/H4/H5 (BP+ math, untouched since HF15 wiring).

Invariant impact: none closed/opened; re-prioritized the attack surface toward recently-changed code.

Hypotheses opened/closed: H9, H10 opened (from recency). Re-ranked: 1=H8+H6, 2=H9, 3=H10, 4-6=H3/H4/H5 demoted.

Delegation used: 1 Sonnet Explore git-history sweep (read-only). Compact ranked summary returned; raw git output stayed out of main loop. Facts tagged Sonnet-sourced; ranking Opus-judged.

Next smallest action (next fire): **H8+H6 joint sweep** on the hot zone (`tx_verification_utils.cpp::ver_non_input_consensus` ~:472-489 + `nic_verified_hf_version` set-sites + the `blockchain.cpp:2088` reset across every reorg/pop/fork path; `make_input_verification_id` stale-hash & cross-restart). Apply Lens F (CLSAG audit treats KI subgroup as an external assumption) as corroboration. Then H9 (read the `2210f8518` diff).

Belief-state update: user's 3-part steer this session COMPLETE (papers fetched+wired; H7 closed; git-delta run). The git-delta lens immediately earned its keep - it converged on H8/H6 and surfaced H9/H10, all in recently-changed code, exactly the under-mined territory. Frontier is now concrete, recent, and in-scope (cache-coverage of the load-bearing KI/ring-sig checks). 3 shapes closed, 0 live bugs, 0 blockers. Strong stopping point; next fire executes the H8+H6 joint sweep.

## Cycle 6 - 2026-06-05 - Model: Opus 4.8 (1M) - Target: H8+H6 joint sweep (verification-caching coverage - the hot zone)

Starting question: can the verification caches (the freshest consensus code per Cycle 5) cause a tx to join a tip main-chain block while its load-bearing KI subgroup check (H8) or its ring-sig verification (H6) was never actually run on this node against the real object?

Recon (2 parallel Explore/Sonnet sweeps, re-check tag): (sweep H8, `nic_verified_hf_version`) field is on stack-transient `pool_supplement` (`tx_verification_utils.h`:97), never persisted; set nonzero only post-verify (:489) or on re-pool of already-accepted-block txs (`blockchain.cpp`:703/4109); reset=0 forced by `tx_memory_pool::validate(new_hf)` on EVERY HF transition (`blockchain.cpp`:721-725 pop, :4367-4377 add; `tx_pool.cpp`:1811). (sweep H6, `input_verification_id`) `make_input_verification_id` (`tx_verification_utils.cpp`:374-392) = `H(domain ‖ tx_hash ‖ RESOLVED mixRing[keys+commitments])`; fast-path re-resolves ring from current chain state & recomputes ID at skip time (`blockchain.cpp`:3530); double-spend check runs before skip (:3488); only ever set after genuine verify; no peer-injectable path.

RESULT (Opus judgment): **H8 AND H6 both CLOSED (high confidence).** The most-churned consensus code is soundly designed as TWO ORTHOGONAL CACHES, each binding exactly what its checks depend on: input-proof cache keyed (tx_hash, resolved_ring) [ring-sig math, HF-independent]; non-input-consensus cache keyed hf_version [the HF-dependent rules incl. the KI subgroup check]. A ring-sig skip fires only on a byte-identical verification object (collision-resistance); a NIC skip is backstopped by the HF-transition `validate()` re-sweep. -> ledger A8 (coverage holds), A9 (ID binds everything). Residuals are benign or unreachable-on-mainnet (logged): get_ideal-vs-get_current HF at re-pool set-sites (moot - forks locked); `kept_by_block` stale-ID persist (wasted skip, not bypass).

Invariant impact: **I2 coverage CONFIRMED** (was confirmed-w/-caveat). The load-bearing KI check is provably reached.

Hypotheses opened/closed: H8 + H6 both closed. Re-ranked: 1=H9 (h2d fallible), 2=H10 (removed rules), 3-5=H3/H4/H5. Lens F corroboration noted (CLSAG audit treats KI subgroup as external assumption - consistent).

Delegation used: 2 Sonnet Explore sweeps (cache-field tracing). Compact summaries returned; raw control-flow reads stayed out of main loop. Facts Sonnet-tagged; the two close verdicts are Opus-judged.

Next smallest action (next fire): **H9** - `git show 2210f8518` ("ringct: make h2d fallible"); enumerate amount-decode (`h2d`) call sites; confirm the new failure is propagated to a reject on every consensus verRct path, and reason whether the pre-fix non-zero-padding gap had any BALANCE/inflation consequence (vs only receiver-scan). Delegate the diff-read + call-site inventory to Sonnet; Opus judges the inflation question.

Belief-state update: **5 inflation/double-spend shapes now closed** (H1 torsion-mask, H2 range-vs-balance, H7 KI-check-exists, H8 KI-check-coverage, H6 ring-sig-cache). The hottest lead (freshest consensus code) resolved to a clean negative - good engineering, defense-in-depth caching. 0 live bugs, 0 blockers (all read-only). Frontier now on H9 (recent amount-decode change) then H10 (recent rule removals) - still in the recently-changed surface. Strong stopping point; next fire = H9.

## Cycle 7 - 2026-06-05 - Model: Opus 4.8 (1M) - Target: H9 (`2210f8518` "make h2d fallible" - amount-decode)

Starting question: did the recent "make h2d fallible" change touch any consensus validation - could the pre-fix silent-truncation of non-zero padding in the long-amount `ecdhInfo.amount` have allowed a balance/inflation violation?

Recon (1 Sonnet/Explore sweep, read-only `git show`, re-check tag): diff makes `h2d` reject keys whose bytes 8-31 are non-zero (was: silently used low 8 bytes). `h2d` has EXACTLY 2 call sites, both wallet-side decode (`decodeRct`/`decodeRctSimple`, `rctSigs.cpp`:1577/1611), reached only from `wallet2.cpp` (scan + proof-check). Post-v10 short-amount types zero bytes 8-31 on deserialize anyway (`rctTypes.h`:375/380), so the case only applies to pre-BP2 long form (still sync-accepted). `verRctSemanticsSimple` balance uses ONLY commitments + plaintext VARINT `txnFee` (via `d2h`); never decodes `ecdhInfo`.

RESULT (Opus judgment): **H9 CLOSED (high confidence) - wallet-only, zero consensus/inflation consequence.** The encrypted amount is a sender->recipient side-channel outside consensus; inflation protection is entirely commitment-based (range proof bounds the commitment; balance sums commitments). The pre-fix padding case was always consensus-valid and still is; the fix only makes wallet decode fail loudly. -> ledger A10 (closes the whole "ecdhInfo manipulation" class for inflation).

Invariant impact: reinforces I4/I6 are commitment-based; plaintext amount never trusted by consensus. None opened.

Hypotheses opened/closed: H9 closed. Re-ranked: 1=H10 (removed rules), 2-4=H3/H4/H5; Lens F (spec-vs-code, still un-run) to elevate after H10.

Delegation used: 1 Sonnet Explore sweep (diff-read + call-site inventory). Compact summary returned. Facts Sonnet-tagged; close verdict Opus-judged.

Next smallest action (next fire): **H10** - `git show` the 3 removed-rule commits (`0fc5e87f2` BP-count rule from check_tx_inputs; `ff4e86dc4` range-proof-types removal + "serialization bug fix"; `51a72c120` pruned-tx skip removal). For each: reconstruct the tx shape the rule used to reject and verify another check still catches it (else it's a regression gap). Delegate the 3 git-shows to Sonnet (parallel); Opus judges redundancy. The `ff4e86dc4` "serialization bug fix" is the most interesting (parse-vs-verify, ties to Lens B / I8).

Belief-state update: **6 inflation/double-spend shapes closed** (H1, H2, H7, H8, H6, H9). Pattern so far: every recently-changed consensus-adjacent area audited has been sound; the freshest ringct change (h2d) was wallet-side, not consensus. Remaining recent-delta lead = H10 (rule removals, incl. a serialization fix - the one parse-vs-verify angle left in the delta set). After H10, pivot to the un-run Lens F spec-vs-code differential (BP+ transcript diff) + revisit demoted H3/H4 (BP+ batch math) with the BP+ paper in hand. 0 live bugs, 0 blockers. Next fire = H10.

## Cycle 8 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H10 (3 removed-rule commits - Lens E differential)

Starting question: did any of the 3 recent removed-rule commits (`0fc5e87f2` BP-count, `ff4e86dc4` serialization-fix + type removal, `51a72c120` pruned-tx skip) admit a tx shape that was formerly rejected (an inflation/double-spend regression), or did the serialization fix change parse-vs-verify behaviour?

Recon (3 parallel Explore/Sonnet `git show` sweeps + 1 follow-up verification sweep, re-check tag): per-commit diff read, removed-rule reconstruction, current-coverage grep. Then a focused 4th sweep on the one flagged residual (pruned-block ingestion gating).

RESULT (Opus judgment): **H10 CLOSED (high confidence). All 3 removals are redundant / wallet-local / strictly-safer; no inflation regression at the pin.** -> ledger A11.
- **(a) `0fc5e87f2`** removed "multi-output BP before v8" from `check_tx_inputs`. REDUNDANT: `check_tx_outputs`:3092-3102 rejects ALL bulletproof txs pre-v8 (strictly stronger than the removed multi-output-only rule), and `hf<8` is a permanently-dead branch on the HF16 tip. The rule's reject-set is a proper subset of a still-present check.
- **(b) `ff4e86dc4`** - the scary-named "serialization bug fix" is WALLET-LOCAL: it corrects `tx_construction_data.rct_config.range_proof_type` in `wallet2.h` boost serialization (an unsigned-tx-file field). That field is NEVER on the wire and is absent from `serialize_rctsig_base` / `get_pre_mlsag_hash` (`rctTypes.h`:334-405), so it cannot affect tx_hash, parsing, malleability, or the verifier. The removed `RangeProofType` enums (`RangeProofBulletproof`, `RangeProofMultiOutputBulletproof`) were construction-time routing only, dead at HF16, zero remaining refs. No parse-vs-verify / inflation vector.
- **(c) `51a72c120`** removed `if(tx.pruned) return true;` from `check_tx_inputs`. STRICTLY SAFER by direction-of-change: removing an *accept* can only make validation stricter, never admit more -> an inflation regression is impossible by construction. The pin (2026-06) post-dates this 2025-03 commit, so it carries the safe post-removal behaviour: a pruned tx reaching `check_tx_inputs` hard-fails via `VER_ASSERT(!tx.pruned)` (`tx_verification_utils.cpp`:49). Verification sweep confirmed pruned blocks are confined to the compiled-hash/checkpointed region (`should_ask_for_pruned_data` hard-requires `is_within_compiled_block_hash_area`, inl:1990; an honest receiver drops any peer sending `pruned=true` outside it, inl:1224-1254) -> block hash pinned -> no malicious-tx substitution (same root defense as the already-closed H8/A8). Double-spend `have_tx_keyimg_as_spent`:3488 runs BEFORE ring-sig :3549, and key images are in the non-prunable tx prefix, so double-spend protection holds independently of any pruned-data handling.

Residual (logged, out-of-charter): a narrow sync window (height within `m_blocks_hash_check.size()` but the per-block hash slot still null -> `fast_check=false`) could route a pruned tx into `check_tx_inputs`, which then HARD-REJECTS the block. Potential liveness/availability concern only, NOT inflation. Noted, not pursued.

Invariant impact: none opened/closed. I5/I3 unaffected by the removals (coverage preserved). Reinforces I1/I2 (double-spend check ordering).

Hypotheses opened/closed: H10 closed. **Lens E (recency) surface now fully exhausted - all of H8/H6/H9/H10 closed clean.** Re-ranked: open = H3/H4/H5 (BP+ math, untouched since HF15 wiring); newly-noted promote candidate = `3f964fcdb` (2026-01) bulk `are_key_images_spent()` vs per-KI path (freshest UN-audited consensus change, double-spend correctness). Lens F (BP+ transcript spec-vs-code) now due to elevate.

Delegation used: 4 Sonnet/Explore sweeps total (3 parallel per-commit `git show` + 1 focused pruned-gating verification). Raw diffs/control-flow stayed out of main loop; only compact structured summaries returned. Facts Sonnet-tagged; all 3 close verdicts + the residual judgment are Opus-made.

Next smallest action (next fire): pick the post-recency frontier - EITHER promote+audit `3f964fcdb` (bulk-KI-read vs per-KI `have_key_image()`: off-by-one/ordering -> double-spend reported unspent) since it's the freshest unaudited consensus delta, OR run Lens F BP+ transcript differential (compare `bulletproof_plus_VERIFY` Fiat-Shamir transcript against the 2020/735 paper for a missing/mis-ordered absorb). Opus to judge disagreement-potential at the top of next cycle; lean `3f964fcdb` first (cheaper, recency-justified, double-spend = in-charter).

Belief-state update: **7 inflation/double-spend shapes now closed** (H1, H2, H7, H8, H6, H9, H10). The entire recency-driven (Lens E) attack surface is now audited and clean - every recently-changed consensus area resolved to sound engineering. The frontier shifts off "recent deltas" (exhausted) and back toward (i) the one freshest UNaudited delta (`3f964fcdb` bulk KI read), then (ii) the stable BP+ crypto core via Lens F spec-vs-code + H3/H4. 0 live bugs, 0 blockers (all work read-only). Strong, clean stopping point.

## Cycle 9 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H11 (`3f964fcdb` bulk are_key_images_spent vs per-KI double-spend check)

Starting question: does the new LMDB bulk `are_key_images_spent` batch read (`3f964fcdb`, 2026-01, the freshest unaudited consensus-adjacent delta) agree exactly with the per-KI double-spend gate, or can a batch divergence (ordering / dedup / short-circuit / fail-open-on-error / mempool-vs-chain scope) report a spent key image as unspent and admit a double-spend?

Recon (1 Explore/Sonnet sweep, read-only `git show` + dual-path trace, re-check tag): diffed the commit, located both the batch path and the consensus per-KI gate, compared the 5 divergence modes, and traced which path consensus actually uses.

RESULT (Opus judgment): **H11 CLOSED (high confidence) - the batch path is RPC-only, NOT on the consensus double-spend gate.** -> ledger A12. The new `BlockchainLMDB::has_key_images` (`db_lmdb.cpp`:3565) is reached ONLY via `Blockchain::have_tx_keyimges_as_spent` (PLURAL, :3226) <- `core::are_key_images_spent` <- the informational `/is_key_image_spent` RPC (`core_rpc_server.cpp`:1174). The CONSENSUS double-spend gate - `check_tx_inputs`:3488 -> `have_tx_keyimg_as_spent` (SINGULAR) -> `has_key_image` (`db_lmdb.cpp`:3548) - is COMPLETELY UNTOUCHED by the commit. A false-negative in the batch (RPC) path can only mislead a wallet `rescan_spent` query; it cannot cause a double-spend. Both paths query the same `spent_keys` DUPSORT table via identical `MDB_GET_BOTH`; batch is 1:1 indexed (no off-by-one), no early-exit, dedup-safe at the DB layer. The one structural smell (fail-open: any non-zero `mdb_cursor_get` rc incl. error codes recorded as "unspent") is IDENTICAL in the pre-existing scalar path - not a regression, and not consensus-reachable. Only trap = the plural-vs-singular naming near-collision; the path separation is clean.

Invariant impact: I1 (no-double-spend) reinforced - the consensus gate is untouched and short-circuits reject-on-first-spent. None opened.

Hypotheses opened/closed: H11 closed. **Lens E (recency) surface now fully EXHAUSTED CLEAN** (H8/H6/H9/H10/H11). Re-ranked: open = H3/H4/H5 (BP+ math, stable since HF15 wiring). **Lens F (BP+ transcript spec-vs-code differential) is now the highest-value next move** - the recent-delta vein is mined out, frontier returns to the stable crypto core.

Delegation used: 1 Sonnet Explore sweep (diff + dual-path trace). Compact structured summary returned; raw diff/impl stayed out of main loop. Facts Sonnet-tagged; the close verdict is Opus-made.

Next smallest action (next fire): **Lens F BP+ transcript differential.** Read `bulletproofs_plus.cc::bulletproof_plus_VERIFY` Fiat-Shamir transcript construction (the absorb order of `V, A, A1, B, L[j], R[j]` and the challenge derivations) and diff it against the BP+ paper (`research/papers/`, 2020/735) for any missing, duplicated, or mis-ordered absorb that would (a) enable an H1-style point-malleability (a torsion/non-canonical encoding that produces a consistent challenge) or (b) feed an H3 batch-weight flaw. Delegate the transcript inventory to Sonnet; Opus does the spec-vs-code crypto judgment. Pull the 2020/735 transcript spec into the brief.

Belief-state update: **8 inflation/double-spend shapes now closed** (H1, H2, H7, H8, H6, H9, H10, H11). The complete recently-changed consensus surface is now audited and uniformly sound - caching, amount-decode, removed rules, and the bulk KI read all resolved to clean negatives or RPC-only/non-consensus. The recency lens has earned out and is exhausted. Frontier pivots to the STABLE BP+ crypto core via Lens F (spec-vs-code transcript differential) - the highest-disagreement-potential unmined territory, where a subtle Fiat-Shamir or batch-weight flaw would live if one exists. 0 live bugs, 0 blockers (all read-only). Clean stopping point; next fire = Lens F.

## Cycle 10 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: Lens F (BP+ Fiat-Shamir transcript spec-vs-code differential)

Starting question (Frozen-Heart class): does `bulletproof_plus_VERIFY`'s FS transcript bind every value the BP+ 2020/735 soundness proof assumes bound (esp. the value commitment V before the y/z challenges), in the right order - or is something soundness-relevant omitted/mis-ordered, enabling an out-of-range proof to verify?

Recon (2 parallel Explore/Sonnet sweeps, re-check tag): (1) extracted the paper's exact transcript spec + soundness assumptions from `bulletproofs-plus-2020-735.pdf` (messages order, challenge derivations, verification eq, point-validity & batching assumptions); (2) line-numbered inventory of the code's FS transcript construction, point decode, MSM, and batch weights in `bulletproofs_plus.cc`. Both sweeps independently converged on the same 4 hot spots.

RESULT (Opus crypto judgment): **Lens F BP+ transcript = SOUND against Frozen-Heart; H3 CLOSED; H1 transcript residual definitively retired.** -> ledger A13 (transcript binding) + A14 (batch soundness).
- **V IS bound before the challenges (the decisive fact):** `transcript_update(transcript, hash_to_scalar(proof.V))` at :841 runs BEFORE `y` is derived at :842 (which absorbs `A`). This satisfies the paper's core soundness requirement ("A fixed & V public before y,z", App.D p.35). Pre-hashing V through keccak is binding-equivalent (collision-resistant). NOT the Frozen-Heart omission.
- **`z=keccak(y)` (:844), transcript register overwritten:** sound. `y=H(initial ‖ H(V) ‖ A)` already binds V,A; z downstream of y transitively binds them; an attacker can't vary z independently of a committed (V,A). Each round absorbs `L[j],R[j]` (:858-862) before its challenge; `e` absorbs `A1,B` (:865). Prover (:584/:600) builds the IDENTICAL transcript -> no prover/verifier disagreement.
- **No subgroup check; `scalarmult8` clears cofactor (:931-939):** not exploitable - same structure as the already-closed A5, now extended to ALL BP+ points (V,A,L,R,A1,B). Transcript absorbs raw bytes pre-decode (correct for FS); the MSM operates on 8·P (torsion annihilated) in the prime-order subgroup. Torsion only re-randomizes (uncontrollable) challenges; it can neither forge an out-of-range proof nor give useful malleability.
- **Batch weights (H3):** `weight=skGen()` per proof (:922), fresh LOCAL randomness drawn after the proof is committed, applied uniformly to that proof's MSM scalars; final `multiexp==identity` (:1097). Schwartz-Zippel: a proof with residual!=identity survives the weighted sum w/ prob <=1/ell (~2^-252); independent weights => no cross-proof cancellation; single==batch-of-one. Local-random weights are STRONGER than FS-derived (unpredictable to prover). **H3 killed as a divergence vector.**

Invariant impact: **I5 (range proof binds amounts) POSITIVELY CONFIRMED** for BP+ - not merely "no bug found" but the binding the soundness proof requires is demonstrably present (V in transcript before challenges) and batch verification is Schwartz-Zippel-sound. I8 (parse==verified) reinforced (raw-bytes-in-transcript + cofactor-clear).

Hypotheses opened/closed: H3 closed; H1's transcript residual definitively closed (the original "raw bytes hashed before cofactor clearing" worry is exactly what makes FS sound here). Re-ranked: 1=H4 (M-padding/aggregation-cap off-by-one - the last uncovered BP+ structural lead), 2=H5 (version-routing), then Lens F parts 2-3 (CLSAG external-assumption confirm; disclosure-shape pass).

Delegation used: 2 Sonnet/Explore sweeps (1 paper-spec extraction reading the PDF; 1 code transcript/MSM/weight inventory). Compact structured summaries returned; the PDF and full verifier body stayed out of the main loop. Facts Sonnet-tagged; the spec-vs-code crypto verdict is Opus-made. Residual micro-check logged (low priority): exact A-hat/V coefficient `-e^2·z^(2j+1)·y^(MN+1)` (:961) vs paper Eq.12 - structurally matches and is covered by the BP+ impl audit; a wrong coefficient would fail honest proofs.

Next smallest action (next fire): **H4** - read `bulletproof_plus_VERIFY` ~:849-885 (`maxMN`, `logM` derivation loop, `M`/`V.size()` guards, the `L.size()==6+logM` and `max_length<32` checks) and `expand_transaction`'s output-count binding; determine whether the power-of-two padding of outputs to M can mismatch the actual output count or admit an unconstrained padded commitment (off-by-one at 16/17 outputs or near powers of two). Delegate the structural inventory to Sonnet; Opus judges whether padded commitments are forced into both the proof and the balance.

Belief-state update: **10 shapes now closed** (8 inflation/double-spend + H3 batch-divergence + H1-transcript), 0 live bugs, 0 blockers (all read-only). Major milestone: the BP+ verifier's Fiat-Shamir soundness is now POSITIVELY established against the paper (the highest-yield "Frozen-Heart" check came back clean - V is bound, batch is sound, torsion is neutralized). The two pillars of inflation protection - range proof (I5) and balance (I6) - are both now affirmatively grounded for the live BP+ path. Remaining open surface is narrow and structural: H4 (M-padding off-by-one), H5 (version-routing), and Lens F parts 2-3 (CLSAG/disclosure idiom). Strong, clean stopping point; next fire = H4.

## Cycle 11 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H4 (BP+ M-padding / aggregation-cap off-by-one)

Starting question: can the power-of-two padding of outputs to M in `bulletproof_plus_VERIFY` mismatch the real output count, or admit an unconstrained padded commitment, letting an attacker slip an extra/out-of-range value past the range proof into the balance?

Recon (2 sequential Explore/Sonnet sweeps, re-check tag): (1) full count-binding chain + padding derivation + boundary table + multi-proof; (2) focused V-provenance verification across every consensus BP+ verifier call site (the residual the first sweep flagged).

RESULT (Opus judgment): **H4 CLOSED (high confidence). Count/padding binding is TIGHT; no off-by-one; no unconstrained padded slot; range-proven V is always the balance-summed outPk.mask.** -> ledger A15.
- **No off-by-one:** `logM`/`M` loop (`bulletproofs_plus.cc`:848-850) backed by the double-sided guard `M/2 < V.size() <= M` in `n_bulletproof_amounts_base` (`rctTypes.cpp`:258-268) -> M forced to exact next-pow2 >= V.size(); attacker cannot mis-claim `logM`/`L.size()` (the parser-vs-verifier structural-length disagreement is shut).
- **Padded slots [V.size,M-1] carry NO independent commitment:** zero-valued bit-decomposition; verifier MSM iterates only `j < V.size()` (`:952-966`). No extra value can ride a padded slot.
- **Count chain tight:** `tx.vout.size()==outPk.size()` (`check_tx_semantic`:860) -> `expand_transaction_1` forces `V.size()==vout.size()` & rebuilds `V[i]=outPk[i].mask/8` (`:167-170`), rejects `!=1` proof (:150) -> `verRctSemanticsSimple`:1367 `outPk.size()==n_bulletproof_plus_amounts`.
- **Cap 16** (`BULLETPROOF_PLUS_MAX_OUTPUTS`, `cryptonote_config.h`:207) redundantly enforced (is_canonical :239-247 / n_bulletproof_amounts_base / prover); V=17 rejected by is_canonical BEFORE the verifier. Multi-proof forbidden (exactly 1 BP+, :150/:241).
- **V-provenance (flagged residual, verified clean):** `V` is absent from the wire (`FIELD(V)` commented `rctTypes.h`:232/267) and always reconstructed from `outPk.mask`; the base-only parse that skips reconstruction is used ONLY for pruned txs (blocked pre-verify by `VER_ASSERT(!tx.pruned)`); parsed-tx caches / pool-supplement hold already-expanded objects; the input-verification cache elides only ring-sig (`verRctNonSemanticsSimple`), not the BP+ semantics check. NO stale-V path found across all call sites (verBulletproofPlus reached only via verRctSemanticsSimple <- ver_mixed_rct_semantics <- ver_non_input_consensus). Boundary {1,2,15,16,17} all correct.

Invariant impact: **I5 (range binds amounts) + I6 (balance) binding now exhaustively confirmed structurally** for BP+; strengthens A1/A3 (V-provenance now proven across every verifier call site, not just "not serialized").

Hypotheses opened/closed: H4 closed. Re-ranked: 1=H5 (version-routing / checks-coverage grid - last ranked open); then the disclosure-shape pass (divergent search for a NOVEL shape). Lens F part 2 (CLSAG external-assumption) demoted (only corroborates closed H8).

Delegation used: 2 Sonnet/Explore sweeps (count-binding/padding inventory; V-provenance call-site trace). Compact summaries returned; verifier body + serialization macros stayed out of main loop. Facts Sonnet-tagged; the close + V-provenance verdict are Opus-judged.

Next smallest action (next fire): **H5** - build/fill the `checks-coverage.md` version-routing grid: for each consensus-accepted RCT type (Full/Simple/Bulletproof/Bulletproof2/CLSAG/BulletproofPlus) and hf path, which range check + which balance check applies, and is any (type,check) cell "not applied" or weaker on a still-reachable sync path? Delegate the routing-grid inventory to Sonnet (which `verRct*` branch each type hits, what range/balance call each makes); Opus judges whether any reachable cell is weaker. Then the disclosure-shape idiom pass.

Belief-state update: **11 shapes now closed**, 0 live bugs, 0 blockers (all read-only). The entire BP+ range-proof attack surface (transcript, batch, structural count/padding) is now closed, and the recency (Lens E) surface was exhausted earlier - so both inflation pillars (range I5 + balance I6) are affirmatively grounded for the live CLSAG/BP+ path. Remaining ranked surface is narrow: H5 (version-routing coverage across historical RCT types reachable during sync) + the disclosure-shape pass (best remaining shot at a novel hypothesis class). After those, the ranked/recency/spec-vs-code surfaces are all mined out and a strategy-review blocker is warranted to pick the next research vector (CLSAG/MLSAG algebra, key-image linkability, fee/overflow arithmetic, tx_extra/serialization edges). Strong, clean stopping point; next fire = H5.

## Cycle 12 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H5 (RCT-type version-routing coverage)

Starting question: is there a consensus-reachable (RCT type, check) cell that applies a WEAKER or SKIPPED range/balance check than the live BP+/CLSAG path - and is it reachable for a NEW tx (the old-vs-new version-routing inflation shape)?

Recon (1 Explore/Sonnet grid sweep, re-check tag): built the definitive RCT-type routing grid (enum, per-type range+balance dispatch, hf-gating, grandfathered exemption, reachability). Durable grid -> `audit/checks-coverage.md` section D.

RESULT (Opus judgment): **H5 CLOSED (high confidence). Version routing is sound; no weaker cell reachable for a new tx.** -> ledger A16.
- **Only BP+ survives at the tip:** `check_tx_outputs` (`blockchain.cpp`:3106-3201) applies 5 sequential hf-gates with NO fall-through; at HF16 only `RCTTypeBulletproofPlus`(6) is accepted (borromean rejected hf>8; BP hf>10; <=BP2 hf>13; is_rct_bulletproof{3,4,5} hf>15).
- **Balance is unconditional for every simple type:** `equalKeys(sumPseudoOuts,sumOutpks)` (`rctSigs.cpp`:1416) runs for all types 2-6 BEFORE the range-proof dispatch (:1421-1460, a closed type-conditional branch BP+/BP/Borromean - no default-accept). Every reachable type runs BOTH a range proof AND a balance check.
- **Legacy types reachable only via checkpointed sync:** types 1-5 are gated out for new txs; reachable only when syncing historical blocks whose hashes are pinned by compiled-in checkpoints -> no malicious new-tx injection (same root defense as H8/A8). Grandfathered exemption = fixed 2-hash list (`blockchain.cpp`:3159-3166), no preimage generalization.
- **Full(1) balance-in-MLSAG subtlety judged non-vector:** Full encodes balance in the MLSAG last row (`verRctMG`:1319/:826-835) rather than an explicit equalKeys, but it's doubly gated out (rejected for new txs since hf9; historical Full txs in deep checkpoints) and is the settled 2017 RingCT construction (MRL-0005, prove/verify matrix symmetric). Not a live inflation vector.

Invariant impact: **I7 (version routing) CONFIRMED sound** over I4/I5/I6; the routing grid in `checks-coverage.md` section D is now traced+closed (was Sonnet-seed). No invariant left open in that doc's version-routing angle.

Hypotheses opened/closed: H5 closed. **ALL ranked hypotheses H1-H11 now closed.** Re-ranked: only the disclosure-shape idiom pass (Lens F part 3) remains queued; after it, the ranked/recency/spec-vs-code/routing surfaces are fully mined out -> a strategy-review blocker for the human is warranted to choose the next vector.

Delegation used: 1 Sonnet Explore grid sweep (enum + per-type routing + hf-gating + reachability). Compact grid returned; the verRct dispatch bodies + gating logic stayed out of main loop. Facts Sonnet-tagged; the routing-sound verdict is Opus-judged.

Next smallest action (next fire): **disclosure-shape pass** - read the 3 disclosure writeups in `research/papers/` (2017 key-image, 2018 burning-bug, 2018 0.13 multi-count/inflation) for the IDIOM of each shipped bug; map each to which invariant (I1-I8) it broke; look for an analog in the current pinned code NOT yet covered by H1-H11. Delegate the writeup summarization to Sonnet (extract: root cause, broken invariant, the code-shape); Opus judges whether each has a live analog. THEN append a strategy-review blocker to BLOCKERS.md proposing the next research vector (recommend fee/money-supply uint64 overflow across a block, or coinbase/emission `validate_miner_transaction`, as freshest-unmined) for the human to steer in the morning.

Belief-state update: **12 shapes now closed** (H1-H11 all resolved + the V-provenance/routing confirmations), 0 live bugs, 0 blockers. MILESTONE: the four systematic lenses are exhausted clean - ranked hypotheses (H1-H11), recency/git-delta (Lens E: H8/H9/H10/H11), spec-vs-code (Lens F BP+ transcript+batch), and version-routing (H5). Both inflation pillars (range I5 + balance I6), double-spend (I1/I2), and verification-cache coverage are all affirmatively sound for the live path. The audit has moved from "find the obvious door" to "all enumerated doors are shut" - remaining yield is in the divergent disclosure-shape pass (next) and then human-steered new vectors (fee/emission arithmetic, CLSAG algebra, serialization edges). Strong, clean stopping point; next fire = disclosure-shape pass, then strategy-review blocker.

## Cycle 13 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: disclosure-shape pass (Lens F pt3) + strategy-review blocker

Starting question: do the 3 historical Monero disclosure idioms (2017 key-image torsion; 2018 burning bug; 2018 multiple-counting) have a live analog in the pinned consensus code NOT already covered by H1-H11?

Recon (1 Explore/Sonnet sweep reading the 3 `disclosure-*.html` writeups, re-check tag): extracted per-bug root cause / code-shape / broken invariant / fix / generalizable pattern.

RESULT (Opus judgment): **No uncovered consensus-inflation analog. Disclosure-shape pass = clean negative, with a sharp redirect.** -> ledger A17.
- **2017 key-image torsion** (the ONLY consensus-inflation bug of the three) = exactly our H7; its fix `scalarmultKey(ki,l)==identity` is present & load-bearing (A6). We rediscovered it independently as H7 - validates coverage. Broader "EC point as uniqueness guard w/o subgroup check" pattern covered: KI (A6), commitments (A5), BP+ points (A13). Consensus does NOT compare output one-time keys for uniqueness (dup stealth addrs are permitted = the burning bug itself).
- **2018 burning bug** = wallet/exchange-accounting layer, supply unaffected (per writeup); at consensus it actually shows I1 WORKING (the duplicate key image is rejected). Out of charter.
- **2018 multiple-counting** (2 variants) = wallet-RPC layer; consensus never derives amounts from tx_extra or dup/dummy tx-pubkeys, and the balance is commitment-based with bound counts (A15). No consensus reach.
- **REDIRECT (the real value):** the one consensus-weighted idiom family is amount/money ARITHMETIC. The tx-level balance is closed (commitment-based), but the BLOCK-level money checks (`checks-coverage.md` §B: coinbase<=reward+fees, fee-sum, emission schedule) are still only `seed` - never inventoried. Promoted as **H12** (block-level emission/fee/overflow), now rank 1.

Invariant impact: none newly closed; A17 confirms our invariant coverage maps onto the real historical consensus-inflation idiom (torsion KI = H7). Surfaces a gap in COVERAGE BREADTH: block-level (emission) money conservation, distinct from the tx-level RingCT balance we've exhausted.

Hypotheses opened/closed: disclosure pass closed (clean negative). **H12 OPENED + promoted rank 1** (block-level money arithmetic). All ranked H1-H11 remain closed.

Strategy: the RingCT-centric inflation surface is now mined out across all four lenses. Logged a **strategy-review blocker** (BLOCKERS.md, 2026-06-06 07:00) for the human: confirm/redirect the next vector. Proceeding on the unblocked default (H12) next cycle; alternatives offered = CLSAG/MLSAG algebra, key-image linkability, serialization edges, or a disclosure-readiness negative-results writeup.

Delegation used: 1 Sonnet Explore sweep (read + summarize the 3 HTML writeups). Compact per-bug structure returned; the writeup bodies stayed out of main loop. Facts Sonnet-tagged; the "no live analog" + redirect verdict is Opus-judged.

Next smallest action (next fire): **H12** - inventory `validate_miner_transaction` (`blockchain.cpp`:1379) + `get_block_reward` (`cryptonote_basic_impl.cpp`) + the block fee-summation; check every addition for uint64 overflow guards and whether a crafted set of per-tx plaintext fees or coinbase outputs can wrap the sum or evade the `coinbase <= block_reward + total_fees` bound; confirm the emission/tail schedule is enforced exactly (no tail-boundary off-by-one). Delegate the arithmetic/guard inventory to Sonnet; Opus judges overflow-safety. (This is unblocked read-only work; the strategy blocker is informational, not gating.)

Belief-state update: **12 shapes closed, 1 new hypothesis opened (H12), 1 strategy blocker logged**, 0 live bugs. The audit has fully cleared the RingCT tx-level inflation surface (range, balance, double-spend, caching, routing) across all four systematic lenses - a strong affirmative-soundness result. The disclosure-shape pass confirmed our coverage matches the one historical consensus-inflation idiom and redirected attention to the one un-inventoried consensus money surface: BLOCK-level emission/fee arithmetic (H12), which is categorically different from the tx-level RingCT machinery and the natural next frontier. First open blocker of the run is a (non-gating) strategy-review request for the morning. Clean stopping point; next fire = H12.

## Cycle 14 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H12 (block-level money arithmetic - emission/fee/overflow)

Starting question: can a miner mint more than block_reward + total_fees - via a uint64 overflow, off-by-one, or missing guard in the coinbase/emission/fee machinery (the block-level money conservation, distinct from the tx-level RingCT balance already cleared)?

Recon (1 Explore/Sonnet sweep, re-check tag): inventoried `validate_miner_transaction`, `get_block_reward`, the block fee-summation, `already_generated_coins` accounting, and the overflow helpers, with the arithmetic quoted.

RESULT (Opus judgment): **H12 CLOSED (high confidence). Block-level money conservation is sound against inflation.** -> ledger A18; checks-coverage §B now traced.
- **Coinbase bound** `base_reward+fee < money_in_use` => reject (`blockchain.cpp`:1413, strict `<`; HF13+ enforces EXACT equality :1421). Correct, no slack.
- **Emission** correctly capped: `already_generated_coins <= MONEY_SUPPLY` (:4297), no off-by-one; advanced by `base_reward` (emission only, NOT coinbase+fees). `get_block_reward` failure always checked (:1408).
- **Block-weight penalty** can ONLY reduce reward: by AM-GM `(2m-c)c <= m^2` so `reward = base_reward·(2m-c)c/m^2 <= base_reward` (asserted :125). Never inflates; mainnet weight limits preclude the `multiplicand` multiply overflowing.
- **Coinbase output sum** overflow-guarded by `check_outs_overflow` (`cryptonote_format_utils.cpp`:890) in prevalidate (:1367), BEFORE the bound check.
- **Fee-sum overflow (the weakest link):** `fee_summary += fee` (:4260) and `base_reward+fee` (:1413) are unguarded uint64 adds, BUT overflow is UNREACHABLE: Σ(block fees) <= Σ(real inputs consumed) <= total emitted < 2^64 (no in-block double-spend + outputs range-proven [0,2^64) + emission cap). Reaching the wrap would already require breaking inflation by another route. Defense-in-depth gap, not a vector.

Invariant impact: **I6 extended to the BLOCK level** (money conservation across coinbase+fees+emission), complementing the tx-level balance. Emission cap affirmatively sound.

Hypotheses opened/closed: **H12 closed. ALL hypotheses H1-H12 now closed; no ranked open hypothesis remains.** Two NON-inflation observations recorded in NEW `audit/hardening-notes.md` (HN1 missing fee-sum overflow guard - unreachable; HN2 alt-chain `already_generated_coins` over-count = deflationary). These are hardening-suggestion candidates for an eventual disclosure-readiness report, explicitly NOT live bugs.

Delegation used: 1 Sonnet Explore sweep (coinbase/emission/fee arithmetic inventory). Compact quoted-arithmetic summary returned; the function bodies stayed out of main loop. Facts Sonnet-tagged; the soundness verdict + the fee-overflow unreachability proof are Opus-made.

Next smallest action (next fire): the systematic surface (4 lenses + block-money) is now fully mined out with 0 live bugs. The PRESSING strategy-review blocker (BLOCKERS.md) governs the next move. Recommended: **(e) start a disclosure-readiness / negative-results writeup** - synthesize ledger A1-A18 into a structured "what was checked, what was proven affirmatively sound, residual hardening notes" report (a real milestone deliverable now that the surface is cleared). If continuing to hunt instead, a genuinely NEW hypothesis class must be ideated (the four lenses are spent): candidates = CLSAG/MLSAG signature algebra (b), key-image linkability (c), tx_extra/serialization parse-vs-verify (d). Update the strategy blocker to reflect H12 done.

Belief-state update: **13 shapes closed, 0 live bugs, 1 (now-pressing) strategy blocker.** MAJOR MILESTONE: the entire systematically-enumerated inflation/double-spend surface is exhausted clean - RingCT range+balance (tx level), double-spend + key-image subgroup, verification-cache coverage, version routing, the 3 historical disclosure idioms, AND block-level money conservation (coinbase/emission/fee). The audit's affirmative result: across every door we enumerated, Monero's anti-inflation invariants hold, and the one consensus-inflation idiom in Monero's history (2017 torsion KI) is correctly fixed and load-bearing. Remaining yield requires either (e) packaging the negative result as a disclosure-readiness deliverable, or genuinely novel attack-surface ideation beyond the four lenses. No live bug found. Clean, significant stopping point; next fire = (e) writeup OR new-vector ideation per the strategy blocker.

## Cycle 15 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H13 (NEW) CLSAG verification-equation soundness (Lens F applied to the ring signature)

Steering note: rather than default to the (e) writeup, redirected this cycle into the one genuinely-unmined high-value surface - the CLSAG verification EQUATION (H7 confirmed the KI subgroup check exists, but the ring-sig equation itself was never audited). A forgery/binding gap = spend without owning a ring member, or key-image malleability = de-facto inflation. A premature "all sound" report before auditing the ring-sig core would be unjustified.

Starting question: does `verRctCLSAGSimple` bind every element the CLSAG soundness proof (2019/654) requires - full ring P+C, I, D, C_offset, message (outputs/pseudoOuts/fee), L and R each round - or is something omitted (Frozen-Heart) enabling forgery?

Recon (2 parallel sweeps, re-check tag): (1) paper spec - CLSAG Verify algorithm, mu aggregation, round challenge, L/R formulas, soundness assumptions, + the Aumasson&Vennard audit findings; (2) code inventory - `verRctCLSAGSimple` (`rctSigs.cpp`:875-983) mu_P/mu_C + round-challenge hash assembly, L/R, closure, I/D handling, and what `get_pre_mlsag_hash` binds. Both converged: all elements bound.

RESULT (Opus crypto judgment): **H13 CLOSED (high confidence). CLSAG verification is sound - no forgery / key-image-binding gap.** -> ledger A19.
- mu_P/mu_C = H(domain ‖ full ring P ‖ full ring C_nonzero ‖ I ‖ D ‖ C_offset) (:904-927) - binds entire ring + both key images + pseudoOut (paper requires Q‖I‖D; code binds C_offset too).
- Round challenge = H("CLSAG_round" ‖ ring P ‖ ring C ‖ C_offset ‖ message ‖ L ‖ R), with message + both L,R bound EVERY round (:929-976). Matches paper.
- L_i/R_i match paper formulas; closure `c_n==sig.c1` (:982).
- `message`=get_pre_mlsag_hash binds tx-prefix + fee + pseudoOuts + outPk + range proof (:602-679) => non-malleable; the commitment-to-zero (C_i−C_offset) ties the input to the balance equation.
- I: explicit external subgroup check (A6, used raw in R_i). D: cofactor-cleared via scalarmult8 (:897) => auto prime-order; D is NOT a double-spend index, so the absent explicit l·D check is NOT a gap (the asymmetry I-explicit vs D-cleared is exactly correct: raw-use needs the check, cleared-use makes it automatic). Non-zero mu negligible under keccak RO; zero round-challenge rejected (:977).
- Independent corroboration: the Aumasson&Vennard CLSAG audit reviewed this exact function and found "no major security issues."

Invariant impact: **I3 (input validity / spend authorization) affirmatively grounded** for the live CLSAG path; reinforces I1/I2 (the key-image binding into R_i + the external subgroup check together prevent forgery and torsion double-spend). The ring-signature core - the last genuinely-unaudited consensus crypto - is now cleared.

Hypotheses opened/closed: **H13 opened+closed (CLSAG sound). ALL H1-H13 now closed.** MLSAG (legacy types 2-4) noted as reachable only via checkpointed sync (A16/H5), not a new-tx vector.

Delegation used: 2 Sonnet/Explore sweeps (paper-spec extraction reading the 2 PDFs; code verifier inventory). Compact structured summaries returned; PDF + verifier body stayed out of main loop. Facts Sonnet-tagged; the spec-vs-code soundness verdict + the D-asymmetry resolution are Opus crypto-judged.

Next smallest action (next fire): the ring-sig core is now cleared, so the (e) disclosure-readiness / negative-results writeup is NO LONGER premature and is the recommended next move - synthesize ledger A1-A19 (+ hardening-notes HN1/HN2) into a single reviewable deliverable: scope, method (4 lenses + block-money + ring-sig), per-invariant affirmative-soundness findings, and the 2 hardening suggestions. If continuing to hunt instead, the next genuinely-new class would be the multisig `proveRctMG`/`proveRctCLSAG` multisig path or stealth-address/output-key edge cases. Updated the strategy blocker to note the ring-sig gap is now closed.

Belief-state update: **14 shapes closed, 0 live bugs.** The audit has now cleared not just the four systematic lenses but ALSO the previously-unaudited ring-signature core (CLSAG verification equation), which was the one genuine gap. Affirmative result across the entire consensus inflation/double-spend surface: range proof, tx balance, block-level money conservation, double-spend + key-image subgroup, CLSAG spend-authorization, verification-cache coverage, version routing, and the historical disclosure idioms. No live bug. The (e) disclosure-readiness writeup is now the well-justified next deliverable (the ring-sig core being cleared removes the prior "premature" objection). Strong, clean, significant stopping point; next fire = (e) writeup (default) or multisig/stealth-address ideation per the strategy blocker.

## Cycle 16 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: (e) capstone audit report + invariant-map finalization

Steering note: with the ring-sig core cleared (H13/C15), the (e) writeup is no longer premature. Fresh judgment on the two remaining "fresh" candidates: BOTH are wallet-layer, NOT consensus-inflation - a multisig tx is byte-indistinguishable at consensus (verified by the same audited CLSAG verifier); stealth-address derivation is sender/receiver-side (consensus sees an opaque output key; the known dup-stealth/burning bug is wallet-layer). So the CONSENSUS inflation surface is genuinely exhausted, and the capstone report is the right move.

Action (Opus synthesis, no subagent - all state in-context from the ledger): wrote **`FINDINGS.md`** - the negative-results + hardening report: scope/method (5 lenses + crypto core), the I1-I9 affirmative-soundness table, the H1-H13 closed-hypothesis table (each ledger-cited), the 2 hardening notes (HN1/HN2) as the only upstream-worthy artifacts, an explicit coverage-boundary section (multisig / stealth-address / legacy-MLSAG / tx_extra = out of consensus-inflation scope and why), and the conclusion. Also FINALIZED `audit/invariant-map.md`: I1/I3/I4/I5/I7/I8 seed->confirmed with cites; B1/B2/B3 seed->confirmed (H12).

RESULT: the audit's affirmative result is now consolidated into a single reviewable deliverable. No new code investigated this cycle (synthesis/finalization), so no new ledger entry; FINDINGS.md is the cross-reference of A1-A19.

Invariant impact: all of I1-I8 (+ I9 block-money, + B1-B3) now marked **confirmed** in the invariant-map - the map no longer has any open/`seed` anti-inflation invariant.

Hypotheses opened/closed: none (capstone). All H1-H13 remain closed.

Delegation used: none (pure Opus synthesis of in-context durable state - the rules push large READS to subagents, but the judgment/writeup is core Opus work).

Next smallest action (next fire): the consensus inflation audit is COMPLETE with a clean negative + report. Options for the human (strategy blocker still open): (i) accept the negative result and treat HN1/HN2 as the only upstream items (recommend a low-priority hardening note to MRL); (ii) commission a 100%-closure pass over the explicitly-out-of-scope edges (legacy MLSAG balance-in-last-row differential; multisig aggregation) - low expected inflation yield; (iii) re-point the harness at a DIFFERENT target (a newer monero pin, a different consensus component like difficulty/timestamp, or a different protocol). Absent steer, the next fire should either polish/HTML-render FINDINGS.md for review or pause - there is no remaining unblocked consensus-inflation hypothesis to pursue. Updated the strategy blocker to reflect the report is delivered.

Belief-state update: **14 shapes closed, 0 live bugs, audit report delivered (`FINDINGS.md`), invariant-map finalized (all confirmed).** The systematic consensus inflation/double-spend audit of monero `101e6071` is COMPLETE: range proof (I5), tx balance (I6), block-level money conservation (I9/B1-B3), double-spend + key-image subgroup (I1/I2), CLSAG spend-authorization (I3), amount well-formedness (I4), version routing (I7), parse==verified (I8) - all affirmatively sound on the live path; the one historical consensus-inflation idiom (2017 torsion KI) is correctly fixed and load-bearing. No live inflation bug found anywhere in scope. Two non-inflation hardening notes recorded for upstream. The hunt has reached a genuine, well-documented terminus; further inflation yield would require a new target or accepting the negative result. Clean, final-for-this-target stopping point.

## Cycle 17 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: verify the one unverified load-bearing fact (legacy-type checkpoint coverage)

Steering note: audit complete, but FINDINGS §5 / H5 / A16 leaned on "legacy types reachable only via checkpoint-protected sync" as REASONING, never verified. With no in-scope hypothesis left and human steer pending, the highest-value unblocked move is to verify (or break) that single load-bearing claim - rigor over idling. If a coverage gap existed, it would be a genuine lead (a window where legacy MLSAG/Borromean soundness becomes live).

Starting question: is there ANY height where a legacy RCT type (1-5) is permitted by `check_tx_outputs` AND the block is neither hash-pinned (compiled hash-of-hashes) nor checkpoint-protected (reorg gate)?

Recon (1 Explore/Sonnet sweep, read-only, re-check tag): HF heights, compiled hash-of-hashes coverage, hardcoded checkpoints + max-reorg-depth rule.

RESULT (Opus judgment): **VERIFIED - legacy types are doubly-unreachable with ~1M-block margin. No gap.** -> ledger A20 (backs A16/H5/I7).
- Last legacy-permitted height = 2,689,607 (CLSAG banned at HF16, height 2,689,608; `hardforks.cpp`:74-75, `check_tx_outputs`:3191-3201).
- Compiled hash-of-hashes covers heights 0..3,661,823 (7152×512; `cryptonote_config.h`:202, `blockchain.cpp`:5535-5542) -> every legacy block hash-pinned, +972,216 margin -> no tx substitution.
- Last hardcoded checkpoint 3,661,900 (`checkpoints.cpp`:273) + `is_alternative_block_allowed` (:139-152, called `blockchain.cpp`:1934) rejects any alt block at height <= last checkpoint -> deep reorg to legacy heights blocked.
- Two INDEPENDENT protections, both cover the full legacy range. Null-slot fallback forces FULL verification (more conservative). No window exists.

Invariant impact: I7 (version routing) closure HARDENED from reasoning to a quantified, verified fact. Definitively confirms legacy MLSAG `verRctMGSimple` / Borromean soundness is IRRELEVANT to inflation (no attacker-chosen legacy block can be accepted) -> the "deepen MLSAG" closure option (strategy blocker (ii)) is moot for inflation.

Hypotheses opened/closed: none new (verification of an existing closure). All H1-H13 remain closed.

Delegation used: 1 Sonnet Explore sweep (HF heights + checkpoint coverage). Compact summary returned. Facts Sonnet-tagged; the no-gap verdict is Opus-judged.

Next smallest action (next fire): the last load-bearing assumption is now verified; the audit is fully airtight for this target. No in-scope hypothesis remains. Per the strategy blocker, the next move needs human steer (accept-and-report / re-target). Absent steer, the next fire should HTML-render `FINDINGS.md` (md2html util) for review, or idle. Updated FINDINGS §5 + the strategy blocker (MLSAG-deepening now moot).

Belief-state update: **14 shapes closed, 0 live bugs, audit COMPLETE and now fully verified (no remaining hand-waved claim).** Cycle 17 converted the single biggest reasoning-only step (legacy-type unreachability) into a quantified fact with ~1M-block margin and two independent mechanisms. The consensus inflation audit of monero `101e6071` is airtight: every anti-inflation invariant affirmatively sound, every legacy/edge path verifiably unreachable for new inflation, the one historical idiom (2017 torsion KI) correctly fixed. No live bug. The only remaining strategic choices are human-steer (accept / re-target); there is no unblocked in-scope hypothesis left. Genuine, verified terminus.

## Cycle 18 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: close a self-identified coverage asymmetry (INPUT-side balance count-binding)

Steering note: audit complete, but adversarial self-review of my OWN coverage found an asymmetry - A15 rigorously bound the OUTPUT side of the balance (outPk==vout==V) but I only ASSUMED the INPUT side (pseudoOuts==inputs). If an unvalidated pseudoOut could enter sum(pseudoOuts), it would inflate the input side of the balance = create money. A real, specific, in-scope residual - verified rather than assumed.

Starting question: is `sum(pseudoOuts)` (the input side of the balance) bound so that every summed pseudoOut corresponds to exactly one CLSAG-verified input - or can an extra/unvalidated pseudoOut enter and inflate?

Method: single targeted grep (no subagent needed - the answer was immediate and unambiguous).

RESULT (Opus judgment): **CLOSED - input side is count-bound, symmetric to A15.** -> ledger A21.
- `verRctSemanticsSimple` checks `pseudoOuts.size()==CLSAGs.size()` (`rctSigs.cpp`:1373; MLSAG variants :1378/:1385 + empty-guard :1386).
- `verRctNonSemanticsSimple` checks `pseudoOuts.size()==mixRing.size()` (:1495/:1497).
- mixRing.size()==vin.size() (one ring/input) => transitively vin==mixRing==pseudoOuts==CLSAGs==#key-images.
- The balance sum (:1401-1416) over pseudoOuts therefore includes exactly one pseudoOut per input, each tied to a real spent ring member by its CLSAG commitment-to-zero (D). No extra/unvalidated pseudoOut can inflate the input side.

Invariant impact: **I6 (balance) now confirmed count-bound on BOTH sides** (outputs A15, inputs A21) - previously the input side was the one assumed-not-verified leg. Closes the last self-identified asymmetry.

Hypotheses opened/closed: none new (closed a coverage residual under I6). All H1-H13 remain closed.

Delegation used: none (single grep + Opus judgment).

Next smallest action (next fire): no in-scope inflation residual remains - the balance is now verified count-bound on both sides, completing the symmetry. The audit is fully airtight. Per the strategy blocker, the next move is human-steer (accept / re-target); absent steer, HTML-render `FINDINGS.md` (md2html) for review or idle. NOTE: "report upstream" (blocker option i) is itself a charter-blocked disclosure action - cannot be done autonomously; it stays a human task.

Belief-state update: **14 shapes closed, 0 live bugs, audit airtight and now symmetric (both balance sides count-bound).** Cycle 18 closed the last residual I could find by adversarially re-reading my own coverage: the input-side balance count-binding (A21), the counterpart to the output-side A15. There is genuinely no remaining unblocked in-scope inflation hypothesis or assumed-not-verified leg. The consensus inflation/double-spend audit of monero `101e6071` is complete, verified, and internally symmetric. Awaiting human strategic steer (accept-and-report-upstream [needs human; disclosure is charter-gated] / re-target). Verified terminus - further autonomous cycles have no in-scope inflation work left.

## Cycle 19 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: package deliverable (HTML-render FINDINGS.md); no new audit content

Steering note: the audit is a verified terminus (Cycles 16-18 closed the report + the last two residuals). Per the discipline I committed to, I am NOT manufacturing a fake audit cycle. The only legitimate unblocked action is packaging: render the capstone report for the morning reviewer. Confirmed there is no remaining in-scope inflation hypothesis (re-brainstormed: range/balance/ring-sig/KI/version-routing/block-money/caching/parse-vs-verify all closed; multisig+stealth-address are wallet-layer; difficulty/timestamp is a different class = a re-target option needing steer, not autonomous re-scoping).

Action: `md2html/md2html.sh FINDINGS.md` -> `FINDINGS.html` (19KB, local artifact for browser review). Followed repo convention (rendered HTML is derived/local) by adding `FINDINGS.html` to `.gitignore` rather than committing the blob.

RESULT: deliverable packaged. No code investigated, no ledger change (this is a presentation cycle).

Invariant impact: none. Hypotheses: none. Delegation: none.

Next smallest action (next fire): **there is no remaining in-scope autonomous work.** The accept-vs-re-target decision is human-gated (open strategy blocker), and "report upstream" is a charter-blocked disclosure action. If fired again with no human steer, the correct behaviour is a MINIMAL no-op cycle: re-read BLOCKERS.md, confirm nothing changed, and STOP without fabricating findings - do NOT invent new hypotheses to stay busy. The next substantive cycle requires either (a) a human steer in BLOCKERS.md (accept / re-target to a new pin or component), or (b) a genuinely new in-scope target.

Belief-state update: **Audit COMPLETE, verified, symmetric, and now packaged (FINDINGS.html).** 14 inflation/double-spend shapes closed, 0 live bugs, every invariant affirmatively sound and every claim verified (no hand-waves). Two non-inflation hardening notes (HN1/HN2) recorded for the human to optionally forward upstream. The harness has reached the genuine end of useful autonomous work on this target; continuing requires human strategic direction (accept-and-close, or re-target). I am deliberately stopping here rather than inventing marginal work - the honest state is "done, awaiting steer."

## Cycle 20 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: verify the emission-cap INPUT provenance (last foundational leg)

Steering note: HOLD banner stood (no human steer). Before no-op'ing, applied the Cycle 17-18 discipline once more and found ONE genuine asserted-but-unverified load-bearing leg: A18 proved the emission-cap arithmetic but never traced the PROVENANCE of its input `already_generated_coins`. If a block could influence that value (present a lower supply), a miner would get a higher base_reward => inflation. This is foundational to I9, same category as the Cycle 17/18 verifications - not a no-op.

RESULT (Opus judgment): **CONFIRMED node-local; emission cap airtight end-to-end.** -> ledger A22. Main-chain coinbase validation reads `already_generated_coins = m_db->get_block_already_generated_coins(blockchain_height-1)` (`blockchain.cpp`:4277) and passes it to `validate_miner_transaction` (:4278) -> `get_block_reward` (:1408). The block carries NO supply field; the value is the node's own validated cumulative supply (LMDB), advanced only by validated base_reward and capped (:4280). Every already_generated_coins read in the file is node-local DB or node-computed alt-chain state - none block-supplied. A miner cannot present a lower supply to inflate base_reward.

Invariant impact: **I9 (block-level money conservation) foundation COMPLETED** - A18 = cap arithmetic, A22 = cap input provenance. Emission cap is now sound end-to-end.

Hypotheses opened/closed: none new (completed an existing closure's foundation). Method: 2 targeted greps, Opus judgment, no subagent.

Next smallest action (next fire): **The foundational input-provenance legs are now ALL verified** - legacy-reachability (A20), balance-count both sides (A15/A21), and emission-input (A22). I have now traced every load-bearing input I could identify; the well is genuinely dry. No remaining in-scope hypothesis or unverified assumption. Next fire should TRUE no-op (confirm no steer, stop) unless a human writes a steer or pauses the loop. Updated the HOLD banner to record A22 and that the foundational-provenance sweep is complete.

Belief-state update: **15 ledger closures (A1-A22), 14 shapes, 0 live bugs - audit airtight end-to-end including all load-bearing input provenances.** Cycle 20 closed the last foundational leg (emission-cap input is node-local, A22). I have now verified not just the checks but the PROVENANCE of every load-bearing input to those checks (amounts, counts, legacy-reachability, supply). There is genuinely nothing further in-scope to verify or assume. Verified terminus, now also provenance-complete. Awaiting human steer (accept / re-target); subsequent no-steer fires should true-no-op.

## Cycle 21 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: PHASE 2 kickoff - build the attack-angle breadth map (human steer: expand, stay zoomed-out)

Human steer (interactive): expand the audit rather than accept-close/re-target; stay ZOOMED OUT first - build a RANGE of future attack angles to wire into the process and let run, THEN zoom in. So this cycle is breadth-planning, not execution.

Action (Opus synthesis): created **`ideas/attack-angles.md`** - the prioritized inflation/double-spend attack-surface backlog (AA1-AA14, 3 tiers), built on the Phase-1 meta-learning (every per-mechanism check passed -> residual risk is in the primitives/encodings/interactions treated as axioms). Tier 1 (unmined, direct): AA1 key-image byte non-canonicality -> double-spend; AA2 scalar canonicality; AA3 deserialization strictness; AA4 consensus non-determinism -> fork -> double-spend; AA5 ring-member/output validity. Tier 2 (deeper edges of closed areas): AA6 mempool-vs-block, AA7 arithmetic-at-extremes, AA8 HF-transition window, AA9 reorg/alt-chain asymmetry, AA10 Lens D sweep. Tier 3 (axiom/different-class/out-of-charter, mapped not worked): AA11 primitives, AA12 RNG, AA13 difficulty/timestamp, AA14 wallet-layer. Spearpoint cluster = byte/encoding/determinism canonicality (AA1/AA3/AA4).

Wired in: EXPANSION MODE banner + resolved the strategy blocker (BLOCKERS.md); pointer from hypotheses.md.

RESULT: Phase 2 backlog established and presented to the human for prioritization. No code investigated (planning cycle); no ledger change. Phase 1's clean negative (A1-A22, 0 live bugs) stands as the baseline.

Next smallest action: HUMAN to prioritize the AA backlog. Then zoom in: promote the chosen top angle(s) to H14+ and run the standard cycle (the AA1 key-image-canonicality sweep was drafted and is ready to fire once priorities are confirmed). Do NOT laser-execute before the human confirms priorities (per their "stay zoomed-out first" steer).

Belief-state update: Phase 1 COMPLETE (clean negative, verified, packaged). **Phase 2 OPENED** with a 14-angle prioritized backlog targeting the axiom layer the per-mechanism audit assumed. Mode switched from "hold/terminus" to "expansion." The single most promising unmined lead surfaced this cycle: AA1 (key-image byte non-canonicality -> double-spend via the byte-keyed spent-set), directly building on the A13 encoding learning. Awaiting human prioritization before drilling in.

## Cycle 22 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: lock in human-prioritized Phase-2 queue (persist steer before context clear)

Human steer (interactive): confirmed Tier 1 frontier; pulled AA10 (Lens-D control-flow sweep) up into the working frontier; added the umbrella angle "consensus object canonicalization before identity/indexing" (generalize AA1 beyond key images); run-mode = controlled breadth (1 judged hypothesis/cycle, up to 2 independent recon sweeps); AA13 parked. Human is about to CLEAR CONTEXT and re-launch the loop, so this cycle PERSISTS the steer to disk (else it's lost).

Persisted:
- `ideas/attack-angles.md`: added AA-UMBRELLA (canonicalization-before-identity, with sub-surfaces: key images, output refs, tx_hash-vs-parsed, byte-compared commitments/keys); replaced run-order with the CONFIRMED queue + controlled-breadth run-mode. Queue: H14/AA1(+umbrella) -> H15/AA3 -> H16/AA4+AA10 -> H17/AA5 -> H18/AA2; AA13 parked.
- `ideas/hypotheses.md`: seeded H14-H18 with the queue + umbrella note; flagged H14 NEXT.
- `FINDINGS.md`: reframed as PHASE-1 negative result, NOT final (Phase-2 frontier in progress).
- `BLOCKERS.md`: EXPANSION banner -> priorities CONFIRMED; execute queue from H14; loop-restart note for fresh context.
- `PLAN.md`: top banner -> Phase 2 active backlog is attack-angles.md; PLAN.md is now the methodology reference.

No code investigated this cycle (planning/persistence). The H14/AA1 two-sweep execution was drafted and ready but deferred at human request (they will restart with fresh context).

Next smallest action (next fire, fresh context): read BLOCKERS.md banner + attack-angles.md + hypotheses.md + LOG.md; START H14/AA1 - promote to a full hypothesis entry, run 2 independent sweeps (deep: key-image canonical encoding before subgroup-check + spent-key index via ge_frombytes_vartime; breadth: umbrella inventory of other decode-then-byte-identity sites), Opus-judge, ledger it.

Belief-state update: Phase 1 = closed clean negative (baseline, not final). **Phase 2 = OPEN with a human-approved prioritized queue (H14-H18) + run-mode + umbrella, all persisted to disk.** Mode: expansion, executing. The frontier is byte/encoding/determinism canonicality, starting with AA1 (key-image double-spend via the byte-keyed spent-set). Ready for fresh-context loop restart.

## Cycle 23 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H14/AA1 (+AA-UMBRELLA) - key-image byte canonicality -> double-spend

Starting question: can one key-image POINT have two DISTINCT valid 32-byte encodings that both pass consensus checks and both land as separate entries in the raw-byte-keyed spent-set, enabling a double-spend? Plus: umbrella inventory of other decode-then-byte-identity sites.

Recon (2 parallel Sonnet/general-purpose sweeps, re-check tag, EXACT code returned for Opus to judge - not Sonnet conclusions): (1) DEEP - full `ge_frombytes_vartime` body + the key-image decode path (domain subgroup check, CLSAG precomp) + the spent-set key type/lookup; (2) BREADTH/umbrella - ring-member references, tx_hash provenance, balance/commitment byte-compares, output-key uniqueness.

RESULT (Opus crypto judgment): **H14/AA1 + AA-UMBRELLA CLOSED (high confidence). Key-image encoding is canonical; no encoding double-spend.** -> ledger A23.
- **The security reduction:** spent-set is keyed on the RAW 32 bytes (`has_key_image` `MDB_val k={sizeof,&k_image}`; DUPSORT `compare_hash32` = 32-byte memcmp; `crypto::key_image` = 32-byte POD). So a double-spend via encoding requires ONE accepted KI point to have TWO valid byte strings. I judged all 3 sources of ed25519 encoding non-canonicality against the gathered `ge_frombytes_vartime` body:
  - **(1) y>=p** (the 19 values [2^255-19, 2^255)): REJECTED at decode. Limb test `crypto-ops.c`:1362-1366 (`h9==33554428 && ... && h0>=4294967277`) matches exactly p..p+18 -> `return -1`. (Verified the limb decomposition corresponds to p, not trusting the Sonnet "canonical check exists" claim from Cycle 3 - this is the standard ref10 canonical rejection.)
  - **(2) x==0 sign ambiguity:** REJECTED. Lines 1415-1416 `if (!fe_isnonzero(h->X)) return -1` when the sign bit is set on an x==0 point -> unique encoding. (Such points are order-<=2 torsion anyway, separately killed by the subgroup check.)
  - **(3) torsion (KI vs KI+T):** these are DISTINCT points (not two encodings of one); the prime-order subgroup check `l·KI==identity` (A6/H7) rejects any KI with a torsion component.
  Within the prime-order subgroup with y<p and x!=0 the compressed encoding is bijective -> exactly ONE valid encoding per accepted KI point -> the byte-keyed spent-set is a faithful identity index. The decode gate is hit by BOTH `check_tx_inputs_keyimages_domain` (via `scalarmultKey`->`ge_frombytes_vartime`) AND the CLSAG verifier (via `precomp`->`ge_frombytes_vartime`), both mandatory for any accepted tx (A8 coverage). This VERIFIES (Opus-read the rejection code) the Cycle-3 asserted-but-unread canonical-y claim.
- **UMBRELLA inventory (no new inflation site):** ring members are INTEGER-indexed (key_offsets -> DB pubkeys via `scan_outputkeys_for_indexes`, NOT attacker-supplied bytes); tx_hash is computed over CANONICAL re-serialization of the parsed struct (`calculate_transaction_hash`:1352), not the received blob; balance `equalKeys` compares RE-ENCODED sums (`addKeys`->`ge_p3_tobytes`, A2/A5); output one-time-key non-uniqueness has NO consensus check but = the known wallet-layer burning bug (A17, consensus-supply unaffected). FORWARD-FLAG -> H15/AA3: tx_hash-over-re-serialization means two distinct wire blobs could re-serialize to one canonical object/txid - exactly the deserializer-strictness question (next in queue).

Invariant impact: **I1/I2 (no double-spend / KI integrity) reinforced at the ENCODING layer** - A6 proved the subgroup check; A23 proves the byte encoding is canonical so the byte-keyed spent-set faithfully indexes logical key images. The two together close the full "torsion/encoding double-spend" surface (point-level + byte-level).

Hypotheses opened/closed: **H14/AA1 + AA-UMBRELLA closed (A23).** H15/AA3 promoted to NEXT (also inherits the A23 deserializer forward-flag). H16-H18 unchanged in queue.

Delegation used: 2 Sonnet/general-purpose sweeps (deep ge_frombytes_vartime + spent-set; breadth umbrella inventory). EXACT code returned to main loop; all 3 non-canonicality judgments + the bijectivity verdict are Opus-made. Sonnet facts tagged as evidence (the y>=p limb-correspondence was re-derived by Opus, not taken on trust).

Next smallest action (next fire): **H15/AA3** - strict tx/block/RCT deserialization. Test whether the deserializer accepts non-canonical varints (overlong), trailing bytes, duplicate/out-of-order fields, or a malformed RCT type byte - and specifically whether two distinct wire blobs can re-serialize to one canonical object (the A23 forward-flag: one txid for two blobs = benign for double-spend since deduped, but check relay/parse-vs-verify desync and any consensus-split). Delegate the serialization-strictness inventory (`BEGIN_SERIALIZE`/varint decode/trailing-byte rejection/`parse_and_validate_*` round-trip) to Sonnet; Opus judges malleability/consensus-split.

Belief-state update: **Phase 2 first angle closed clean.** 15 shapes closed total (14 Phase-1 + H14/AA1), 0 live bugs, 0 blockers. The byte/encoding-canonicality spearpoint's sharpest instance (key images) is sound: encoding is canonical, spent-set faithfully indexes, no double-spend. The umbrella confirmed the other identity sites are integer-indexed or canonically re-encoded, with one clean hand-off to H15 (deserializer strictness). Frontier advances down the queue to H15/AA3. Clean stopping point.

## Cycle 24 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H15/AA3 - deserialization strictness / canonical blob -> malleability / consensus-split

Starting question: can the tx/block deserializer accept a non-canonical wire blob (overlong varint, trailing bytes, malformed RCT type) such that (a) two byte-blobs encode one tx with different txids (malleability), or (b) one node accepts while another rejects -> chain split -> double-spend? Plus the A23 forward-flag: txid is over re-serialization, so can two distinct blobs map to one canonical object?

Method note (new delegation discipline applied): this is a LOAD-BEARING completeness enumeration, so DOUBLE-COVERED with 2 Sonnet sweeps under DIFFERENTLY-framed briefs (sweep A: varint overlong + blob round-trip + trailing-byte; sweep B: RCT-type dispatch + store/relay form + does the parsed struct retain raw bytes). Both required verbatim anchors + a coverage proof + a COMPLEMENT (what is NOT checked) + a DID-NOT-EXAMINE list, and were forbidden from concluding "safe." Opus re-derived the varint overlong logic independently (calibration spot-audit).

RESULT (Opus judgment): **H15/AA3 CORE CLOSED (high confidence) for the inflation-relevant surface; 2 residual enumerations carried (honest partial, NOT a blanket safe-stamp).** -> ledger A24.
- The inflation risk is consensus-split (node A accepts, node B rejects -> fork -> spend-on-each-fork). NEGATIVE because the non-canonical forms are rejected DETERMINISTICALLY in the parser EVERY node runs identically:
  - **Overlong varint rejected:** `read_varint` (`common/varint.h`:107-109) `if (byte==0 && shift!=0) return EVARINT_REPRESENT`; `serialize_uvarint` (`binary_archive.h`:150) requires `1<=read_varint`. **Opus-reverified:** every non-minimal varint must terminate in a zero 7-bit group at shift!=0, so this catches them all (worked: 0x80 00, 0x81 00, 0x81 80 00 all reject). Sonnet's varint analysis was correct on re-derivation (calibration: varint task class reliable here).
  - **Trailing bytes rejected:** `::serialization::serialize` (`serialization.h`:361-366) -> `check_stream_state(ar,false)` -> requires `ar.eof()` (`binary_archive.h`:105 = `bytes_.empty()`); unconditional on `parse_and_validate_tx_from_blob` overloads 1&2 + `parse_and_validate_block_from_blob`.
  - **Malformed RCT type rejected:** `serialize_rctsig_base` (`rctTypes.h`:339-340) + `serialize_rctsig_prunable` (:437-438) whitelist `type in {0..6}` else `return false` (7-255 all rejected at parse).
- **Store/relay use the RECEIVED bytes** (not re-normalized): tx_pool add_tx stores the `handle_incoming_tx` blob; relay (`cryptonote_protocol_handler.inl`:970/974) moves the received blob; only miner_tx is re-serialized (`blockchain_db.cpp`:276). This is SAFE precisely because canonicality is enforced in the shared parser BEFORE acceptance -> only canonical blobs ever propagate, so no cross-node disagreement. And positional binary archive (no field tags) + canonical varints + no-trailing => the parse is INJECTIVE (one struct <-> one valid blob) => no two-blobs-one-txid malleability (closes the A23 forward-flag).
- **RESIDUALS (explicitly NOT closed - the "demand the complement" discipline; these are load-bearing enumerations not yet proven, so no safe-stamp):** (a) **variant-tag canonicality** for `txin_v`/`txout_v` - is an unknown/out-of-range boost::variant tag rejected at parse, the direct analog of the RCT-type whitelist? Not verified this cycle. (b) **Reachability of the lax overloads** - `parse_and_validate_tx_prefix_from_blob` uses `serialize_noeof` (trailing allowed) and `..._base_from_blob` skips the eof check; confirm neither is on a NEW-tx consensus-acceptance path, and identify which fn parses each tx blob WITHIN a block (sweep A flagged it did not examine the block tx-list path). Low-risk also-noted: bool/primitive-byte canonicality in the archive (no obvious bool fields in the consensus tx wire format).

Invariant impact: **I8 (parse==verified) substantially grounded** - the wire encoding is canonical-strict and the parse is injective on the tx-acceptance path; the consensus-split-via-encoding vector is negative pending the 2 residuals. I1 reinforced (no encoding-driven fork).

Hypotheses opened/closed: **H15/AA3 CORE closed (A24); 2 residuals promoted to NEXT** (before H16). H16/AA4+AA10, H17/AA5, H18/AA2 unchanged in queue.

Delegation used: 2 Sonnet general-purpose sweeps, double-cover with differently-framed briefs (the load-bearing-enumeration discipline). Both returned verbatim anchors + coverage proofs + complement + did-not-examine. Opus re-derived the varint overlong logic (the crux) independently. All judgments (core-close + residual-carry) Opus-made; nothing safe-stamped on Sonnet's word.

Next smallest action (next fire): **clear the H15/AA3 residuals** - 1 focused sweep on (a) the boost::variant tag dispatch for `txin_v`/`txout_v`/`txout_target_v` (does an unknown tag fail the parse?) and (b) reachability: grep callers of `parse_and_validate_tx_prefix_from_blob` / `..._base_from_blob` (consensus-acceptance or sub-purpose only?) + which fn deserializes a block's per-tx blob (does it use the strict overload 1/2?). Opus judges; if both clean, mark AA3 fully closed and advance to H16/AA4+AA10. Demand a coverage proof + the complement.

Belief-state update: **16 shapes addressed (14 Phase-1 + H14 + H15-core), 0 live bugs, 0 blockers.** The byte/encoding-canonicality cluster (AA1+AA3) is now substantially cleared: key-image encoding canonical (A23), and the wire deserializer is canonical-strict with an injective parse and split-safe store/relay (A24). Honest residual: 2 narrow enumerations (variant-tag dispatch; lax-overload + block-tx-parse reachability) carried to the next cycle rather than stamped safe - consistent with the new completeness discipline (never close an absence claim on a single unproven sweep). Frontier: finish AA3, then H16/AA4+AA10 (consensus non-determinism + Lens-D fail-open). Clean stopping point.

## Cycle 25 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: HOUSEKEEPING (no audit) - execute SIMPLIFY-PLAN.md restructure

Non-audit cycle: executed the SIMPLIFY-PLAN.md workspace restructure (human-approved, decisions locked). NO `monero/` code read, NO ledger entry, NO hypothesis status change. Goal: shrink the mandatory per-cycle startup read from ~1,135 lines (4 files) to the capsule set.

Actions:
- **STATE.md created** = the new primary capsule (mandatory startup read = STATE.md + `tail -n 120 LOG.md` + `audit/invariant-map.md`). Carries PIN/MODE/PHASE-1, CURSOR, QUEUE, OPEN BLOCKERS, CYCLE RULES, ON-DEMAND list. CURSOR set LIVE to the current frontier (H15/AA3 residuals), read from this LOG tail + the (now archived) BLOCKERS banner - not hardcoded.
- **loop-prompt.txt**: 3 targeted edits (2a opening reading-order -> capsule set; 2b CONTEXT-HYGIENE re-derive bullet -> capsule set; 2c stale "Lens A first cycle" -> work the STATE.md CURSOR). DELEGATION section + rest of body kept verbatim. Interval already 15m.
- **BLOCKERS.md** slimmed to purpose + entry-format + empty "## Open blockers" + breadcrumbs. EXPANSION-MODE banner + the resolved Cycle-13..21 strategy-review history moved to **archive/decisions.md** (archived, not deleted).
- **ideas/hypotheses.md** split: H1-H13 closed kill-records + Phase-1 ranking footers moved to **ideas/hypotheses-phase1.md** (362 -> 45 lines active); breadcrumb added. H-numbers unchanged.
- References repointed: FINDINGS.md (H1-H13 detail -> hypotheses-phase1.md), PLAN.md "what to audit next" -> STATE.md, PLAN.md marked COLD REFERENCE. RUNBOOK.md trimmed to launch mechanics + caveats + morning checklist (state-files table / where-work-stands / operating-model removed; 10m -> 15m).
- Grep sanity pass: no stale routing strings left in live docs (frozen LOG history + the SIMPLIFY-PLAN spec excepted).

Audit state UNCHANGED. Frontier still = **H15/AA3 residuals** (next real cycle). Next smallest action (next fire): execute the H15/AA3 residual sweep per STATE.md CURSOR (variant-tag canonicality + lax-overload/block-tx reachability), Opus-judge, ledger as A25 if it closes.

Belief-state update: **16 shapes addressed, 0 live bugs, 0 blockers - unchanged (housekeeping only).** Startup read now boots from STATE.md instead of reconstructing 4 big files. Disk is the source of truth; the capsule is the fast path with a STARTUP RECONCILE backstop against the LOG tail.

## Cycle 26 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H15/AA3 RESIDUALS - variant-tag canonicality + lax-overload reachability

Starting question (the 2 residuals carried from Cycle 24 / A24): (a) is an unknown / out-of-range boost::variant TAG for `txin_v` / `txout_target_v` rejected at parse, the analog of the RCT-type {0..6} whitelist? (b) are the lax tx-parse overloads (`serialize_noeof` / `serialize_base`, which tolerate trailing bytes / skip EOF) on a NEW-tx consensus-acceptance path, and which fn parses a block's per-tx blob?

Method (load-bearing enumeration discipline): 3 Sonnet general-purpose sweeps - DOUBLE-COVERED the variant-tag question with 2 differently-framed briefs (sweep A = decode-path trace; sweep B = tag enumeration + boundary table), plus 1 reachability sweep (sweep C = classify ALL callers of the lax overloads + the block-tx parse path). Each required verbatim anchors + coverage proof + complement + did-not-examine, forbidden from concluding "safe." Opus independently confirmed the terminal-specialization reject logic and the split-safety reasoning.

RESULT (Opus judgment): **H15/AA3 FULLY CLOSED (high confidence) -> ledger A25; 1 NON-inflation note HN3.** Both residuals resolve NEGATIVE for inflation/double-spend:
- **(a) Variant-tag canonicality - REJECTED.** Tag = a single raw `uint8_t` (`binary_archive.h`:68; read via `read_variant_tag`->`serialize_int`->`serialize_uint`, a fixed 1-byte read, NOT a varint -> inherently canonical, no overlong form). Dispatch (`variant.h`:71-100) is a linear scan over the variant's own MPL typelist with exact-equality + first-match; the terminal `<TBegin,TBegin>` specialization (:96-100) does `ar.set_fail(); return false`, so ANY unregistered tag is rejected, and `false` propagates unbroken (`good_` sticky-false; `FIELD` macro `if(!r||!ar.good())return false`; `CHECK_AND_ASSERT_MES` in parse; `handle_incoming_tx` returns false). Registered tags: txin_v {0x00,0x01,0x02,0xff}, txout_target_v {0x00,0x01,0x02,0x03} (`cryptonote_basic.h`:641-648) - all distinct; cross-variant tag reuse is architecturally isolated (dispatch scoped per `boost::variant` instantiation). Defense-in-depth: a parsed-but-consensus-invalid type is still rejected later (`check_tx_inputs`:3482 asserts `typeid(txin_to_key)`; `check_output_types`:961-991 HF-gates output types). Double-cover sweeps A and B agreed on every cell. (Direct analog of the RCT-type whitelist, now confirmed.)
- **(b) Lax-overload reachability - split-safe.** `_prefix_from_blob` (serialize_noeof) callers = txpool MAINTENANCE only (prune/expiry/init reconstruction on ALREADY-accepted txs) + 1 offline tool - NOT new-tx acceptance. `_base_from_blob` (skips eof) on the consensus path (block-tx ingest `blockchain.cpp`:5088; fluffy pruned `cryptonote_protocol_handler.inl`:122; `take_tx` pruned `tx_pool.cpp`:573; alt-block weight :2111) parses block-embedded / pruned txs UNIFORMLY across nodes (same lax code everywhere) -> deterministic, no accept-vs-reject split; txid and block hash are over the CANONICAL re-serialization (A23), so trailing bytes cannot change identity (at most two wire encodings of ONE block hash = benign relay malleability, not a fork). The leniently-parsed tx still runs full ring-sig + balance + double-spend validation; pruned txs are additionally checkpoint/compiled-hash confined (A8/A11).

Invariant impact: **I8 (parse == verified) now substantially grounded end-to-end** - canonical-strict + injective deser, unknown variant-tag rejected, lax block-tx path split-safe. I1 reinforced (no encoding/parse-driven fork). The byte/encoding/determinism canonicality cluster (AA1 + AA3) is fully cleared.

Hypotheses opened/closed: **H15/AA3 fully CLOSED (A25)**; AA3 status updated in attack-angles.md + hypotheses.md. HN3 added to hardening-notes.md (lax block-tx parse trailing-byte tolerance - NON-inflation). Cursor advanced to **H16/AA4+AA10**.

Delegation used: 3 Sonnet general-purpose sweeps (2 double-cover variant-tag + 1 reachability); all returned anchors + coverage proofs + complement + did-not-examine. Opus re-derived the terminal-reject logic and judged split-safety. Nothing safe-stamped on a single sweep.

Next smallest action (next fire): start **H16/AA4+AA10** per STATE.md CURSOR - promote to a full hypothesis (disagreement-pair + kill criteria), then up to 2 recon sweeps (AA4: consensus non-determinism sources; AA10: fail-open / control-flow). Opus-judge; ledger as A26 if it closes.

Belief-state update: **17 shapes addressed (14 Phase-1 + H14 + H15 + the deser cluster), 0 live bugs, 0 blockers, 3 NON-inflation hardening notes (HN1-HN3).** The encoding-canonicality frontier (AA1/AA3) is exhausted clean; no two-encodings-one-identity and no encoding-driven consensus split. Frontier moves to consensus DETERMINISM proper (AA4) + the fail-open control-flow sweep (AA10). Clean stopping point.

## Cycle 27 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H16/AA4+AA10 - consensus non-determinism + fail-open / control-flow sweep

Starting question: can two honest nodes disagree on a block/tx (AA4 -> fork -> double-spend), or can a consensus check be skipped/swallowed/fail-open so an invalid (inflating/double-spending) tx is accepted (AA10)? Promoted H16; broad angle (PLAN: "hard to fully close - enumerate + reason reachability").

Method: 2 differently-framed Sonnet general-purpose sweeps over the core consensus path (`blockchain.cpp`, `cryptonote_core.cpp`, `tx_pool.cpp`, `tx_verification_utils.cpp`, `rctSigs.cpp`, `db_lmdb.cpp`) - sweep A = non-determinism candidate table (unordered iteration / int width / float / locale / node-local state / threads), sweep B = fail-open candidate table (ignored returns / assert-guarded / exception->success / default-accept / cache-skip / error-as-valid). Both returned anchored tables + grep counts + coverage proof + complement + did-not-examine; forbidden from concluding "safe." Opus judged each candidate (and mapped several to the existing ledger the sweeps can't see).

RESULT (Opus judgment): **H16/AA4+AA10 CORE CLOSED (high confidence for the enumerated candidates) -> ledger A26; 3 residuals carried; 1 NON-inflation note HN4.** No new inflation/double-spend vector.
- **AA4 (non-determinism):** all candidates non-verdict-affecting or fail CLOSED - tx_pool double-keyed sort + ACCEPT_THRESHOLD float are mining-TEMPLATE-only (not validation); `check_block_rate` is warning-only; `m_scan_table`/`m_blocks_longhash_table` are keyed `find()` not iteration; block-weight median (`blockchain.cpp`:1400) is a pure fn of chain history; the parallel verRct/ring-sig verifiers (`rctSigs.cpp`:1304/1434/1502, `tx_verification_utils.cpp`:181) combine per-input results by logical-AND over default-`false` deque slots, so any race/early-exit yields a CONSERVATIVE reject - never a spurious accept. `check_block_timestamp` `time(NULL)+7200` (:3847) is the standard self-healing future-time rule (transient, re-submittable; not a persistent fork). pre-HF13 `time()` unlock is legacy/checkpoint-gated (A20).
- **AA10 (fail-open):** all candidates already-closed or non-reachable - the PER_BLOCK_CHECKPOINT `fast_check` skips of `check_tx_inputs`/`ver_non_input_consensus` (`blockchain.cpp`:3037/4055/4239) are hash-pinned-checkpoint-gated (A8/A11/A20); the `nic_verified_hf_version` skip (`tx_pool.cpp`:160) and `input_verification_id` skip (`blockchain.cpp`:3526) are A8/A9; the cross-HF-boundary reorg NIC skip = the A8 set-site residual, moot on mainnet; the sweep's "balance only checked at pool admission" worry is REFUTED - balance (`verRctSemanticsSimple`) is re-checked for block-arriving txs via `ver_non_input_consensus(extra_block_txs)` at :4061; trailing-byte/"TODO validate" (`cryptonote_format_utils.cpp`:241) = A24 (strict overload enforces eof). Release-stripped `assert()`s (:3580 fee-overflow, :5098 scan_table iterator) are OOM/overflow-only -> non-inflation, noted not separately logged.
- **HN4** (new, NON-inflation): the consensus spent-KI lookup `has_key_image` (`db_lmdb.cpp`:3548/3555) maps ANY non-zero `mdb_cursor_get` rc (incl. real errors, not just `MDB_NOTFOUND`) to "not spent" - fail-open for double-spend, but only under LOCAL DB corruption/OOM (not network-inducible; same shape as A12). Worth a fail-closed hardening upstream.

Invariant impact: **I1 (no double-spend) reinforced** - no remotely-reachable non-determinism or fail-open bypass of the spent-key/ring checks on the core path (A26). Also reinforces the determinism premise that AA3/A24 split-safety rests on. No invariant moved to a worse state.

Hypotheses opened/closed: **H16/AA4+AA10 CORE closed (A26); 3 residuals promoted to NEXT** (LMDB output-resolution order; HF-vote determinism; alt-chain reorg state). AA4/AA10 status updated in attack-angles.md + hypotheses.md. HN4 added. Cursor -> H16 residuals.

Delegation used: 2 Sonnet sweeps (differently-framed, AA4 + AA10), each with anchored candidate tables + grep-count coverage proofs + complement + did-not-examine. Opus judged every candidate and cross-mapped the "uncertain" cache/checkpoint rows to the existing closed ledger (A8/A9/A11/A20/A24) that the sweeps could not see - the load-bearing judgment a weaker model cannot make.

Next smallest action (next fire): clear the H16 residuals per STATE.md CURSOR - 1 focused sweep on (a) LMDB output-key resolution determinism, (b) hf-version vote-count determinism, (c) alt-chain reorg fee/weight state. If clean, mark AA4/AA10 fully closed and advance to H17/AA5. Demand a coverage proof + complement.

Belief-state update: **18 shapes addressed (14 Phase-1 + H14 + H15 + H16-core), 0 live bugs, 0 blockers, 4 NON-inflation hardening notes (HN1-HN4).** The determinism/fail-open core of the consensus path is swept clean: no enumerated candidate forks consensus or fails open for a remotely-reachable invalid tx; the parallel verifiers fail CLOSED. Honest residual: 3 narrow un-swept determinism questions carried (output-resolution order, hf-vote count, reorg state) rather than blanket-stamped. Frontier: finish AA4/AA10 residuals, then H17/AA5 (ring-member/output validity). Clean stopping point.

## Cycle 28 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H16/AA4+AA10 RESIDUALS - output-key resolution + hf-version + reorg-state determinism

Starting question (3 residuals carried from Cycle 27 / A26): (a) is ring-member output-key resolution feeding m_scan_table strictly deterministic, or can iteration/thread order diverge the resolved (pubkey,commitment) set between nodes? (b) is the active hard-fork version a pure deterministic fn of chain history (a divergence non-determinizes ~all version-gates)? (c) can alt-chain reorg cumulative-weight / already_generated_coins state diverge between honest nodes (overlaps the A8 set-site residual - confirm moot on mainnet)?

Method: 2 focused Sonnet general-purpose sweeps (sweep 1 = deep output-resolution trace: get_output_key + m_scan_table population/read + scan_outputkeys_for_indexes + ring-sig read; sweep 2 = hf-version determinism + reorg weight/coins state, two clearly-separated sub-questions). Both returned full-function reads, verbatim anchors, grep-based coverage proofs, complement, and a did-not-examine list; forbidden from concluding "safe." Opus judged each and spot-verified the load-bearing hf fact.

RESULT (Opus judgment): **H16/AA4+AA10 FULLY CLOSED (high confidence) -> ledger A27. No new inflation/non-determinism vector.** All 3 residuals NEGATIVE:
- **(a) Output-key resolution = pure fn of (tx, DB).** `get_output_key` (`db_lmdb.cpp`:3435-3467) is an exact `MDB_GET_BOTH` lookup on (amount,index) under the `compare_uint64` DUPSORT total order - no scan/iteration. `m_scan_table` (unordered_map) is NEVER iterated for resolution - keyed `find(tx_prefix_hash)`->`find(k_image)` only; the resolved vector is positionally ordered by `absolute_offsets` = pure prefix-sum of the tx's own key_offsets. Parallel fetch partitions by distinct `amount` into distinct `tx_map[amount]` slots (no shared write), each worker on its own LMDB read txn, behind a `waiter.wait()` barrier. Divergence would require divergent DB contents (a prior fork/desync), not an ordering bug.
- **(b) HF-version = pure fn of chain history.** `get_current_version` returns a precomputed in-RAM table index; `get_voted_fork_index` counts the DB-derived `block.minor_version` histogram against compiled thresholds. On mainnet ALL 16 fork thresholds = 0 (`hardforks.cpp`:34-78) => activation is purely height-scheduled, voting structurally bypassed. The only `time()` use is `get_state()` (a UX warning, never on a gating path - grep-confirmed). No clock/getenv/node-config feeds the version. (Opus spot-verified the mainnet-thresholds-0 / height-scheduled fact = known Monero design.)
- **(c) Reorg weight/coins state recomputed from DB per block.** All `m_current_block_cumul_weight_median` writes are in `update_next_cumulative_weight_limit()` from main-chain DB weights; reorg sequence is pop->update_next->loop(add-to-DB then update_next), so `validate_miner_transaction` always reads correct prior-chain state; `already_generated_coins` fetched at `blockchain_height-1`. The A8 set-site residual (stale median in the pop/re-add window) is reachable only by mempool `check_fee` (non-consensus) and is blocked by `m_blockchain_lock` held throughout the reorg. Moot on mainnet.

Invariant impact: **I1 (no double-spend) reinforced end-to-end** - no remotely-reachable non-determinism on the core path; the determinism premise that AA3/A24 split-safety rests on is now grounded (output resolution, hf-version, and reorg state are all pure fns of chain data). No invariant moved to a worse state.

Hypotheses opened/closed: **H16/AA4+AA10 FULLY CLOSED (A27)**; AA4/AA10 status updated to CLOSED in attack-angles.md + hypotheses.md; I1 line updated in invariant-map.md. Cursor advanced to **H17/AA5**.

Delegation used: 2 Sonnet sweeps (output-resolution deep; hf-determinism + reorg-state), each with full-function reads + grep coverage proofs + complement + did-not-examine. Opus judged all 3 determinism verdicts and the A8-moot reasoning; spot-verified the hf mainnet-threshold fact. Sonnet facts tagged as evidence.

Next smallest action (next fire): start **H17/AA5** per STATE.md CURSOR - promote to a full hypothesis (disagreement-pair + kill criteria), then up to 2 recon sweeps on ring-member/referenced-output validity (existence + maturity/unlock; atomic pubkey/commitment pairing; out-of-range index acceptance). Opus-judge; ledger as A28.

Belief-state update: **19 shapes addressed (14 Phase-1 + H14 + H15 + H16 fully), 0 live bugs, 0 blockers, 4 NON-inflation hardening notes (HN1-HN4).** The byte/encoding/determinism canonicality cluster (AA1+AA3+AA4+AA10) is now fully exhausted clean: encoding canonical (A23), deser canonical-strict+injective (A24/A25), and the consensus path is deterministic + fail-closed with output-resolution/hf-version/reorg-state all pure fns of chain data (A26/A27). Frontier moves to H17/AA5 (ring-member / referenced-output validity). Clean stopping point.

## Cycle 29 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H17/AA5 - ring-member / referenced-output validity + key/commitment pairing

Starting question: can a tx make the commitment C_i fed into the input-side balance differ from the genuine on-chain commitment of a real output - by mispairing key/commitment, by pre-RCT/RCT type confusion (a synthesized `zeroCommit(amount)` substituted for a stored RCT commitment or vice versa), by referencing a phantom/out-of-range output, or by leaving an uninitialized ring slot? Any such gap defeats the balance equation (input side) -> inflation. Promoted H17 to a full hypothesis (disagreement-pair + kill criteria).

Method: 2 differently-framed Sonnet general-purpose sweeps - sweep 1 (DEEP) traced the (pubkey,commitment) data path hop-by-hop from `check_tx_input` visitor -> `get_output_key` (both amount branches) -> `mixRing` assembly, as a grid with attacker-controllability per hop; sweep 2 (BREADTH) built a checks grid over existence/maturity/duplicate/count/range failure modes with reject-or-silent + mandatory-per-input columns. Both returned verbatim anchors + coverage proofs + complement + did-not-examine; forbidden from concluding "safe." Opus then spot-verified the load-bearing lynchpin (calibration): the `expand_transaction_2` mixRing rebuild + the `tx_verification_utils.cpp`:61 `mixRing==mix_ring` assertion + `zeroCommit` body.

RESULT (Opus crypto-judgment): **H17/AA5 CLOSED negative (high confidence) -> ledger A28. No new inflation/double-spend vector.**
- **(pair atomic, DB-sourced):** ring (pubkey, commitment) comes from ONE `output_data_t` row (`blockchain_db.h`:124-130) via one `get_output_key`; `expand_transaction_2` rebuilds `rv.mixRing` ENTIRELY from the DB-resolved pubkeys (`blockchain.cpp`:3258/3271) and `tx_verification_utils.cpp`:61 asserts `rv.mixRing == mix_ring` -> any wire-supplied ring commitment must equal the DB value or the tx rejects. No wire field supplies a ring-member commitment.
- **(no type confusion; legacy spend sound):** `output_amounts` is partitioned by amount, so `get_output_key(V,idx)` resolves ONLY genuine amount-V outputs - `amount==0` reads the stored RCT commitment, `amount!=0` synthesizes `zeroCommit(V)=G+V·H` (mask=1) - neither reachable from the other (pre-RCT/RCT confusion impossible). Sweep 1 flagged `vin.amount!=0` on a v2 tx as a "type-confusion" worry; Opus judged it the LEGITIMATE pre-RingCT-output spend: CLSAG proves `pseudoOut-zeroCommit(V)` opens to zero (no H-component), pinning the input's contributed value to exactly V; the known blinding (1) cannot move the committed value (would need dlog_G(H)). Not a bug.
- **(existence/count/maturity hard-enforced):** missing/out-of-range output -> hard fail (`absolute_offsets.size()!=outputs.size()` :175/200/238); declared ring size must equal resolved count (:3776-3780) so no uninitialized ctkey slot; coinbase/unlock maturity per ring member (`is_tx_spendtime_unlocked` :3748); empty key_offsets rejected (:146/:3486). Double-spend = I1 (key-image uniqueness + in-tx diff).

Invariant impact: **I3 (spend authorization / output exists & mature) upgraded** - now grounded at the resolution layer (atomic DB-sourced pairs, mixRing==DB assertion, type-confusion-proof partition, hard existence/count/maturity), complementing CLSAG soundness (A19). I6 input side reinforced (the commitments it sums are genuine, A28+A21).

Hypotheses opened/closed: **H17/AA5 CLOSED (A28)**; AA5 status -> CLOSED in attack-angles.md; H17 -> closed in hypotheses.md; I3 line updated in invariant-map.md. HN5 added (offset prefix-sum overflow, non-inflation) + 2 non-inflation observations (min-age uses last-member height; no cross-input decoy dedup). Cursor advanced to **H18/AA2**.

Delegation used: 2 Sonnet sweeps (pairing/type-routing grid; existence/maturity/dup/count/range grid), each with anchored grids + coverage proofs + complement + did-not-examine. Opus made the crypto judgment (legacy-spend value-binding, partition-key reasoning) and spot-verified the mixRing==DB lynchpin. Sonnet facts tagged as evidence; the inflation verdict is Opus-made.

Next smallest action (next fire): start **H18/AA2** (scalar canonicality) per STATE.md CURSOR - promote, then up to 2 recon sweeps on whether non-canonical scalars (>= l) feed any consensus IDENTITY/hash/txid/key-image decision (malleability is benign unless it flips a consensus decision). Likely thin; close fast if no identity-feeding path. Ledger as A29.

Belief-state update: **20 shapes addressed (14 Phase-1 + H14 + H15 + H16 + H17), 0 live bugs, 0 blockers, 5 NON-inflation hardening notes (HN1-HN5).** The ring-member/output-validity surface is clean: every ring commitment the balance sums is a genuine on-chain value, type confusion is structurally impossible, and existence/count/maturity are hard-enforced. Only H18/AA2 (scalar canonicality) remains in the Tier-1 queue; after it the prioritized frontier is exhausted and the next step is a re-survey of attack-angles.md Tier-2/3. Clean stopping point.

## Cycle 30 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H18/AA2 - scalar non-canonicality -> signature/proof malleability

Starting question: can a non-canonical scalar (CLSAG `s_i`/`c1` >= l, or a mask) create a SECOND valid encoding that flips a consensus IDENTITY / double-spend / balance decision - or is it only benign txid malleability? Promoted H18 (disagreement-pair + kill criteria). AA2's own framing: double-spend keys on the key image not the txid, so the bar is "does a scalar feed an identity/balance/hash decision."

Method: 2 differently-framed Sonnet sweeps - sweep 1 deep-read `verRctCLSAGSimple` (is `sc_check`/`sc_reduce` applied to each `s_i` and `c1`? how is each used? closure compare byte-vs-arithmetic?); sweep 2 traced scalar provenance (key-image independence from sig scalars; txid/prunable composition; parse-time range check; any scalar byte-compare on the consensus path). Both returned verbatim anchors + coverage proofs + complement + did-not-examine. Opus judged sufficiency.

RESULT (Opus crypto-judgment): **H18/AA2 CLOSED negative (high confidence) -> ledger A29. No inflation/double-spend vector. Triple-closed:**
- **(1) sc_check at verify:** `verRctCLSAGSimple` runs `sc_check(sig.s[i])==0` for EVERY scalar (`rctSigs.cpp`:884-885) AND `sc_check(sig.c1)==0` (:886); `sc_check` (`crypto-ops.c`:3822) returns 0 iff `0<=x<l`. So a non-canonical `s>=l` (incl. the malleable `s+l`) is REJECTED before the verify loop - the malleability is blocked, not merely benign. Closure is modular `sc_sub`+`sc_isnonzero` (:982-983), not a byte compare; per-round `c_new==0` rejected (:977).
- **(2) key-image independence:** the double-spend identity is the wire field `txin_to_key.k_image` (`cryptonote_basic.h`:138-149), read directly by the spent-set check (`blockchain.cpp`:3488). CLSAG `sig.I` is not on the wire - it is copied FROM `k_image` (`blockchain.cpp`:3310) and the `tx_verification_utils.cpp`:74 memcmp is tautological. No signature scalar derives/alters the key image, so scalar manipulation cannot evade the spent-set regardless of txid.
- **(3) no scalar byte-compare gates consensus:** `rct::key` parses as 32 raw bytes with no canonicality check (`binary_archive.h`:132-137) - range enforced later at verify; every consensus `equalKeys`/`memcmp` is on POINTS (balance commitment sums `rctSigs.cpp`:1416; key images), never on `s`/`c1`. The txid does cover the prunable scalars (so `s->s+l` would change the txid) but that is moot (sc_check rejects it) and harmless (same key image -> deduped).

Invariant impact: **I8 (parse==verified) reinforced** - parsed signature scalars are range-checked canonical at verify so no non-canonical scalar rides a second valid signature; I3 reinforced (CLSAG malleability via s closed). The double-spend identity is provably independent of signature-scalar form.

Hypotheses opened/closed: **H18/AA2 CLOSED (A29)**; AA2 -> CLOSED in attack-angles.md; H18 -> closed in hypotheses.md; I8 line updated. NON-inflation nuance noted (`c1==0` not explicitly rejected but RO-infeasible; MLSAG analogous sc_check + checkpoint-gated A16/A20; BP+ scalars subsumed by I5/A13/A14). **Tier-1 frontier (H14-H18) now fully closed clean.** Cursor advanced to H19/AA6.

Delegation used: 2 Sonnet sweeps (CLSAG verify scalar handling; scalar provenance/identity), each with anchored answers + coverage proofs + complement + did-not-examine. Opus made the sufficiency judgment (sc_check rejects non-canonical; key-image independence) - the load-bearing absence/identity reasoning is Opus-made.

Next smallest action (next fire): start **H19/AA6** (mempool-vs-block validation divergence) per STATE.md CURSOR - the highest-value remaining angle (only open P2, I1/I7). Read the Phase-1 H6/H8 coverage first (AA6 is "partial"), promote, then up to 2 recon sweeps on whether a tx is validated differently at mempool admission vs block inclusion (skipped/weaker check letting an invalid tx ride into a block). Ledger A30.

Belief-state update: **21 shapes addressed (14 Phase-1 + H14-H18), 0 live bugs, 0 blockers, 5 NON-inflation hardening notes (HN1-HN5).** The entire Tier-1 prioritized frontier (key-image encoding, deserialization, non-determinism/fail-open, ring/output validity, scalar canonicality) is now closed clean - no inflation or double-spend vector in the byte/encoding/determinism/validity/scalar layers. Frontier moves to Tier-2 AA6 (mempool/block divergence), then the P3 tail (AA7/8/9/11). Clean stopping point; meaningful milestone (Tier-1 exhausted).

## Cycle 31 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H19/AA6 - mempool-vs-block validation divergence

Starting question: can a tx be validated DIFFERENTLY at mempool admission vs block inclusion - a cached "verified" flag honored at block-add when block-context rules differ (reorg-changed ring resolution; HF boundary), or a fluffy-completion / kept_by_block path that lets an invalid (double-spend/inflating) tx ride into a block? Promoted H19 (disagreement-pair + kill criteria). Extends Phase-1 H6/H8 (A8/A9, which proved the caches bind the right object + are set post-verify) with the ADVERSARIAL re-walk AA6 asked for.

Method: 2 differently-framed Sonnet sweeps - sweep 1 = complete set-site/skip-site map of BOTH caches (input_verification_id / verID; nic_verified_hf_version) with the cache-key binding + invalidation + an explicit adversarial (tx, chain-state) hunt; sweep 2 = fluffy-block missing-tx completion path + every kept_by_block use classified CONSENSUS vs RELAY/POLICY. Both returned grep hit-counts + line ranges + complement + did-not-examine; forbidden from "safe." Opus then spot-verified the lynchpin ordering (calibration): have_tx_keyimg_as_spent (:3488) runs BEFORE the verID skip (:3528).

RESULT (Opus judgment): **H19/AA6 CLOSED negative (high confidence) -> ledger A30. No new inflation/double-spend vector.**
- **verID cache:** key = `H("txhash_and_mixring" || tx_hash || serialized resolved mixring)` (`tx_verification_utils.cpp`:374-391), set ONLY after ring-sig verify succeeds (`blockchain.cpp`:3555). A hit (:3528-3535) skips ONLY `ver_input_proofs_rings` (:3549, the ring-sig math); the against-chain double-spend check `have_tx_keyimg_as_spent` (:3488), mixin, ring-resolution, min-age, unlock all run unconditionally BEFORE the skip (Opus-verified 3488 < 3528). A reorg re-resolving the ring -> different recomputed verID -> mismatch -> full re-verify.
- **NIC cache:** `nic_verified_hf_version` keyed by hf_version ONLY; covers chain-state-INDEPENDENT structural/semantic rules (size/version/weight, check_tx_semantic incl. KI-subgroup A6 + ring-member-diff, check_tx_outputs, range semantics); invalidated by ANY HF change (validate() re-adds with nic=0). Does not cover inputs/ring/KI-spent (those are verID + the unconditional checks).
- **Fluffy blocks:** missing txs sourced mempool-first then from the block payload as a pool_supplement with `nic_verified_hf_version=0` -> full ver_non_input_consensus (:4061) + per-tx check_tx_inputs (:4245) at block-add (outside the fast_check checkpoint zone).
- **kept_by_block (42 refs):** relaxes only RELAY/POLICY (fee :174, timed-out :152, tx-extra :186, unlock_time-nonzero :195, prune/expiry); the sole consensus skip (`blockchain.cpp`:3039) fires only within the compiled-hash checkpoint zone (= A8/A11/A20); block-add calls the 3-arg check_tx_inputs (no kept_by_block forgiveness) so all consensus checks re-run.

Invariant impact: **I1 (no double-spend) / I7 (version routing) reinforced** - no mempool/block divergence admits an unverified or double-spending tx into a block; the double-spend check is structurally un-skippable by any cache. Grounds the determinism/caching premise A8/A9 rest on with the adversarial pass.

Hypotheses opened/closed: **H19/AA6 CLOSED (A30)**; AA6 -> CLOSED in attack-angles.md; H19 -> closed in hypotheses.md; I1 line updated. HN6 added (kept_by_block pool-level KI-skip + failed-input forgiveness - pool data-hygiene, block-add re-validates). Cursor advanced to H20/AA7.

Delegation used: 2 Sonnet sweeps (cache set/skip-site re-walk; fluffy + kept_by_block), each with grep hit-counts + line ranges + complement + did-not-examine. Opus made the cache-binding-sufficiency judgment, verified the 3488-before-3528 ordering, and mapped the checkpoint-zone skip to the closed A8/A11/A20. Sonnet facts tagged as evidence; the no-divergence verdict is Opus-made.

Next smallest action (next fire): start **H20/AA7** (cross-mechanism arithmetic interaction at extremes) per STATE.md CURSOR - promote, then up to 2 recon sweeps on boundary-value interactions between RingCT balance / fee-weight penalty / emission cap / tx-weight accounting (overflow/underflow/double-count at extremes). Map each candidate to the existing bound (A15/A18/A21) or flag a genuinely un-covered interaction. Ledger A31.

Belief-state update: **22 shapes addressed (14 Phase-1 + H14-H19), 0 live bugs, 0 blockers, 6 NON-inflation hardening notes (HN1-HN6).** Tier-1 fully closed clean; first Tier-2 angle (AA6 mempool/block divergence) also closed clean - the verification caches are soundly bound and the double-spend check is un-skippable. Frontier continues into the Tier-2/3 P3 tail (AA7 cross-mechanism arithmetic next, then AA8/AA9/AA11). Clean stopping point.

## Cycle 32 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H20/AA7 - cross-mechanism arithmetic interaction at extremes

Starting question: at boundary values (block weight near 2x median, fee_summary/base_reward+fee near overflow, partial_block_reward branch, max in/out/ring counts), can two individually-sound mechanisms (reward/penalty, RingCT balance, emission cap) COMPOSE into a gap that mints? Promoted H20 (disagreement-pair + kill criteria). Framed per charter: not re-auditing the closed single-mechanism proofs (A15/A18/A21/A22) but hunting their COMPOSITION.

Method: 2 differently-framed Sonnet sweeps - sweep 1 = full reward/penalty/fee arithmetic (get_block_reward + validate_miner_transaction + fee_summary + partial_block_reward) at extremes with overflow-direction analysis; sweep 2 = balance sum at max counts (max outputs/inputs/ring + addKeys integer-vs-EC + check_outs_overflow + txnFee bounding). Both returned full-body line ranges + grep hit-counts + complement + did-not-examine; forbidden from "safe." Opus judged the composition (overflow direction, EC-point-no-overflow, mod-l margin).

RESULT (Opus judgment): **H20/AA7 CLOSED negative (high confidence) -> ledger A31. No new inflation vector; all interactions map to the composed single-mechanism bounds.**
- **Reward/penalty/fee:** penalty is the scaled PRODUCT `reward=floor(base_reward*(2m-c)*c/m^2)` (`cryptonote_basic_impl.cpp`:112-126) - NOT `base_reward-penalty`, so no underflow; `c>2m` hard-reject, `c=2m`->0, AM-GM asserts reward<=base_reward. Coinbase bound exact `base_reward+fee==money_in_use` at HF16 (`blockchain.cpp`:1421), money_in_use overflow-blocked by check_outs_overflow run first (:1367). partial_block_reward = HF2-12 legacy, unreachable at tip.
- **Overflow direction (the new cross-mechanism point):** the un-guarded `base_reward+fee` (:1413/1421) and `fee_summary+=fee` (:4260) adds can approach 2^64 only if a single block's fees ≈ total supply (attacker already owning ~all XMR); a wrap makes the bound SMALLER -> miner under-claims or block rejected = DEFLATIONARY, never mint. Sharpens HN1 (which said "unreachable"; more precisely "deflationary-direction").
- **Balance at extremes:** sum is EC-POINT addition (`addKeys`/`ge_add` `rctOps.cpp`:454-471), NOT integer -> no integer overflow in the sum. Value-conservation in exponent mod l~2^252; outputs capped 16 (BP+ one-proof, A15), ring fixed 16, inputs weight-bounded (~67, no explicit cap but pseudoOuts.size==vin.size A21) -> max total value ≈2^68-2^70, a ~180-bit margin below l, no mod-l wrap. txnFee unbounded as a field but balance-bound (sumPseudoOuts==sumOutpks+txnFee*H) so funded by real inputs, then coinbase-bound.

Invariant impact: **B3 (fee/overflow) and I6 (balance) reinforced at extremes** - the un-guarded adds are deflationary-only, the balance sum cannot integer-overflow (EC-point) nor mod-l-wrap (180-bit margin), and txnFee is balance-bound. No invariant moved to a worse state; A31 composes A15/A18/A21/A22.

Hypotheses opened/closed: **H20/AA7 CLOSED (A31)**; AA7 -> CLOSED in attack-angles.md; H20 -> closed in hypotheses.md; B3 line updated. NON-inflation: release-stripped get_block_reward asserts fire only under an infeasible ~2GB-median multiplicand overflow and are deflationary anyway (same class as the A26 release-assert note); no explicit max-input-count is benign (EC-point sum, weight-bounded). Cursor advanced to H21/AA8.

Delegation used: 2 Sonnet sweeps (reward composition; balance extremes), each with full-body line ranges + grep counts + complement + did-not-examine. Opus made the composition judgments (overflow direction is deflationary; EC-point sum has no integer overflow; mod-l margin ~180 bits). Sonnet facts tagged as evidence; the no-mint verdict is Opus-made.

Next smallest action (next fire): start **H21/AA8** (hard-fork transition window) per STATE.md CURSOR - promote, then up to 2 recon sweeps on the boundary-block ordering (when get_current_version flips vs when pool txs are re-validated under new rules; can an old-rule-valid tx ride into a new-rule block). Map to A8 (HF-transition validate() backstop) / A16/A20 (legacy checkpoint-gated) / A26/A30, or flag a boundary gap. Ledger A32.

Belief-state update: **23 shapes addressed (14 Phase-1 + H14-H20), 0 live bugs, 0 blockers, 6 NON-inflation hardening notes (HN1-HN6).** Tier-1 + two Tier-2 angles (AA6, AA7) closed clean. The arithmetic/composition layer is sound: no extreme-value interaction between reward, penalty, fee, emission, and the RingCT balance mints, and the balance sum is structurally overflow-proof. Frontier continues into the P3 tail (AA8 HF-transition window next, then AA9/AA11). Clean stopping point.

## Cycle 33 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H21/AA8 - hard-fork transition window

Starting question (I7): at the block where the active hf_version changes (N->N+1), is there any window where a tx validated under the OLD rules rides into a NEW-rule block (or vice versa) so a now-forbidden weaker-value construction (weaker RCT type, banned output type, old mixin) gets in -> inflation/double-spend? Promoted H21 (disagreement-pair + kill criteria). Maps largely to A8 (validate() backstop), A16/A20 (legacy checkpoint-gated), A26/A27 (hf-version deterministic).

Method: 2 differently-framed Sonnet sweeps - sweep 1 = the EXACT temporal ordering at an activation block (when get_current_version/get_ideal_version flips vs when the boundary block's txs are validated; validate(new_hf) pool re-sweep timing; get_ideal-vs-get_current set-site classification); sweep 2 = full map of EVERY hf_version-gated consensus rule with tighten/loosen DIRECTION + a dedicated "loosening hunt." Both returned verbatim anchors + grep coverage proofs + complement + did-not-examine; forbidden from "safe." Opus then DIRECTLY verified the load-bearing ordering fact in hardfork.cpp (calibration), because sweep 1's narrative conclusion was an off-by-one error.

RESULT (Opus judgment): **H21/AA8 CLOSED negative (high confidence) -> ledger A32. No new inflation/double-spend vector.** Quadruple-grounded:
- **(1) Activation block validated under the NEW rules (Opus-verified, refutes the sweep).** `HardFork::add` advances `current_fork_index` via a `height+1` LOOKAHEAD: `voted = get_voted_fork_index(height+1)` (`hardfork.cpp`:155); `get_voted_fork_index(h)` returns the highest n with `h >= heights[n].height` (mainnet threshold=0 -> vote term vanishes, :315-321). So the PREDECESSOR block at `H_act-1` computes `get_voted_fork_index(H_act)` and advances the index to the new version BEFORE the activation block at `H_act` is processed. `handle_block_to_main_chain` captures `hf_version = get_current_hard_fork_version()` once at entry (`blockchain.cpp`:3937) = already the new version; check_tx_inputs re-reads it (:3342); validate_miner_transaction re-reads it (:4278). **Sweep 1 concluded "activation block runs under OLD N" - this is WRONG (it missed the +1 lookahead); Opus read hardfork.cpp:155/319 directly and overruled it.** The `m_hardfork->add` inside `m_db->add_block` (:4314) only advances for the NEXT block.
- **(2) Carried pool txs re-validated at the boundary.** After commit, `m_tx_pool.validate(new_hf_version)` (`blockchain.cpp`:4376, under `m_blockchain_lock` held since :3907, before the fn returns / before any template) re-adds every pool tx with `nic_verified_hf_version=0` (`tx_pool.cpp`:1810-1811) -> forces ver_non_input_consensus under the new version; input-side rules (min ring size/mixin :3359-3428) re-applied unconditionally at block-inclusion check_tx_inputs (runs before the verID skip :3528, never cached-out; A30). This is the A8 `validate(new_hf)` backstop traced at the exact boundary.
- **(3) The inflation invariants are hf-INDEPENDENT (the deepest point).** Balance `equalKeys(sumPseudoOuts,sumOutpks+fee*H)` is UNCONDITIONAL for all simple types (`rctSigs.cpp`:1403-1419, A16/I6); the range proof is mandatory per type (I5); the coinbase cap holds every version (B1/B2/A18); key-image uniqueness is hf-independent (I1). The 10 `check_tx_outputs` hf-gates (`blockchain.cpp`:3068-3205) only restrict WHICH proof TYPE / structural limit is allowed - they never disable a value-conservation check. So even a hypothetical stale-version slip at most selects an older-but-still-sound verifier (legacy MLSAG/Borromean balance+range settled-sound, A16) or a different ring-size/output-count minimum (privacy, not value). The "loosening" transitions sweep 2 found (BP/BP2/CLSAG/BP+ newly permitted at hf 8/10/13/15; tagged-key + ring-size-10/15 grace at hf15) only ADD newer self-sound proof types or privacy options; NO weaker-value type or relaxed value rule is ever newly permitted.
- **(4) Every mainnet boundary is checkpoint/hash-pinned + none upcoming.** Last real boundary HF16 (height 2,689,608; `hardforks.cpp`:34-76, all 16 thresholds = 0 = purely height-scheduled) sits ~1M blocks below the last checkpoint 3,661,900 and inside the compiled hash-of-hashes 0..3,661,823 (A20) -> no attacker block substitutable at/near any historical boundary; HF16 is the final table entry -> NO live attacker-reachable boundary exists at the pin. Doubly protected (correct ordering AND checkpoint-pinned).

Invariant impact: **I7 (version/type cannot route around I1-I6) upgraded** - now covers the HF-transition window: the activation block validates under the new rules, the boundary re-validates carried txs, and the inflation invariants don't branch on hf_version so no weaker construction rides the boundary. Grounds the A8 validate()-backstop at the exact transition. No invariant moved to a worse state.

Hypotheses opened/closed: **H21/AA8 CLOSED (A32)**; AA8 -> CLOSED in attack-angles.md; H21 -> closed in hypotheses.md; I7 line updated in invariant-map.md. Residual carried (NOT stamped): the non-mainnet/threshold>0 get_ideal-vs-get_current lag = the existing A8 set-site residual (main-chain uses get_current `blockchain.cpp`:3937, alt-chain uses get_ideal_version(height) :1942; identical on mainnet via the lookahead, and the divergence direction selects older-but-sound rules anyway). Cursor advanced to H22/AA9.

Delegation used: 2 Sonnet sweeps (boundary temporal ordering + pool re-sweep timing; full hf-gated-rule delta map with direction labels), each with verbatim anchors + grep coverage proofs + complement + did-not-examine. **Opus made the load-bearing correction** - directly verifying the hardfork.cpp:155 `height+1` lookahead that refutes sweep 1's off-by-one "activation block under old N" conclusion - plus the hf-independence-of-value-conservation judgment. Sonnet facts tagged as evidence; the no-vector verdict (and the ordering correction) are Opus-made.

Next smallest action (next fire): start **H22/AA9** (reorg / alt-chain validation asymmetry) per STATE.md CURSOR - promote, then up to 2 recon sweeps diffing `handle_alternative_block` vs `handle_block_to_main_chain` check-for-check (does any alt-chain path skip/weaken a consensus check, so a malicious alt block that later wins a reorg was never fully validated). Build on HN2 (already_generated_coins alt over-count) + A27(c) (reorg weight/coins state) + A20 (deep-reorg-below-checkpoint blocked). Ledger A33.

Belief-state update: **24 shapes addressed (14 Phase-1 + H14-H21), 0 live bugs, 0 blockers, 6 NON-inflation hardening notes (HN1-HN6).** Tier-1 fully closed; three Tier-2 angles (AA6, AA7, AA8) now closed clean. The HF-transition window is sound: the activation block validates under the new rules (verified +1 lookahead), the boundary re-validates carried txs, and crucially the inflation invariants are hf-version-independent so no version-routing slip can mint. Frontier continues into the P3 tail (AA9 reorg/alt-chain asymmetry next, then AA11 deep primitives). Clean stopping point.

## Cycle 34 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H22/AA9 - reorg / alt-chain validation asymmetry

Starting question (I1/I9): is any alt-chain validation path weaker than the main path, so a malicious alt block carrying a double-spend / fabricated-balance / over-reward coinbase that LATER WINS a reorg was never fully validated -> inflation/double-spend after the swap? Promoted H22 (disagreement-pair + kill criteria). Known prior: HN2 (alt-chain already_generated_coins over-count, deflationary). NOTE: this cycle is also the STARTUP-RECONCILE finalizer - Cycle 33 (H21/AA8 close) had been fully written to the docs but left uncommitted with a stale STATE.md cursor; reconciled per STATE rule (trusted the newest logged cycle), fixed the cursor, committed Cycle 33, then ran this cycle.

Method: 2 differently-framed Sonnet general-purpose sweeps - sweep 1 (DEEP) traced the reorg apply-path `switch_to_alternative_blockchain` (does it re-run full validation per alt block? rollback on failure? any suppression flag?) + `handle_alternative_block`'s tx handling + `pop_block_from_blockchain`; sweep 2 (GRID) built a check-for-check comparison of `handle_alternative_block` vs `handle_block_to_main_chain` across PoW/structural/ring-sig/double-spend/balance/coinbase-cap/timestamp rows. Both returned verbatim anchors + coverage proofs + complement + did-not-examine; forbidden from "safe." Opus then DIRECTLY spot-verified the load-bearing lynchpin (calibration): `blockchain.cpp`:1184 (full handle_block_to_main_chain per alt block), :1188-1207 (rollback + remove on failure), :2903-2908 (2-arg overload = empty pool_supplement -> full 4-arg path).

RESULT (Opus judgment): **H22/AA9 CLOSED negative (high confidence) -> ledger A33. No reorg/alt-chain inflation/double-spend vector.**
- **(alt-add defers, does not weaken):** `handle_alternative_block` (:1916-2180) runs only header/PoW/median-timestamp/checkpoint/`prevalidate_miner_transaction`(structural) + `ver_non_input_consensus` on pool-SUPPLEMENT txs; its sole loop over `b.tx_hashes` (:2090-2125) is WEIGHT-ACCOUNTING only - no check_tx_inputs / have_tx_keyimg_as_spent / ver_input_proofs_rings / RingCT balance / validate_miner_transaction. Both sweeps agree; grep confirms zero `have_tx_keyimg_as_spent` in 1916-2180.
- **(reorg = identical full re-validation + rollback, Opus-verified):** `switch_to_alternative_blockchain` (:1147-1267) applies each alt block via `handle_block_to_main_chain(bei.bl,bvc)` (:1184); the 2-arg overload (:2903-2908) builds an EMPTY `pool_supplement` and calls the full 4-arg path - NO "already-seen"/suppression flag. ANY failure (:1188) -> `rollback_blockchain_switching` restores the original chain + the bad+remaining alt blocks are `remove_alt_block`'d + return false (:1207). So an invalid alt block CANNOT become main without passing the identical gauntlet.
- **(alt-state != consensus state - the deepest point):** a stored alt block (`return true` :2167) lives in a SEPARATE alt-block DB table; no UTXO/key-image/coinbase enters spendable consensus until the swap. Every alt-add weakness is therefore PURE DEFERRAL whose target is the full swap-time validation. The sweeps' "intermediate state exploitable?" worries (kept_by_block pool admission; double-spend KI in both main+alt during holding; inflated alt already_generated_coins; future timestamp) each resolve to non-consensus bookkeeping or re-checked-at-swap.
- **(residuals mapped, not new vectors):** HN2 inflated `already_generated_coins` (:1970, from untrusted get_outs_money_amount) feeds only alt difficulty metadata, recomputed/capped at swap via validate_miner_transaction (A27c); kept_by_block pool admission of a check_tx_inputs-failed tx (tx_pool.cpp:235-270, KI-spent skip :207-218) = HN6/A30 (pool != consensus; block-add runs 3-arg check_tx_inputs, no forgiveness); verID skip recomputes make_input_verification_id from freshly-DB-resolved rings so a reorg-changed ring forces full re-verify (:3528-3534, A30); fast_check can't match an attacker block's novel hash (compiled hash-of-hashes 0..3,661,823, A20); deep reorg below the last checkpoint refused by is_alternative_block_allowed (:1934-1938, A20).

Invariant impact: **I1 (no double-spend) reinforced for the reorg/alt-chain surface** - the alt path's deferral is sound because the swap re-validates identically with rollback; no main-vs-alt asymmetry admits an unvalidated block into spendable consensus state. Grounds the HN2/A27(c) reorg-state work with the adversarial check-for-check pass AA9 asked for. No invariant moved to a worse state.

Hypotheses opened/closed: **H22/AA9 CLOSED (A33)**; AA9 -> CLOSED in attack-angles.md; H22 -> closed in hypotheses.md; I1 line updated in invariant-map.md. NEW residual class logged: a REGRESSION-WATCH (not a current bug) - alt-path soundness rests entirely on the swap re-validating, so a future "trust alt-add validation" refactor (a suppression flag on handle_block_to_main_chain) would convert the deferral into a live hole. Cursor advanced to H23/AA11.

Delegation used: 2 Sonnet sweeps (reorg apply-path deep trace; alt-vs-main check-for-check grid), each with verbatim anchors + coverage proofs + complement + did-not-examine. Opus directly verified the lynchpin (:1184/:1188-1207/:2903-2908) and made the load-bearing judgment that alt-chain storage is NOT consensus state so every alt-add deferral is re-checked at the full swap gauntlet. Sonnet facts tagged as evidence; the no-vector verdict is Opus-made.

Next smallest action (next fire): start **H23/AA11** (deep primitive correctness: multiexp / field-group ops / hash-to-point) per STATE.md CURSOR - promote, then up to 2 recon sweeps on whether a low-level primitive defect (BP+/CLSAG multiexp, fe_*/ge_* arithmetic, Hp/ge_fromfe) could produce a wrong-but-accepted result that flips a consensus accept (forged range/balance proof or key-image collision). Frame tightly to consensus-accept-flipping defects only (not perf/side-channel/wallet). Likely a thin clean negative (vendored, version-constant, upstream-tested). Ledger A34.

Belief-state update: **25 shapes addressed (14 Phase-1 + H14-H22), 0 live bugs, 0 blockers, 6 NON-inflation hardening notes (HN1-HN6) + 1 regression-watch (A33).** Tier-1 fully closed; three Tier-2/3 angles (AA6, AA7, AA8) and now the reorg/alt-chain asymmetry (AA9) closed clean. The reorg surface is sound: the alt path defers all value-conservation validation but the reorg re-runs the identical full gauntlet with rollback, and alt storage is not consensus state. Only H23/AA11 (deep primitives) remains in the prioritized frontier; after it the queue is exhausted and the next step is a re-survey of attack-angles.md / the Phase-2 close gate. Clean stopping point.

Belief-state line: I1 reinforced (reorg/alt-chain no-asymmetry, A33); frontier = H23/AA11 (deep primitive correctness), last prioritized angle before Phase-2 frontier exhaustion.

## Cycle 35 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H23/AA11 - deep crypto-primitive correctness (multiexp / field-group / hash-to-point)

Starting question (underpins I5/I6/I2): could a defect in a low-level crypto primitive - the BP+/CLSAG multiexp (straus/pippenger), field/group ops (fe_*/ge_*), or hash-to-point (ge_fromfe_frombytes_vartime / Hp) - produce a WRONG-but-accepted result that flips a CONSENSUS accept (forged range/balance proof verifying, or a key-image collision) -> inflation/double-spend? Promoted H23 (disagreement-pair + kill criteria). Lowest-yield angle (vendored ref10 ed25519, version-constant, upstream-tested); framed tightly to consensus-accept-flipping defects only (not perf/side-channel/wallet/liveness). NOTE: this `/loop` fire was a DUPLICATE launch - cron ed325111 already runs the 20m cadence; did NOT create a second cron (avoided the RUNBOOK double-fire hazard), just ran the cycle.

Method: 2 differently-framed Sonnet general-purpose sweeps - sweep 1 = multiexp implementations + edge-case grid (zero/identity/duplicate/empty/non-reduced scalar) + BP+/CLSAG acceptance test + attacker-vs-derived input provenance; sweep 2 = hash-to-point + point/field equality + canonical-encoding rejection on the accept path. Both returned verbatim anchors + coverage proofs (full-body line ranges to closing braces) + complement + did-not-examine; forbidden from "safe." Opus judged the crux (torsion-is-value-free) and the non-forgeability argument.

RESULT (Opus judgment): **H23/AA11 CLOSED negative (high confidence) -> ledger A34. No deep-primitive defect flips a consensus accept.**
- **(multiexp edge-safe + non-forgeable):** only `straus`/`pippenger` are live in verify (`bos_coster_heap_conv*` are DEAD code, grep over the 3 verify .cc files = 0 calls); every adversarial edge handled (empty->identity/throw, zero-scalar->digit-skip, identity-point->neutral, duplicate->group-law, non-reduced scalar->`integer*P=(scalar mod l)*P` for prime-order P). BP+ accept = `multiexp(data,2*maxMN)==rct::identity()` (`bulletproofs_plus.cc`:1097) over a single linear combination whose every attacker point (V,A,A1,B,L,R) is `scalarmult8`'d (x8 -> torsion-cleared -> prime-order, :931-939) with sc_check/sc_reduce-canonical scalars and a LOCAL random batch weight `skGen()` (:925) -> cannot be forced to identity without discrete log. CLSAG accept = `c_last==sig.c1` (`rctSigs.cpp`:982-983) over sc_check-canonical s_i/c1 (A29).
- **(field/encoding canonical + injective):** `ge_frombytes_vartime` REJECTS non-canonical `y>=p` (`crypto-ops.c`:1362-1367) + validates curve eqn + sign; `fe_tobytes` ALWAYS fully reduces (:1031-1121); balance `equalKeys(sumPseudoOuts,sumOutpks)` (`rctSigs.cpp`:1416) byte-compares `ge_p3_tobytes` outputs -> two distinct group elements cannot collide to the same 32 bytes.
- **(hash-to-point + generators sound):** `hash_to_p3` = `ge_mul8(elligator(keccak(P)))` (`rctOps.cpp`:658-665) -> cofactor-cleared prime-order; `H` is a FIXED compile-time constant `ge_p3_H` (`crypto-ops-data.c`:874, not attacker-controllable); key-image prime-order enforced separately `l*KI==O` + `KI!=identity` (`cryptonote_core.cpp`:1065-1077 = A6).
- **(the lone absence = value-free torsion):** the balance eqn decodes `outPk.mask`/`pseudoOuts` via `ge_frombytes_vartime` (accepts order-8 torsion) with NO prime-order check, but value lives in the prime-order H-direction and torsion is an orthogonal order-8 component with ZERO H-coefficient -> torsion cannot fake the prime-order value-conservation projection (= Phase-1 H1/A2/A5); range proof binds the prime-order value (A13/A14), CLSAG binds the pseudoOut opening (A19) with DB-sourced rings (A28).

Invariant impact: **I5 (range) and I6 (balance) reinforced at the primitive level** - the multiexp/field/hash-to-point machinery underpinning the range and balance checks exposes no consensus-accept-flipping defect; the balance equality is injective and torsion-robust at the primitive level (A34 composes A5/A13/A14/A19/A28/A31). No invariant moved to a worse state.

Hypotheses opened/closed: **H23/AA11 CLOSED (A34)**; AA11 -> CLOSED in attack-angles.md; H23 -> closed in hypotheses.md; I5/I6 lines updated. NON-inflation observations: unmasked hash-to-curve top bits (`crypto-ops.c`:2324, x8'd + keccak input -> non-value); CLSAG ring keys not scalarmult8'd (DB-sourced A28 + A19 binding); non-constant-time `equalKeys` (timing side-channel only). RESIDUAL: an upstream ed25519/ref10 bug is a global-ecosystem issue, out of this charter's Monero-consensus scope. Cursor advanced to FRONTIER-EXHAUSTION RE-SURVEY (no active hypothesis).

Delegation used: 2 Sonnet sweeps (multiexp edge-grid + acceptance provenance; hash-to-point/field-equality/canonical-encoding), each with anchored grids + coverage proofs + complement + did-not-examine. Opus made the load-bearing judgments (torsion-value-free crux; scalarmult8 + random-batch-weight non-forgeability; dead-code/edge-case sufficiency) and resolved the sweeps' flagged "outPk.mask no prime-order check" gap to the A2/A5 result. Sonnet facts tagged as evidence; the no-vector verdict is Opus-made.

Next smallest action (next fire): **FRONTIER-EXHAUSTION RE-SURVEY** per STATE.md CURSOR (NOT a hypothesis cycle). Re-read the full ideas/attack-angles.md end-to-end + confirm no un-promoted in-charter inflation angle remains (AA12=theft, AA13=parked, AA14=wallet out-of-charter); sanity-scan ledger residuals/regression-watches; if nothing new, write a Phase-2 frontier-exhausted summary into FINDINGS.md and append a BLOCKERS.md entry asking the human to decide Phase-2 close vs. new scope. HARD STOP on any publish/disclosure/baseline-tag action (charter hard limit + publishing-work.md §0, human-gated).

Belief-state update: **26 shapes addressed (14 Phase-1 + H14-H23), 0 live bugs, 0 blockers, 6 NON-inflation hardening notes (HN1-HN6) + 1 regression-watch (A33).** MILESTONE: the entire Opus-ranked frontier (Tier-1 H14-H18 + Tier-2/3 AA6/AA7/AA8/AA9/AA11) is now CLOSED clean negative. No inflation or double-spend vector found across: byte/encoding canonicality, deserialization, non-determinism/fail-open, ring/output validity, scalar canonicality, mempool/block divergence, cross-mechanism arithmetic extremes, HF-transition window, reorg/alt-chain asymmetry, and deep crypto primitives. The remaining backlog (AA12/AA13/AA14) is out-of-charter for inflation. Next step is the frontier-exhaustion re-survey + close-out, then a HUMAN decision on Phase-2 close. Clean stopping point + major milestone.

Belief-state line: prioritized frontier EXHAUSTED clean (26 shapes, 0 bugs); I5/I6 reinforced at the primitive level (A34); next = re-survey + human-gated Phase-2-close decision.

## Cycle 36 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: FRONTIER-EXHAUSTION RE-SURVEY + close-out (no hypothesis)

Not a hypothesis cycle. Per STATE CURSOR after the prioritized frontier closed at C35: re-survey the full attack-angles backlog for any un-promoted in-charter angle, sanity-scan ledger residuals, and (if nothing new) write a Phase-2 frontier-exhausted summary + log the human-gated close decision.

Method: Opus read the FULL ideas/attack-angles.md end-to-end (completeness judgment - not delegable, it IS the absence verdict) + cross-checked the backlog against the RingCT inflation/double-spend class space.

RESULT (Opus judgment): **Prioritized frontier EXHAUSTED clean. No un-promoted in-charter inflation/double-spend angle remains.**
- Every Tier-1 + Tier-2 angle (AA-UMBRELLA, AA1-AA11, AA10) is CLOSED with a ledger cite (A23-A34). The only un-worked residue is Tier-3, all explicitly out-of-charter for inflation: AA12 (RNG/nonce -> key recovery = THEFT), AA13 (difficulty/timestamp -> chain-stability, accelerates toward the same emission cap, NOT mint-from-nothing), AA14 (wallet/exchange: burning bug, tx_extra dup, multisig theft -> consensus-supply unaffected, mapped A17).
- Cross-checked the full inflation class space (range, balance, key-image/double-spend, ring-sig soundness, ring-member validity, coinbase/emission, version routing, non-determinism, mempool/cache, reorg, deserialization, primitives) - all covered. Blockchain PRUNING considered + mapped (sync-time concern gated by hash-of-hashes/checkpoint A20 + pool_supplement re-validation A30), NOT a tip-validation mint vector, not a fresh lead.
- Ledger residuals/watches sanity-scanned (A30 HN6, A32 get_ideal lag, A33 alt-add regression-watch, A34 ed25519-upstream, HN1-HN5): all correctly classified as watches/non-inflation; NONE warrants promotion to a fresh hypothesis.

Actions taken: (1) wrote Phase-2 FRONTIER-EXHAUSTED summary into FINDINGS.md §7 (H14-H23 table + frontier status + residual watches + guarded "point-in-time, not a clearance" framing) and updated the status banner (Phase-1+2 both closed clean, human-gated final determination). (2) Logged the Phase-2-close-vs-new-scope DECISION to BLOCKERS.md (2026-06-06, type=decision; options a=close/b=retarget/c=deepen; default=close). (3) Set STATE CURSOR to HOLDING with an explicit cheap next-fire instruction (check if human resolved the blocker; else add a one-line holding note and STOP - do NOT re-run the re-survey or re-audit closed angles). HARD STOP on publish/disclosure/baseline-tag (charter hard limit + publishing-work.md §0).

Delegation used: none (the re-survey is a pure Opus completeness/absence judgment; delegating it would reintroduce the silent-omission risk the methodology warns about).

Next smallest action (next fire): per the HOLDING cursor - FIRST check whether the human resolved the BLOCKERS.md 2026-06-06 decision (steer / new scope). IF resolved with a new in-charter angle: promote it as the next H## and run a normal cycle. IF still open: append a single one-line "holding - blocker open, no new scope" note to LOG.md, commit, and STOP (do not spin a full cycle on settled work).

Belief-state update: **26 shapes addressed (14 Phase-1 + H14-H23), 0 live bugs, 1 OPEN BLOCKER (Phase-2-close decision, awaited human call), 6 NON-inflation hardening notes (HN1-HN6) + 1 regression-watch (A33).** MILESTONE CONFIRMED: the in-charter inflation/double-spend frontier is genuinely exhausted clean negative across Phase 1 (per-mechanism) and Phase 2 (axiom layer). The loop has no remaining unblocked in-charter hypothesis; it is correctly HOLDING for the human Phase-2-close decision rather than manufacturing low-value work. This is the intended terminal state of the prioritized search, not a stall.

Belief-state line: frontier EXHAUSTED clean (26 shapes, 0 bugs); FINDINGS.md §7 records the Phase-2 close; HOLDING for human decision (BLOCKERS 2026-06-06); next fire is a cheap holding-check, not a cycle.

## HOLDING-TALLY (post-Cycle 36) - awaiting human Phase-2-close decision (BLOCKERS.md 2026-06-06)
Loop is alive and HOLDING per STATE CURSOR; prioritized in-charter frontier EXHAUSTED clean (no autonomous work remains). Each fire only re-checks the blocker + new-scope, then bumps this count. NO full cycle, NO re-audit of closed angles.
- Holding-checks: 9 (latest 2026-06-06) - blocker still open, no human commit since 39958f5, no new scope.

## SESSION CLOSE - 2026-06-06 (human-attended wrap-up)
This session: reconciled + committed the stranded Cycle 33 (H21/AA8 HF-transition close), then ran Cycles 34 (H22/AA9 reorg/alt-chain), 35 (H23/AA11 deep primitives) and 36 (frontier-exhaustion re-survey) - all clean negative (A32-A34). Prioritized in-charter frontier now EXHAUSTED: 26 shapes, 0 live bugs. Loop held (9 liveness checks) on the Phase-2-close decision, then the human reviewed and chose to PAUSE (none of close/retarget/deepen). Cron ed325111 stopped; BLOCKERS 2026-06-06 resolved; STATE cursor = PAUSED. Disk fully committed and consistent - safe to drop the conversation. RESUME: human picks (a) close / (b) retarget / (c) deepen, then re-launch loop-prompt.txt or steer interactively. No autonomous resume.

## RESUME - 2026-06-06 (human-attended steer) - Phase 2 PAUSE -> Phase 4 empirical validation
Not a hypothesis cycle - a human steer that re-opens the loop. The human triaged TRIAGE-new-angles.md and chose the
empirical-DEEPEN track (option (c) flavor): triage entry AA19 + mode M1. Decision: convert the load-bearing
reasoning-only closes (A2/A5/A34 torsion-value-free; A29 scalar canonicality; A23/A24 canonical re-encode; A13/A14
BP+ batch; A34 primitives) into INDEPENDENTLY COMPUTED results. This is a different METHOD (computation, not reading)
on the most load-bearing closed claims - explicitly NOT a re-audit of the static frontier, which stays exhausted
clean (26 shapes, A1-A34).

Actions taken (disk state set up so the loop boots straight into work):
- STATE.md: MODE -> Phase 4 (empirical validation); CURSOR -> ACTIVE (lead AA19a/H24) with a SCOPE STEER making
  pure-Python/standalone arithmetic checks explicitly UNBLOCKED and only real-binary build/isolated-net BLOCKED;
  QUEUE -> H24/AA19a .. H28/AA19e (5 pure-Python empirical cycles, top-down); prior PAUSED/HOLDING cursor ARCHIVED.
- ideas/attack-angles.md: added "PHASE 4 - EMPIRICAL VALIDATION TRACK" with AA19 (a-e) promoted ACTIVE + M1 mode.
- BLOCKERS.md: 2026-06-06 (Phase-2-close) marked SUPERSEDED by this resume; NEW 2026-06-06b logs Track B
  (build+link real verifier / isolated-net PoC) as a NON-stalling charter+toolchain blocker (no cmake; log-and-skip).
- TRIAGE-new-angles.md: decision lines filled - AA19 PROMOTED; AA15/AA17/AA21 DROP (already covered); AA16/AA20/
  AA22/AA24/AA25/AA26/AA27 + M2/M3 PARKED; R1 needs explicit charter retarget. File retained as the parked backlog.

Scope steer recorded for the unattended loop (the key non-obvious point): a pure-Python re-implementation of the
consensus arithmetic is interpreted, builds nothing, touches no network, runs no exploit -> it is UNBLOCKED read-only
audit work and is the live queue. ONLY building/linking the real Monero binaries or running a node is the blocker.
The loop must NOT self-block the whole phase as "a build."

Next smallest action (next fire): boot the MANDATORY capsule set, STARTUP RECONCILE (CURSOR now ACTIVE = this entry,
consistent), then promote H24/AA19a and run the first empirical cycle - write experiments/aa19a-torsion/ (pure-Python
ed25519), produce control/mutation/target fixtures in fixtures/, judge the result (Opus), record an A-number note,
update the AA19 status line, log a normal cycle entry, commit. Charter hard limits unchanged (no publish/disclosure/
baseline-tag; no build/isolated-net -> Track B blocker).

Belief-state line: loop RESUMED on Phase 4 empirical validation (human steer); static frontier stays exhausted clean
(26 shapes, A1-A34); live thread = re-derive the load-bearing closes by independent computation, lead H24/AA19a
(torsion-vs-value, the one intentional check-absence); 1 standing non-stalling blocker (Track B build).

### Addendum (same session, 2026-06-06) - queue deepened + FCMP++ removed
Per human follow-ups: (1) "add a few more so /loop has plenty to work with" -> promoted the strongest in-charter
parked candidates into a CONTINUATION queue after the empirical track: H29/AA22 (raw blob length vs canonical weight,
HN3 residual), H30/AA23 (miner-tx extra / merge-mining; concrete un-audited delta recent-deltas row 9), H31/AA18
(coinbase/miner-tx structural edges), H32/AA16 (deser entry-point breadth completeness), H33/M3 (differential vs
current master / advance-the-pin = the only present-day-bug finder, two-pin discipline). RESERVE (promote on demand):
AA20/AA24/AA25/AA26/AA27/M2. STATE.md QUEUE now holds 10 items (H24-H33) + reserve. (2) "remove FCMP++ - fully out of
scope": R1 REMOVED everywhere (STATE, attack-angles, triage) - not a candidate, not parked. Loop now has ~10 cycles
of work; lead remains H24/AA19a.

## Cycle 37 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H24/AA19a - torsion vs value (Phase-4 empirical, pure-Python)

First Phase-4 empirical-validation cycle (Track A: pure-Python, builds nothing, no network, no exploit - the in-scope
unblocked work per STATE scope-steer). Goal: convert the single most load-bearing reasoning-only close (A2/A5/A34:
"torsion on outPk.mask/pseudoOuts is value-free") into an INDEPENDENTLY COMPUTED result. Win condition = a computed
REFUTATION (promote to a live inflation hypothesis). Promoted H24 in hypotheses.md (kill criteria + fidelity caveat).

Method: Opus-AUTHORED a standalone ed25519 (`experiments/aa19a-torsion/torsion_vs_value.py`) - field/group ops,
ge_frombytes_vartime-faithful decode (rejects non-canonical y>=p), ge_p3_tobytes encode, CRT component extractors over
G = G_l x G_8. NO subagent delegation: per methodology, crypto reasoning stays on Opus (this is judgment, not
mechanical recon). Deterministic (no RNG): torsion T built as l*R (l clears the prime-order part) scanning y=2,3,...
-> self-verifying order-8 point, no memorized small-order hex.

RESULT (Opus judgment): **H24/AA19a CLOSED-CONFIRMED -> ledger A35. 18/18 predicted outcomes confirmed. NOT a
refutation - no live bug; the close hardens from "reasoned safe" to "computed safe."**
- (i) rct::H (const `8b655970…1f94`) decodes on-curve, re-encodes byte-identical to the const, l*H==O (prime-order), H!=O.
- (ii) genuine order-8 torsion T=l*R: 8T==O, 4T!=O, l*T!=O (computed l≡5 mod 8, so l*T=5*T≠O - matches the queue's prediction).
- (orth) G=G_l×G_8 decomposition exact: torsion_part(H)==O (H purely prime-order), prime_part(T)==O (T purely torsion),
  via CRT scalars k_l=8·(8⁻¹ mod l), k_8=l·(l⁻¹ mod 8).
- (iii) EXACT consensus balance test (addKeys sum -> ge_p3_tobytes byte-equality = the equalKeys path): honest 2-in/2-out
  PASSES; UNCANCELLED torsion on one pseudoOut -> byte INEQUALITY -> REJECT (no free value); CANCELLED torsion (same T on
  one input AND one output) -> PASSES but prime_part(sum) bit-identical to honest (zero value added).
- (iv) BP+ scalarmult8 clears torsion: 8*(C+T)==8*C (range-proof input torsion-blind).
- (v) ZERO DOF in the H-coefficient: adding torsion to a pure value point a*H changes the 32 wire bytes but
  prime_part (value) is UNCHANGED and the entire delta lives in G_8 (torsion_part==T) - value and torsion are
  independent coordinates that never trade.
Fixtures persisted: `fixtures/aa19a-torsion.json` (control PASS / mutation REJECT / target PASS-value-identical).

Invariant impact: **I6 (balance) and I5 (range) reinforced by independent computation** - A2/A5/A34 now have a
second-implementation computed confirmation, not just an orthogonality argument. No invariant moved to a worse state.

Hypotheses opened/closed: **H24/AA19a CLOSED-CONFIRMED (A35)**; AA19a status -> CLOSED-CONFIRMED in attack-angles.md,
AA19 lead advanced to AA19b; H24 entry added to hypotheses.md. FIDELITY CAVEAT logged: this re-implements the consensus
ARITHMETIC, not the real verRctSemanticsSimple/ge_frombytes binaries; the faithful linked-verifier confirmation is
Track B (build-gated, BLOCKERS.md 2026-06-06b) - the standalone↔ref10 agreement on torsion handling is the load-bearing
claim, not full binary equivalence.

Delegation used: none (Opus-authored computation; crypto judgment is non-delegable per methodology).

Next smallest action (next fire): start **H25/AA19b** (CLSAG scalar canonicality, re-validates A29) per STATE CURSOR -
pure-Python: compute that s and s+l give the identical group operation, that sc_check rejects s>=l, and that the key
image is independent of every signature scalar (no malleable second signature survives verify). Persist
experiments/aa19b-clsag-scalar/ + a control/mutation/target fixture; ledger A36; update the AA19b status line.

Belief-state update: **27 shapes addressed (14 Phase-1 + H14-H24), 0 live bugs, 1 standing non-stalling blocker
(Track B build), 6 NON-inflation hardening notes (HN1-HN6) + 1 regression-watch (A33).** Phase-4 empirical track
OPENED and producing: the lead/highest-yield item (torsion-vs-value, the one intentional check-absence) is now
COMPUTED-confirmed by an independent ed25519, agreeing with the reasoning-only close. Static frontier stays exhausted
clean (26 shapes, A1-A34). Queue continues H25/AA19b .. H28/AA19e. Clean stopping point.

Belief-state line: H24/AA19a COMPUTED-confirmed (A35, 18/18); I5/I6 reinforced by independent computation; live thread
= H25/AA19b (CLSAG scalar canonicality); 1 standing non-stalling blocker (Track B).

## Cycle 38 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H25/AA19b - CLSAG scalar canonicality (Phase-4 empirical, pure-Python)

Second Phase-4 empirical cycle (Track A: pure-Python, builds nothing, no network, no exploit). Goal: convert the
reasoning-only close A29 ("scalar non-canonicality cannot inflate or double-spend") into an INDEPENDENTLY COMPUTED
result. Win condition = a computed REFUTATION. Promoted H25 (kill criteria + fidelity caveat).

Method: Opus-AUTHORED a structurally-faithful pure-Python CLSAG (`experiments/aa19b-clsag-scalar/clsag_scalar.py`) -
real ring sign + the real verify equation (L_i = s_i·G + c·(mu_P·P_i + mu_C·(C_i-C_offset)), R_i = s_i·Hp(P_i) +
c·(mu_P·I + mu_C·D), c_next = Hs(ring,C_offset,msg,L_i,R_i), accept iff c==c1), n=4 ring, real index 2, signer knows
the spend key and the commitment-offset opening. NO subagent delegation (crypto judgment is non-delegable per
methodology). Deterministic seeded PRNG (no system RNG).

RESULT (Opus judgment): **H25/AA19b CLOSED-CONFIRMED -> ledger A36. 14/14 predicted outcomes confirmed. NOT a
refutation - no live bug; A29 hardens from "reasoned safe" to "computed safe."**
- (control) honest CLSAG signature verifies (c==c1); all honest s_i and c1 are sc_check-canonical.
- (1) the s->s+l malleability is REAL: s·G==(s+l)·G AND s·Hp(P)==(s+l)·Hp(P) (G order-l; Hp output x8-cleared
  prime-order), so the forged s_0+l signature VERIFIES when sc_check is disabled.
- (2) sc_check is exactly the gate: sc_check(s+l) false (s+l>=l); full verify REJECTS the s_0+l forgery (and c1+l)
  on the sc_check gate before the loop runs.
- (3) key-image independence: a 2nd independent honest signature (different RNG) verifies with a DIFFERENT (c1,s)
  vector but the SAME key image I (so both spends dedupe to ONE k_image); sig.I == x_spend·Hp(P_pi) exactly (fixed by
  the spend key, never derived from a scalar); flipping any s_i to another canonical value makes verify FAIL (c!=c1)
  while I is untouched -> no malleable 2nd signature survives, no second key image obtainable.
Fixtures: `fixtures/aa19b-clsag-scalar.json` (control VERIFY / mutation ACCEPT-without-gate-REJECT-with-gate / target
VERIFY-but-same-key-image).

Invariant impact: **I1 (no double-spend) and I8 (parse==verified) reinforced by independent computation** - A29's
"scalar malleability is blocked by sc_check, and the double-spend identity is scalar-independent" is now computed, not
just read. No invariant moved to a worse state.

Hypotheses opened/closed: **H25/AA19b CLOSED-CONFIRMED (A36)**; AA19b status -> CLOSED-CONFIRMED in attack-angles.md,
AA19 lead advanced to AA19c; H25 entry added to hypotheses.md. FIDELITY CAVEAT logged: reproduces the consensus
arithmetic + sc_check gate faithfully but uses sha256 (not Monero keccak) for the transcript - claims are algebraic
(group-op malleability, sc_check sufficiency, key-image independence), not exact challenge values; byte-faithful
linked-verifier confirmation = Track B (build-gated, BLOCKERS.md 2026-06-06b).

Delegation used: none (Opus-authored computation; crypto judgment non-delegable per methodology).

Next smallest action (next fire): start **H26/AA19c** (canonical re-encode / balance injectivity, re-validates
A23/A24) per STATE CURSOR - pure-Python: round-trip serialize->parse->re-serialize txid stability; non-canonical point
(y>=p) + overlong varint rejected; two-blobs-one-txid shown impossible for the accepted set. Persist
experiments/aa19c-canonical-encode/ + a control/mutation/target fixture; ledger A37; update the AA19c status line.

Belief-state update: **28 shapes addressed (14 Phase-1 + H14-H25), 0 live bugs, 1 standing non-stalling blocker
(Track B build), 6 NON-inflation hardening notes (HN1-HN6) + 1 regression-watch (A33).** Phase-4 empirical track:
2 of 5 AA19 items computed-confirmed (A35 torsion-value-free, A36 CLSAG scalar canonicality), both agreeing with the
reasoning-only closes. Static frontier stays exhausted clean (26 shapes, A1-A34). Queue continues H26/AA19c ..
H28/AA19e then the in-charter continuation (H29-H33). Clean stopping point.

Belief-state line: H25/AA19b COMPUTED-confirmed (A36, 14/14); I1/I8 reinforced by independent computation; live thread
= H26/AA19c (canonical re-encode / balance injectivity); 1 standing non-stalling blocker (Track B).

## Cycle 39 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H26/AA19c - canonical re-encode / balance injectivity (Phase-4 empirical, pure-Python)

Third Phase-4 empirical cycle (Track A: pure-Python, builds nothing, no network, no exploit). Goal: convert the
reasoning-only closes A23 (key-image encoding canonical) + A24 (deserialization canonical-strict) into INDEPENDENTLY
COMPUTED results. Win condition = a computed REFUTATION. Promoted H26 (kill criteria + fidelity caveat).

Method: Opus-AUTHORED a pure-Python point decode (ge_frombytes-faithful: rejects y>=p and x==0-with-sign), varint
read/write (faithful to common/varint.h non-minimal reject), and a toy tx (de)serializer with EOF check
(`experiments/aa19c-canonical-encode/canonical_encode.py`). NO subagent delegation (crypto/encoding reasoning is
non-delegable judgment per methodology). Deterministic.

RESULT (Opus judgment): **H26/AA19c CLOSED-CONFIRMED -> ledger A37. 15/15 predicted outcomes confirmed. NOT a
refutation - no live bug; A23/A24 harden from "reasoned safe" to "computed safe."**
- (1) POINT encoding canonical (A23): decode∘encode and encode∘decode are mutually inverse on the canonical set
  (bijective); all 19 non-canonical y-reps [p, p+18] REJECTED by strict decode; a LAX decoder maps the non-canonical
  twin y+p to the SAME point as y (y0=0) -> the y>=p reject is exactly the gate against two-encodings-one-point;
  x==0-with-sign-bit REJECTED.
- (2) VARINT canonical-strict (A24): minimal varints round-trip; every overlong/non-minimal varint (80 00, 81 80 00,
  ff 00, 80 80 00) REJECTED (byte==0 && shift!=0); trailing bytes after the object REJECTED (EOF check).
- (3) two-blobs-one-txid IMPOSSIBLE (A24): every accepted blob is a round-trip FIXPOINT (re-serialize(parse(blob))
  ==blob) so it IS its object's unique canonical form; distinct accepted objects -> distinct canonical blobs ->
  distinct txids (injective); all non-canonical alternates of one object (overlong varint, non-canonical key-image
  point y=p, trailing byte) are REJECTED at parse so never join the accepted set to share a txid.
Fixtures: `fixtures/aa19c-canonical-encode.json` (control PARSE+fixpoint / mutation 3x REJECT / target distinct-txids).

Invariant impact: **I8 (parse==verified) and I1 (no double-spend) reinforced by independent computation** - A23/A24's
"the wire encoding is canonical + injective so neither two-encodings-one-key-image nor two-blobs-one-txid is possible"
is now computed, not just read. No invariant moved to a worse state.

Hypotheses opened/closed: **H26/AA19c CLOSED-CONFIRMED (A37)**; AA19c status -> CLOSED-CONFIRMED in attack-angles.md,
AA19 lead advanced to AA19d; H26 entry added to hypotheses.md. FIDELITY CAVEAT logged: reproduces the encoding/parse
arithmetic + canonical-strict gates but uses sha256 (not Monero keccak) for txid - the injectivity claim is about the
serialization, holding up to a 256-bit hash collision (out of charter); byte-faithful linked-parser confirmation =
Track B (build-gated, BLOCKERS.md 2026-06-06b).

Delegation used: none (Opus-authored computation; encoding/crypto judgment non-delegable per methodology).

Next smallest action (next fire): start **H27/AA19d** (BP+ batch soundness, re-validates A13/A14), REDUCED-FORM per
STATE CURSOR - pure-Python: show the local random batch weight skGen() makes an invalid proof non-maskable by valid
neighbors (a forced MSM==identity needs a discrete log); do the structural/random-weight argument numerically and note
the FAITHFUL full BP+ verify as the Track-B build-gated follow-on (do NOT attempt to build). Persist
experiments/aa19d-bpp-batch/ + a control/mutation/target fixture; ledger A38; update the AA19d status line.

Belief-state update: **29 shapes addressed (14 Phase-1 + H14-H26), 0 live bugs, 1 standing non-stalling blocker
(Track B build), 6 NON-inflation hardening notes (HN1-HN6) + 1 regression-watch (A33).** Phase-4 empirical track:
3 of 5 AA19 items computed-confirmed (A35 torsion-value-free, A36 CLSAG scalar canonicality, A37 canonical encoding/
injectivity), all agreeing with the reasoning-only closes. Static frontier stays exhausted clean (26 shapes, A1-A34).
Queue continues H27/AA19d, H28/AA19e, then the in-charter continuation (H29-H33). Clean stopping point.

Belief-state line: H26/AA19c COMPUTED-confirmed (A37, 15/15); I8/I1 reinforced by independent computation; live thread
= H27/AA19d (BP+ batch soundness, reduced-form); 1 standing non-stalling blocker (Track B).

## Cycle 40 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H27/AA19d - BP+ batch soundness, reduced-form (Phase-4 empirical, pure-Python)

Fourth Phase-4 empirical cycle (Track A: pure-Python, builds nothing, no network, no exploit). Goal: convert the
reasoning-only close A13/A14 (BP+ batch verification sound; an invalid proof cannot be masked by neighbors/weights)
into an INDEPENDENTLY COMPUTED result, REDUCED-FORM (batch-combination layer only; faithful per-proof BP+ verify =
Track B, build-gated - did NOT build). Win condition = a computed REFUTATION. Promoted H27 (kill criteria + scope caveat).

Method: Opus-AUTHORED a pure-Python random-weight/Schwartz-Zippel sweep (`experiments/aa19d-bpp-batch/bpp_batch.py`).
EXACT reduction: every per-proof verification element E_j lives in the prime-order subgroup <G>, so E_j=e_j·G with
e_j==0 iff proof j valid, and the batch check sum_j weight_j·E_j==identity is EXACTLY sum_j weight_j·e_j≡0 (mod l).
Statistical sweep runs in the scalar domain (fast+exact); 20 real ed25519 group checks confirm group<=>scalar. NO
subagent delegation (crypto reasoning non-delegable per methodology). Deterministic seeded PRNG, 200k draws/sweep.

RESULT (Opus judgment): **H27/AA19d CLOSED-CONFIRMED (REDUCED-FORM) -> ledger A38. 9/9 predicted outcomes over 200k
weight draws/sweep. NOT a refutation - no live bug; A13/A14 (batch layer) harden from "reasoned safe" to "computed
safe."**
- (0) the prime-order scalar reduction is EXACT on real ed25519: group sum w_j·(e_j·G)==O <=> scalar sum w_j·e_j≡0.
- (control) a valid batch (all e_j==0) ACCEPTS for every weight draw.
- (1) lone invalid proof (E=5·G): ZERO false-accepts over 200k random skGen() draws (bound <= N/l ~ 2.8e-71).
- (2) masking with two attacker-chosen FIXED errors [a,b] + random weights: ZERO false-accepts (P=1/l~1.4e-76).
- (3) COUNTERFACTUAL (load-bearing): with a PREDICTABLE weight=1 the attacker sets [a,-a] -> errors cancel -> batch
  FALSE-ACCEPTS (confirmed scalar AND group); the same [a,-a] under the real random weights -> ZERO false-accepts over
  200k draws. The local random skGen() is exactly what closes the masking door.
- (4) the masking error e_2=-a·w1/w2 (mod l) is verify-time-determined: 5 fresh weight draws -> 5 DISTINCT required e_2,
  so no single proof-committed e_2 masks across the random weight (masking = a DL target chosen after skGen(); the proof
  is committed first -> impossible).
- (5) full random-invalid batch: ZERO false-accepts (Schwartz-Zippel <= 1/l).
Fixtures: `fixtures/aa19d-bpp-batch.json` (control ACCEPT / mutation ZERO-false-accept / target predictable-masks-random-does-not).

Invariant impact: **I5 (range proof) reinforced at the BATCH-combination layer by independent computation** - A14's
"a single invalid proof cannot be masked by neighbors/weights" is now computed (random-weight/SZ), not just read. No
invariant moved to a worse state. NOTE: per-proof BP+ soundness (the rest of I5) is NOT covered here - Track B.

Hypotheses opened/closed: **H27/AA19d CLOSED-CONFIRMED (REDUCED-FORM) (A38)**; AA19d status -> CLOSED-CONFIRMED in
attack-angles.md, AA19 lead advanced to AA19e; H27 entry added to hypotheses.md. SCOPE/FIDELITY CAVEAT logged: this is
the reduced-form batch argument (random weight + SZ via the exact prime-order scalar reduction), NOT a faithful per-proof
BP+ verify; faithful `bulletproof_plus_VERIFY` = Track B (build-gated, BLOCKERS.md 2026-06-06b); the V-binding half of
A13 is read-confirmed (bulletproofs_plus.cc:841), not re-computed.

Delegation used: none (Opus-authored computation; crypto judgment non-delegable per methodology).

Next smallest action (next fire): start **H28/AA19e** (multiexp / field EDGE, re-validates A34) per STATE CURSOR - the
LAST AA19 empirical item, lowest yield (vendored ref10) - pure-Python: straus/pippenger-style multiexp on zero /
duplicate / identity points behaves per the group law; field decode rejects non-canonical. Persist
experiments/aa19e-multiexp-edge/ + a control/mutation/target fixture; ledger A39; update the AA19e status line. After
H28 the AA19a-e empirical track is complete -> the queue continues to the in-charter CONTINUATION (H29/AA22 ..).

Belief-state update: **30 shapes addressed (14 Phase-1 + H14-H27), 0 live bugs, 1 standing non-stalling blocker
(Track B build), 6 NON-inflation hardening notes (HN1-HN6) + 1 regression-watch (A33).** Phase-4 empirical track:
4 of 5 AA19 items computed-confirmed (A35 torsion-value-free, A36 CLSAG scalar canonicality, A37 canonical encoding/
injectivity, A38 BP+ batch random-weight soundness reduced-form), all agreeing with the reasoning-only closes. Static
frontier stays exhausted clean (26 shapes, A1-A34). Queue continues H28/AA19e then the continuation (H29-H33). Clean
stopping point.

Belief-state line: H27/AA19d COMPUTED-confirmed reduced-form (A38, 9/9 over 200k draws); I5 batch layer reinforced;
live thread = H28/AA19e (multiexp/field edge, last AA19 item); 1 standing non-stalling blocker (Track B).

## Cycle 41 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H28/AA19e - multiexp / field edge (Phase-4 empirical, pure-Python) [LAST AA19 ITEM]

Fifth + final Phase-4 AA19 empirical cycle (Track A: pure-Python, builds nothing, no network, no exploit). Goal:
convert the multiexp/field half of A34 ("the multiexp/field primitives as used on the accept path produce no
wrong-but-accepted result") into an INDEPENDENTLY COMPUTED result. Lowest-yield AA19 item (vendored ref10). Win
condition = a computed REFUTATION. Promoted H28 (kill criteria + fidelity caveat).

Method: Opus-AUTHORED THREE independent multi-scalar-mult algorithms in `experiments/aa19e-multiexp-edge/multiexp_edge.py`
- naive per-term, Straus (simultaneous bitwise, full-integer scalars), Pippenger (bucket, c=4 windows) - and
cross-checked all three on every adversarial edge ref10's straus/pippenger must handle. Using THREE independent algos
(not one) makes a logic error visible as a disagreement. NO subagent delegation (crypto reasoning non-delegable).
Deterministic seeded PRNG.

RESULT (Opus judgment): **H28/AA19e CLOSED-CONFIRMED -> ledger A39. 11/11 predicted outcomes confirmed. NOT a
refutation - no live bug; A34 (multiexp/field half) hardens from "reasoned safe" to "computed safe."**
- (a) empty -> identity; (b) zero scalar -> term skipped -> identity; (c) identity point * nonzero -> identity;
  (d) duplicate point -> (s1+s2)*P (group law); (e) NON-REDUCED scalar: raw (s0+l)*P == s0*P (prime-order absorbs +l),
  all 3 algos reduce identically; (f) random batch n=12: all 3 agree.
- (g) MSM==identity is a FAITHFUL accept test: a crafted zero-sum combination -> identity -> ACCEPT (all agree); any
  single-scalar perturbation -> non-identity -> REJECT (all agree). No algorithm-specific wrong-accept can flip a
  BP+/CLSAG `multiexp(...)==identity`.
- (h) field decode REJECTS non-canonical y>=p, ACCEPTS+round-trips the canonical twin (full result A37/AA19c).
Fixtures: `fixtures/aa19e-multiexp-edge.json`.

Invariant impact: **I5/I6 reinforced at the multiexp primitive level by independent computation** - A34's multiexp/
field half is now computed (3-algorithm agreement + accept-test faithfulness), not just read. No invariant moved to a
worse state.

Hypotheses opened/closed: **H28/AA19e CLOSED-CONFIRMED (A39)**; AA19e status -> CLOSED-CONFIRMED + **AA19 TRACK
COMPLETE** in attack-angles.md; H28 entry added to hypotheses.md. FIDELITY CAVEAT logged: multiexp ALGEBRA/edge
re-implementation; byte-faithful ref10 `multiexp.cc` confirmation = Track B (build-gated, BLOCKERS.md 2026-06-06b).

Delegation used: none (Opus-authored computation; crypto judgment non-delegable per methodology).

MILESTONE: **the AA19a-e Phase-4 empirical-validation track is COMPLETE (A35-A39, 0 refutations).** The five
load-bearing reasoning-only closes are now INDEPENDENTLY COMPUTED: A2/A5 torsion-value-free (A35), A29 CLSAG scalar
canonicality (A36), A23/A24 canonical encoding/injectivity (A37), A13/A14 BP+ batch random-weight soundness reduced-
form (A38), A34 multiexp/field edge (A39). Every computation AGREED with the static close - no reasoning error
surfaced. The single remaining empirical gap is the build-gated faithful-verifier confirmation (Track B), pre-logged
non-stalling.

Next smallest action (next fire): the AA19 empirical track is done; advance to the in-charter CONTINUATION queue per
STATE CURSOR - **H29 / AA22** (raw blob length vs canonical parsed tx weight; HN3/A24 residual): does ANY consensus
size/weight/fee decision use the raw wire blob length while validation/hash use the canonical parsed tx? This is a
normal Phase-2-style STATIC cycle (Opus judges + Sonnet recon), NOT pure-Python. FIRST grep the ledger + checks-coverage
to confirm it is still un-mined, then promote H29 and run up to 2 recon sweeps. Ledger A40.

Belief-state update: **31 shapes addressed (14 Phase-1 + H14-H28), 0 live bugs, 1 standing non-stalling blocker
(Track B build), 6 NON-inflation hardening notes (HN1-HN6) + 1 regression-watch (A33).** Phase-4 empirical track
COMPLETE: 5 of 5 AA19 items computed-confirmed (A35-A39), all agreeing with the reasoning-only closes - the most
load-bearing crypto results now have independent-computation backing. Static frontier stays exhausted clean (26 shapes,
A1-A34). Queue now enters the in-charter CONTINUATION (H29/AA22 .. H33/M3). Clean stopping point + milestone.

Belief-state line: AA19a-e empirical track COMPLETE (A35-A39, 0 refutations); load-bearing closes now independently
computed; live thread = H29/AA22 (raw-blob-length vs canonical-parse, static cycle); 1 standing non-stalling blocker
(Track B).

## Cycle 42 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H29/AA22 - raw blob length vs canonical parsed tx weight (in-charter CONTINUATION, STATIC cycle)

First in-charter CONTINUATION cycle after the AA19a-e empirical track completed (static recon + Opus judgment, NOT
pure-Python). Grep-confirmed AA22 still un-mined (UNMINED/QUEUED; HN3 named smell; not covered by A24/A25 which closed
the generic lax-overload question). Question: does ANY consensus size/weight/fee decision use the RAW wire blob length
while validation/hash use the canonical parsed tx, so a trailing-byte-padded blob creates a weight/fee/accept-vs-reject
divergence -> inflation? Promoted H29 (disagreement-pair + kill criteria).

Method: 2 differently-framed Sonnet general-purpose sweeps (completeness discipline: Opus-defined grid axes, verbatim
file:line anchors per cell, coverage proof, complement, did-not-examine, forbidden from "safe"): sweep 1 = WEIGHT-SOURCE
trace (where every tx/block byte-length number originates: raw received bytes vs canonical re-serialization vs stored
DB); sweep 2 = WEIGHT-CONSUMER trace (every consensus decision consuming a weight/size + the lax-parse paths' weight
recording). Both returned anchored grids. **Opus then DIRECTLY verified the 2 load-bearing residuals both sweeps left
unresolved** (calibration): `parse_and_validate_block_from_blob` (`cryptonote_format_utils.cpp`:1540) parses via
`::serialization::serialize` (STRICT, EOF-checked -> trailing bytes on a block blob rejected) and does NOT set the
embedded `miner_tx.blob_size` (so coinbase weight re-serializes canonically).

RESULT (Opus judgment): **H29/AA22 CLOSED negative (high confidence) -> ledger A40. No raw-blob-length-vs-canonical-
weight discrepancy reaches a consensus accept in an inflationary direction.**
- (weight sources) tx: `parse_and_validate_tx_from_blob` sets blob_size from raw (:208/237) but parses STRICT (:204,
  trailing bytes rejected = A24) so raw==canonical; the lax `_base_from_blob` (:215) never sets blob_size -> canonical
  recompute. block: strict parse (:1540), miner_tx.blob_size unset -> coinbase weight canonical (`blockchain.cpp`:4069);
  fluffy-supplement tx (:4184 `get_transaction_weight(tx, txblob.size())`) was strict-parsed (`protocol_handler.inl`:127)
  so raw==canonical; pruned -> `get_pruned_transaction_weight` (object-derived).
- (no under-count) trailing bytes only ADD length; lax recomputes canonical -> a block can never be made to appear
  LIGHTER than canonical, so it cannot dodge the `current_block_weight > 2*median` cap (`cryptonote_basic_impl.cpp`:107).
- (deflationary-only) a larger recorded weight only shrinks the reward (penalty) or rejects the block -> never mint (A18/A31).
- (lone raw compare is conservative) `check_incoming_block_size` (`cryptonote_core.cpp`:1490) rejects oversized raw
  block blobs PRE-parse -> can only false-REJECT, never false-accept; padded block fails the strict parse anyway.
- (fee/weight relay-only) `check_fee` is `tx_pool::add_tx`-only and bypassed for `kept_by_block`; block-add never
  fee-checks -> not a consensus accept/reject.

Invariant impact: **I7 (version/type/size cannot route around I1-I6) and I8 (parse==verified) reinforced** - the
HN3/A24 residual "future raw-length dependency" is mapped and closed; consensus weight rides the strict-parse gate or a
canonical recompute, and weight only ever moves the reward deflationarily. No invariant moved to a worse state.

Hypotheses opened/closed: **H29/AA22 CLOSED negative (A40)**; AA22 -> CLOSED in attack-angles.md; H29 entry added to
hypotheses.md. REGRESSION-WATCH logged (not a current bug): the relay-tx pool weight (`cryptonote_core.cpp`:806
`get_transaction_weight(tx, tx_blob.size())`) is canonical-valued ONLY because the relay parse is strict; a future
relaxation to a lax parse keeping `tx_blob.size()` would make raw>canonical (deflationary but split-risky) - same class
as A33's alt-path watch. Low-risk un-traced: the `m_blocks_hash_check[h].second` checkpoint-weight override
(`blockchain.cpp`:4272, pruned path, gated by hash-of-hashes A20).

Delegation used: 2 Sonnet sweeps (weight-source grid; weight-consumer + lax-path grid), each with verbatim anchors +
coverage proof + complement + did-not-examine. Opus directly verified the 2 unresolved load-bearing residuals (strict
block parse + miner_tx.blob_size unset) and made the no-vector judgment. Sonnet facts tagged as evidence; the verdict is
Opus-made.

Next smallest action (next fire): start **H30 / AA23** (miner-tx `extra` / merge-mining / nonce consensus coupling)
per STATE CURSOR - concrete delta (recent-deltas row 9, `2eed71e57` off-by-one in `add_extra_nonce_to_tx_extra`
length): does any parsed `extra` value feed reward/accounting/validation rather than only identity/PoW? Static cycle
(Opus judges + Sonnet recon). FIRST grep ledger+checks-coverage to confirm still un-mined, then promote H30 + up to 2
recon sweeps. Ledger A41.

Belief-state update: **32 shapes addressed (14 Phase-1 + H14-H29), 0 live bugs, 1 standing non-stalling blocker
(Track B build), 6 NON-inflation hardening notes (HN1-HN6) + 2 regression-watches (A33 alt-path, A40 relay-weight).**
The AA19a-e empirical track stays complete (A35-A39). The first continuation static angle (AA22 raw-blob-length) closed
clean negative: consensus weight rides the strict-parse gate or recomputes canonically, and weight is deflationary-only.
Static frontier (now incl. AA22) stays exhausted clean. Queue continues H30/AA23 .. H33/M3. Clean stopping point.

Belief-state line: H29/AA22 CLOSED negative (A40); I7/I8 reinforced (raw-length residual mapped + closed); live thread
= H30/AA23 (miner-tx extra / merge-mining coupling, concrete delta); 1 standing non-stalling blocker (Track B) + 2
regression-watches.

## Cycle 43 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H30/AA23 - miner-tx extra / merge-mining / nonce consensus coupling (CONTINUATION, STATIC cycle)

Second in-charter CONTINUATION cycle (static recon + Opus judgment, NOT pure-Python). Grep-confirmed AA23 still
un-mined (A17 asserts at a high level "consensus never derives amounts from tx_extra"; AA23 deepens that concretely +
adds merge-mining/nonce + the recent-deltas row 9 delta `2eed71e57`). Question: can miner-tx `extra` / merge-mining /
the mining nonce influence MONEY (reward/emission/balance) rather than only PoW/identity, or fork consensus via a
differently-parsed extra -> inflation/double-spend? Promoted H30 (disagreement-pair + kill criteria).

Method: 2 differently-framed Sonnet sweeps (completeness discipline: Opus-defined grid axes, verbatim anchors,
coverage proof, complement): sweep 1 = enumerate EVERY consensus-path `tx.extra`/`miner_tx.extra` consumer and classify
what it feeds (a IDENTITY / b PoW / c MONEY / d IGNORED); sweep 2 = merge-mining PoW path + the `add_extra_nonce_to_tx_extra`
construction-vs-validation classification + the parse/reject behavior. Both returned anchored grids. **Opus directly
verified the load-bearing opaqueness point** (calibration): `extra` is `std::vector<uint8_t>` (`cryptonote_basic.h`:181)
serialized via `FIELD(extra)` (:189) = varint-len + RAW bytes, so the tx/block hash is over the raw extra bytes (not
re-parsed tags).

RESULT (Opus judgment): **H30/AA23 CLOSED negative (high confidence) -> ledger A41. No miner-tx extra / merge-mining /
nonce value feeds money; consensus treats extra as an opaque, size-capped, hash-committed byte blob.**
- (zero money consumers) every consensus extra-consumer feeds IDENTITY (`get_tx_pub_key_from_extra` :643,
  `get_additional_tx_pub_keys_from_extra` :683 -> output ownership; `lookup_acc_outs` tests-only) or PoW or IGNORED;
  `grep .extra` in blockchain.cpp = 3 padding + 1 loop-var, none in validation.
- (validate_miner_transaction reads nothing from extra) reward = `vout` amounts bound by `get_block_reward(weight,
  already_generated_coins, version)` - no extra arg.
- (opaque + hash-committed) FIELD(extra) over raw byte-vector -> hash over raw bytes -> no parse-driven split;
  `parse_tx_extra` never called on the block/tx validation path; malformed extra IGNORED (can't gate acceptance).
- (merge-mining never verified for money) MM tag write-only on the RPC template path (`core_rpc_server.cpp`:2128),
  consensus never checks the aux merkle root/depth; MM affects only miner_tx hash -> `get_block_longhash` PoW.
- (the 2eed71e57 delta is construction-side) `add_extra_nonce_to_tx_extra` (`cryptonote_format_utils.cpp`:717) has 22
  callers, ALL build/wallet/test, ZERO consensus-validation; uint8_t->varint length fix (identical for nonces 0-127,
  guard <=255 present before+after); nonce feeds PoW/payment-id, never money; even the pre-fix bug = wallet-parse, not
  consensus.

Invariant impact: **I8 (parse==verified) and I9 (block/coinbase structure) reinforced** - the miner-tx extra surface
is opaque to consensus accounting and the merge-mining/nonce paths feed only PoW; concretely confirms A17's
"consensus never derives amounts from tx_extra." No invariant moved to a worse state.

Hypotheses opened/closed: **H30/AA23 CLOSED negative (A41)**; AA23 -> CLOSED in attack-angles.md; H30 entry added to
hypotheses.md. NON-inflation note: `MAX_TX_EXTRA_SIZE` is bypassed for `kept_by_block` (block-embedded txs,
`tx_pool.cpp`:186) - benign (extra opaque + non-monetary; oversized extra only raises weight -> deflationary penalty).

Delegation used: 2 Sonnet sweeps (extra-consumer class grid; merge-mining + add_extra_nonce construction-vs-validation),
each with verbatim anchors + coverage proof + complement. Opus directly verified the opaque-serialization point and made
the no-money-consumer completeness verdict. Sonnet facts tagged as evidence; the verdict is Opus-made.

Next smallest action (next fire): start **H31 / AA18** (coinbase / miner-tx structural edges beyond the A18 total
bound) per STATE CURSOR - surviving structural edges: miner-tx output TYPE, unlock semantics, and whether any
coinbase-specific shape routes around the normal cleartext-output accounting (the `extra` sub-edge is now covered by
A41). Static cycle (Opus judges + Sonnet recon). FIRST grep ledger+checks-coverage to confirm still un-mined, then
promote H31 + up to 2 recon sweeps. Ledger A42.

Belief-state update: **33 shapes addressed (14 Phase-1 + H14-H30), 0 live bugs, 1 standing non-stalling blocker
(Track B build), 6 NON-inflation hardening notes (HN1-HN6) + 2 regression-watches (A33 alt-path, A40 relay-weight).**
The AA19a-e empirical track stays complete (A35-A39). Continuation static angles AA22 (A40) + AA23 (A41) both closed
clean negative. Static frontier (now incl. AA22/AA23) stays exhausted clean. Queue continues H31/AA18, H32/AA16,
H33/M3. Clean stopping point.

Belief-state line: H30/AA23 CLOSED negative (A41); I8/I9 reinforced (extra opaque + non-monetary, MM/nonce PoW-only);
live thread = H31/AA18 (coinbase/miner-tx structural edges); 1 standing non-stalling blocker (Track B) + 2 regression-watches.

## Cycle 44 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H31/AA18 - coinbase / miner-tx structural edges (CONTINUATION, STATIC cycle)

Third in-charter CONTINUATION cycle (static recon + Opus judgment, NOT pure-Python). Grep-confirmed AA18 still
un-mined: A18/B1/B2/H12 closed the TOTAL bound + emission + already_generated_coins cap + output-sum overflow; AA18
targets the surviving STRUCTURAL edges (output TYPE, count, unlock, version/RingCT-null, cleartext-accounting routing).
Question: can a coinbase structural edge route around the cleartext-output accounting or the total bound -> inflation?
Promoted H31 (disagreement-pair + kill criteria).

Method: 2 differently-framed Sonnet sweeps (completeness discipline: Opus-defined axes, verbatim anchors, coverage
proof, complement): sweep 1 = output-accounting completeness (does any output type carry value outside tx_out.amount;
get_outs_money_amount / money_in_use / check_outs_overflow + the txout_target_v variant value-field audit); sweep 2 =
full structural-check grid on prevalidate/validate_miner_transaction + check_output_types + 5 sub-questions (count,
type, unlock, RCT-null, txin_gen). Both returned anchored grids.

RESULT (Opus judgment): **H31/AA18 CLOSED negative (high confidence) -> ledger A42. No coinbase structural edge mints
beyond the A18 total bound.**
- (value type-independent + fully summed) `tx_out.amount` is the OUTER struct field (`cryptonote_basic.h`:154-168); all
  4 txout_target_v variants carry ZERO independent value fields; `money_in_use` inline loop (`blockchain.cpp`:1383-1385)
  + get_outs_money_amount sum every output with no type filter -> no output type hides value.
- (overflow per-step guarded) check_outs_overflow (`cryptonote_format_utils.cpp`:890-900) runs in prevalidate before
  the bound -> no multi-output wrap undercount.
- (no hidden/committed value) RCTTypeNull REQUIRED at HF12+ (`blockchain.cpp`:1353-1355); serializer empties
  outPk/ecdhInfo (`rctTypes.h`:337) -> coinbase value always cleartext.
- (no real spending input) vin==1 + txin_gen + height match (`blockchain.cpp`:1348-1358); check_tx_inputs never run on
  miner_tx.
- (output types whitelisted) check_output_types HF16 -> txout_to_tagged_key only; script/scripthash unreachable.
- (exact unlock + exact reward) unlock_time == height+60 EXACT (:1364); reward exact == at HF13+ (:1421, = A18).
- (no vout count cap) benign - sum exactly bounded + overflow-guarded + weight-limited.

Invariant impact: **B1 (coinbase total + no improper outputs) and I9 reinforced for the STRUCTURAL surface** - output
value is type-independent and fully summed, no committed/hidden coinbase value, no spending input, types whitelisted,
unlock+reward exact. Completes A18/B1 beyond the total bound. No invariant moved to a worse state.

Hypotheses opened/closed: **H31/AA18 CLOSED negative (A42)**; AA18 -> CLOSED in attack-angles.md; H31 entry added to
hypotheses.md. HISTORICAL-only non-vector logged: HF<12 version=2 non-null-RCT skip is dead on mainnet (HF16 pin,
checkpoint-pinned A20). NON-issues by design: check_tx_outputs/check_outs_valid not applied to miner_tx (RCTTypeNull
moots the RCT-type gates); no vout.size() cap (sum exactly bounded).

Delegation used: 2 Sonnet sweeps (output-accounting completeness + variant value-field audit; structural-check grid +
5 sub-questions), each with verbatim anchors + coverage proof + complement. Opus made the type-independent-summation
completeness verdict + the no-hidden-value/no-spending-input + historical-gap-unreachable judgments. Sonnet facts
tagged as evidence; the verdict is Opus-made.

Next smallest action (next fire): start **H32 / AA16** (deserialization entry-point breadth) per STATE CURSOR -
completeness check: does EVERY consensus-feeding decode path (P2P relay, get_blocks.bin sync, RPC tx submission, txpool
load, pruned-block reconstruction) funnel through strict parse OR match HN3's uniform-lax split-safe argument? Pairs
with AA22 (A40). Static cycle (Opus judges + Sonnet recon). FIRST grep ledger+checks-coverage to confirm still un-mined,
then promote H32 + up to 2 recon sweeps. Ledger A43.

Belief-state update: **34 shapes addressed (14 Phase-1 + H14-H31), 0 live bugs, 1 standing non-stalling blocker
(Track B build), 6 NON-inflation hardening notes (HN1-HN6) + 2 regression-watches (A33 alt-path, A40 relay-weight).**
AA19a-e empirical track stays complete (A35-A39); continuation static angles AA22 (A40), AA23 (A41), AA18 (A42) all
closed clean negative. Static frontier (now incl. AA22/AA23/AA18) stays exhausted clean. Queue continues H32/AA16 then
H33/M3 (advance-the-pin, the only present-day-bug item). Clean stopping point.

Belief-state line: H31/AA18 CLOSED negative (A42); B1/I9 reinforced (coinbase structurally tight: cleartext-only,
type-whitelisted, exact bound); live thread = H32/AA16 (deser entry-point breadth); 1 standing non-stalling blocker
(Track B) + 2 regression-watches.

## Cycle 45 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H32/AA16 - deserialization entry-point breadth (CONTINUATION, STATIC completeness cycle)

Fourth in-charter CONTINUATION cycle (static recon + Opus judgment, NOT pure-Python). Completeness/breadth angle:
does EVERY consensus-feeding decode path funnel through strict parse OR match HN3's uniform-lax split-safe argument?
A24/A25/HN3 closed the canonical parser + the lax-overload residual; AA16 is the full entry-point breadth check.
Promoted H32 (disagreement-pair + kill criteria). This is the highest silent-omission-risk class, so DOUBLE-COVERED.

Method: 2 differently-framed Sonnet sweeps over the same target (per the double-cover discipline for load-bearing
enumerations): sweep A = by NETWORK/RPC HANDLER (every P2P NOTIFY_* + RPC endpoint + sync pre-pass that ingests
tx/block bytes); sweep B = by PARSE CALL-SITE (grep-count-reconciled inventory of every parse_and_validate_*_from_blob
call site, classified A=new-ingest / B=re-parse-accepted / C=wallet-RPC-tool-test). Both returned anchored grids with
grep-count reconciliation (34/27/6/47 hits per parse-fn). Opus then DIRECTLY closed the residual both sweeps flagged
(hand-rolled binary_archive<false>-direct + JSON-RPC paths) via grep.

RESULT (Opus judgment): **H32/AA16 CLOSED negative (high confidence) -> ledger A43. Entry-point breadth is complete +
split-safe; no consensus-feeding path bypasses strict-before-commit or the HN3 uniform-lax argument.**
- Parse-fn strictness: tx_from_blob (:204) + block_from_blob (:1542) = STRICT (EOF-checked); tx_base_from_blob (:215) +
  tx_prefix_from_blob (:225) = LAX.
- Class-A (new consensus ingest) all STRICT-before-commit: new tx (P2P :904 + RPC on_send_raw_tx :1225 -> handle_incoming_tx
  :799 STRICT -> add_tx full validation); new block (P2P fluffy :628 / sync :1130/:1396 + RPC on_submitblock :2179 ->
  block_from_blob STRICT -> handle_block_to_main_chain full validation); fluffy non-pruned supplement :127 STRICT.
- The 3 class-A LAX paths are NON-GATING: (i) scan-table prefetch (blockchain.cpp:5088, authoritative check re-resolves
  from DB); (ii) pruned-sync supplement (protocol_handler.inl:122, allow_pruned=false at tip so unreachable; txid via
  get_pruned_transaction_hash bound to block tx_hashes Merkle root committed by PoW); (iii) alt-chain pruned weight
  (blockchain.cpp:2111, re-validated at reorg-swap, A33).
- LAX confined to class-B re-parse of already-accepted data (txpool init/prune/expiry :443/:780/:1963, DB reload/migration)
  + pruned-HISTORICAL sync (A20-gated hash-of-hashes, not tip sig re-verify); at the tip everything is full + STRICT.
- No bypass: every binary_archive<false> direct use (29 hits) is the named wrapper itself, tx_extra parsing (A41), or
  wallet/multisig/offline-tool (class C); RPC consensus ingest is hex-blob (tx_as_hex :1255 / req[0] :2168) -> STRICT
  parse; no structured-JSON consensus tx/block.

Invariant impact: **I8 (parse==verified) and I1 reinforced at the breadth level** - the full set of consensus-feeding
decode entry points is mapped; every one is strict-before-commit or non-gating-lax bound by a strict-validated hash.
Extends A24/A25/HN3 (uniform-lax split-safe) to the complete surface; pairs with A40 (raw-blob-length). No invariant
moved to a worse state.

Hypotheses opened/closed: **H32/AA16 CLOSED negative (A43)**; AA16 -> CLOSED in attack-angles.md; H32 entry added to
hypotheses.md. RESIDUAL (non-vector, bounded): pruned-tx LAX parsing exists only on historical-block sync (A20-gated,
skips prunable-sig re-verify by design); scan-table is a prefetch optimization (miss -> DB lookup). Same A20-pruning +
A40-raw-length dependency class.

Delegation used: 2 Sonnet double-cover sweeps (by-handler + by-call-site, grep-count-reconciled), each with verbatim
anchors + coverage proof + complement. Opus made the strict-before-commit / non-gating-lax / confined-to-historical-sync
completeness verdict and directly closed the binary_archive-direct + JSON-RPC residual. Sonnet facts tagged as
evidence; the completeness verdict is Opus-made.

Next smallest action (next fire): start **H33 / M3** (differential vs current master, advance-the-pin mode) per STATE
CURSOR - the LAST queued continuation item and the ONLY one that can find a present-day bug. First step is a BENIGN
`git -C monero fetch` + `git diff pin..origin/master` over the CONSENSUS dirs (a repo read, NOT the live Monero P2P
network - allowed). Survey post-pin consensus changes for inflation-relevant regressions; record as a NEW point-in-time
result (two-pin discipline: state the pin AND the master commit in LOG/STATE). Do NOT advance the operational pin
(101e607139) without a human note -> if a pin-advance is warranted, log it to BLOCKERS.md. Ledger A44.

Belief-state update: **35 shapes addressed (14 Phase-1 + H14-H32), 0 live bugs, 1 standing non-stalling blocker
(Track B build), 6 NON-inflation hardening notes (HN1-HN6) + 2 regression-watches (A33 alt-path, A40 relay-weight).**
AA19a-e empirical track complete (A35-A39); continuation static angles AA22 (A40), AA23 (A41), AA18 (A42), AA16 (A43)
all closed clean negative. Static frontier (now incl. all of AA22/AA23/AA18/AA16) stays exhausted clean. Only H33/M3
(advance-the-pin differential) remains in the queue - after it the queue is exhausted (FURTHER RESERVE angles promote
on demand). Clean stopping point.

Belief-state line: H32/AA16 CLOSED negative (A43); I8/I1 reinforced (deser entry-point breadth complete + split-safe);
live thread = H33/M3 (advance-the-pin differential, last queued item, only present-day-bug finder); 1 standing
non-stalling blocker (Track B) + 2 regression-watches.

## Cycle 46 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H33/M3 - differential vs current master (advance-the-pin); QUEUE-EXHAUSTION milestone

Fifth + LAST in-charter CONTINUATION cycle (queue item 10). M3 = the only queued item that can find a PRESENT-DAY bug:
diff the operational pin against current master for a post-pin consensus regression. Promoted H33 (disagreement-pair +
kill criteria). NEW point-in-time result (two-pin discipline).

Method: STARTUP found origin/master already locally == pin (101e60713, 0 commits ahead). Per the STATE M3 steer's
explicit authorization, ran the BENIGN read-only `git fetch --no-tags origin master` (a source fetch from github.com,
NOT the forbidden live Monero P2P network; the detached-HEAD operational pin is UNCHANGED). Fetch revealed master
advanced to 8e3e85fda (2026-06-06), 7 commits ahead. Opus triaged the 7-commit delta directly (small enough; no
delegation): commit subjects + `git diff --name-only`/`--stat` + a consensus-keyword grep over the full diff.

RESULT (Opus judgment): **H33/M3 CLOSED negative (high confidence, point-in-time) -> ledger A44. No post-pin consensus
regression; the pin is consensus-EQUIVALENT to current master.**
- Pin `101e60713` (2026-06-05, version-string v0.18.0.0-1809) is NOT 2022-era as the M3 entry assumed - it is recent
  master-minus-7. The differential is small.
- The 7 commits (8e3e85fda/bf23534c8/f13bebf39 merges; 4a8c86311 "Fix DNS resolve UB"; f2afe976c "p2p: close zone
  connections before stopping net servers"; dc73ab294 "fish ssl suffixes"; 3623399ea "p2p: idempotent stop signal")
  touch ONLY 4 dirs: contrib/epee/include/net, src/p2p, tests/unit_tests, utils/fish. ALL P2P-networking robustness +
  dev tooling + tests.
- Consensus-content scan of the FULL diff (grep reward|emission|money_in_use|get_block_reward|rct|bulletproof|
  key_image|check_tx_inputs|validate_miner|balance|commitment|already_generated|coinbase|sc_check|multiexp) = ZERO hits.
  No rctSigs/bulletproofs/blockchain-validation/crypto-ops/format_utils/hardfork/tx_pool-consensus file touched.
- A networking bug in these (DNS UAF, shutdown ordering) could affect connectivity/DoS, NOT value conservation
  (consensus validation runs regardless of transport). The file-list + keyword oracle is dispositive for "no consensus
  regression."

Invariant impact: none changed - M3 is a FORWARD/present-day check, not a re-derivation of an invariant. It confirms
the A1-A43 audit's pin is still consensus-current (no post-pin delta to re-audit). 

Hypotheses opened/closed: **H33/M3 CLOSED negative (A44)**; M3 -> CLOSED in attack-angles.md; H33 entry added to
hypotheses.md. BLOCKERS.md 2026-06-06c logged (NON-stalling): pin-advance decision (pin 7 commits behind, all
non-consensus; default KEEP). The fetch updated the local origin/master remote-tracking ref to 8e3e85fda (a future M3
re-run diffs from there); operational pin unchanged.

Delegation used: none (Opus ran the fetch + judged the 7-commit delta directly; too small to delegate).

QUEUE-EXHAUSTION MILESTONE: H33/M3 was the LAST queued item (1-10). The entire Phase-4 queue is now COMPLETE - the
AA19a-e empirical track (A35-A39) + the continuation static angles AA22/AA23/AA18/AA16 (A40-A43) + the M3 present-day
differential (A44), all clean negative, 0 refutations. The prioritized + continuation in-charter frontier is EXHAUSTED.

Next smallest action (next fire): the queue is EXHAUSTED; no auto-active hypothesis remains. Per STATE, the FURTHER
RESERVE angles (AA20 composition differential, AA24 checkpoint fast-path re-walk, AA25 ring-member DB lifecycle, AA26
error-code taxonomy, AA27 legacy-tx-type residual; M2 needs Track-B build) promote ON DEMAND. The next fire should
promote the strongest reserve angle - **AA20 (composition differential)** is the recommended next pick (cross-mechanism
composition not yet isolated as its own cycle) - OR, if the human has reviewed, take their steer. Do NOT manufacture
low-value work: if the reserve angles look thin on inspection, write a frontier-exhausted holding note + BLOCKERS entry
asking the human for new scope, rather than spinning. (M3 itself is re-runnable later as master accrues commits.)

Belief-state update: **36 shapes addressed (14 Phase-1 + H14-H33), 0 live bugs, 1 standing non-stalling blocker
(Track B build) + 1 new non-stalling decision (pin-advance, BLOCKERS 2026-06-06c), 6 NON-inflation hardening notes
(HN1-HN6) + 2 regression-watches (A33 alt-path, A40 relay-weight).** The full Phase-4 queue is complete and clean: the
load-bearing closes are independently computed (A35-A39), the continuation residuals closed (A40-A43), and the
present-day master is confirmed consensus-equivalent to the pin (A44). The in-charter frontier (prioritized + Phase-4
continuation) is EXHAUSTED clean negative. Next = promote a FURTHER RESERVE angle (AA20 recommended) or human steer.
Clean stopping point + milestone.

Belief-state line: H33/M3 CLOSED negative (A44, pin==master-7, all non-consensus); QUEUE EXHAUSTED (1-10 done,
A35-A44); 36 shapes, 0 bugs; next = FURTHER RESERVE (AA20) or human steer; pin-advance decision pending (non-stalling).

## Cycle 47 - 2026-06-06 - Model: Opus 4.8 (1M) - Target: H34/AA20 - spec-vs-code composition differential; FRONTIER-EXHAUSTION

First FURTHER-RESERVE promotion after queue-exhaustion (Cycle 46). Per the STATE next-fire instruction: promote the
strongest reserve angle (AA20, composition differential), FIRST confirming it is genuinely un-mined (not covered by
A31's arithmetic-composition work). Promoted H34.

Method: Opus grepped A19/A21/A28/A31 to test whether the composition seam (pseudoOut<->real-amount binding) is already
pinned. Finding: A19 explicitly pins the CLSAG commitment-to-zero ("ties input commitment-to-zero to balance"), A21 the
input-count binding, A28 the DB-sourced ring members - so the seam IS covered piecewise. Per the methodology (don't
manufacture low-value delegated work; a composition/completeness verdict is Opus-owned), ran AA20 as a LIGHTWEIGHT
Opus-only composition-completeness pass (no Sonnet sweeps): walk the MRL-0005 / Zero-to-Monero conservation theorem
clause-by-clause and map each to a pinned A-number.

RESULT (Opus judgment): **H34/AA20 CLOSED negative -> ledger A45. The conservation theorem's 7 clauses ALL map to
pinned A-numbers; no unmapped composition seam. Assurance consolidation, no fresh vector.**
- C1 RANGE = A13/A14/A38/A15/A5; C2 INPUT-AMOUNT (pseudoOut == real on-chain amount) = A19 (CLSAG commitment-to-zero) +
  A28 (DB-sourced) + A21 (count); C3 BALANCE = A6/A31/A35; C4 VALUE-ISOLATION (value in prime-order H) = A2/A5/A35;
  C5 NO-REPLAY = A6/A29/A30/A33; C6 INTEGRITY (parse==verified, no routing) = A1/A24/A25/A43/A16/A23/A37/A40/A41/A42;
  C7 EMISSION = A18/B1/B2/A42/A31.
- The one subtle seam (range proof is on OUTPUTS only, not pseudoOuts) is covered: pseudoOuts are bound by C2 to real
  outputs that were range-proven at THEIR creation (inductive base; every output ever created passed C1). So input
  amounts are inductively in-range.
- Theorem composes: C1..C4 => no body inflation; C5 => no replay; C6 => no routing-around; C7 => mint only via bounded
  coinbase. Every clause pinned.

Invariant impact: none changed - AA20 is a holistic ASSURANCE map confirming the piecewise A1-A44 results compose to the
spec theorem with no gap. It strengthens confidence in I1/I3/I5/I6/I7 jointly rather than moving any one.

Hypotheses opened/closed: **H34/AA20 CLOSED negative (A45)**; AA20 -> CLOSED in attack-angles.md; H34 entry added to
hypotheses.md.

FRONTIER-EXHAUSTION JUDGMENT (Opus): with AA20 closed, the in-charter inflation/double-spend frontier is EXHAUSTED clean
negative. The remaining FURTHER-RESERVE angles are all ASSURANCE RE-WALKS of pinned results, NOT fresh vectors: AA24
(fast-path/checkpoint = A8/A11/A20/A30), AA25 (ring-member DB lifecycle = A28/A33), AA26 (error-code taxonomy =
A26/A27/HN4), AA27 (legacy-tx routing = A16/A25); M2 (deser fuzzing) is Track-B-build-blocked. None is a clearly-fresh
un-mined inflation vector. Logged the scope decision to BLOCKERS.md 2026-06-06d (NON-stalling): options close /
commission-assurance-rewalks / retarget / periodic-M3; default = close + periodic M3.

Delegation used: none (composition/completeness verdict is Opus-owned; the inputs were already-pinned A-numbers).

Next smallest action (next fire): the in-charter frontier is EXHAUSTED and a human scope decision is pending (BLOCKERS
2026-06-06d) + a pin-advance decision (BLOCKERS 2026-06-06c). Per the holding discipline (cf. Cycle 36): FIRST check
whether the human has resolved either blocker / left a steer. IF resolved with a new in-charter angle or a
"commission assurance re-walks" choice: promote it as the next H## and run a normal cycle. IF still open: append a
single one-line holding note to LOG.md, bump the holding-tally, commit, and STOP (do NOT spin a full cycle on
assurance re-walks autonomously; do NOT re-run closed angles). The one productive autonomous option that is NOT a
re-tread is re-running M3 (master differential) - but only if master has advanced (cheap `git fetch` + count); if 0 new
commits, just holding-check.

Belief-state update: **37 shapes addressed (14 Phase-1 + H14-H34), 0 live bugs, 0 refutations, 6 NON-inflation
hardening notes (HN1-HN6) + 2 regression-watches (A33, A40); 2 OPEN non-stalling decisions (pin-advance 2026-06-06c,
scope 2026-06-06d).** MILESTONE: the in-charter inflation/double-spend frontier is EXHAUSTED clean negative across all
phases - per-mechanism (Phase 1), axiom layer (Phase 2), independent computation (Phase 4 empirical A35-A39),
continuation residuals (A40-A43), present-day master differential (A44), and the holistic composition map (A45) that
confirms the pieces compose to the MRL-0005 conservation theorem with no seam. The loop has no remaining unblocked
fresh in-charter hypothesis; it is correctly HOLDING for the human scope decision rather than spinning assurance
re-walks. This is the intended terminal state of the Phase-4 search, not a stall.

Belief-state line: H34/AA20 CLOSED negative (A45, composition map complete); FRONTIER EXHAUSTED (37 shapes, 0 bugs,
A1-A45); HOLDING for human scope (BLOCKERS 2026-06-06d) + pin-advance (2026-06-06c); next fire = holding-check or M3
re-run if master advanced.

## Holding-check 1 - 2026-06-06 - Model: Opus 4.8 (1M) - NOT a cycle
Frontier EXHAUSTED (37 shapes, 0 bugs, A1-A45); loop HOLDING per STATE. Both blockers OPEN (2026-06-06c pin-advance,
2026-06-06d scope), no human steer. M3 re-check: cheap `git fetch origin master` -> master unchanged at 8e3e85fda
(0 new commits since Cycle 46), so no M3-delta cycle. No autonomous work remains (remaining reserves are assurance
re-walks, gated on the human (b) choice). Bumped holding-tally to 1, committed, stopping. Next fire = same cheap
holding-check.

## Holding-check 2 - 2026-06-06 - Model: Opus 4.8 (1M) - NOT a cycle
Frontier EXHAUSTED (37 shapes, 0 bugs, A1-A45); HOLDING. Both blockers OPEN (2026-06-06c pin-advance, 2026-06-06d
scope), no human steer. M3 re-check: master unchanged at 8e3e85fda (0 new commits since Cycle 46). No autonomous work
remains. Holding-tally -> 2, committed, stopping. Next fire = same cheap holding-check.

## Holding-check 3 - 2026-06-06 - Model: Opus 4.8 (1M) - NOT a cycle
Frontier EXHAUSTED (37 shapes, 0 bugs, A1-A45); HOLDING. Both blockers OPEN (2026-06-06c, 2026-06-06d), no human
steer. M3 re-check: master unchanged at 8e3e85fda (0 new commits). No autonomous work. Holding-tally -> 3, committed,
stopping.

## Holding-check 4 - 2026-06-06 - Model: Opus 4.8 (1M) - NOT a cycle
Frontier EXHAUSTED (37 shapes, 0 bugs, A1-A45); HOLDING. Both blockers OPEN (2026-06-06c, 2026-06-06d), no human
steer. M3 re-check: master unchanged at 8e3e85fda (0 new commits). No autonomous work. Holding-tally -> 4, committed.

## Holding-check 5 - 2026-06-06 - Model: Opus 4.8 (1M) - NOT a cycle (one-time FINDINGS refresh)
Frontier EXHAUSTED (37 shapes, 0 bugs, A1-A45); HOLDING. Both blockers OPEN (2026-06-06c, 2026-06-06d), no human
steer. M3 re-check: master unchanged at 8e3e85fda (0 new commits). USEFUL one-time consolidation: the derived
deliverable FINDINGS.md was STALE (covered only Phase 1+2: 26 shapes, A1-A34, H1-H23, no Phase-4 content). Refreshed it
to the Phase-4 frontier-exhaustion milestone - updated banner/status/counts (26->37 shapes, A1-A34->A1-A45, cycles
1-36->1-47), added a new §8 (Phase 4: 8a empirical A35-A39, 8b continuation A40-A43, 8c present-day M3 A44, 8d
composition map A45, frontier-exhausted + 2 regression-watches), renumbered Conclusion to §9 with refreshed counts.
Pure persistence of already-established ledger results into the report doc - NOT a re-audit, NOT an assurance re-walk,
NOT a disclosure (internal doc; publish stays human-gated). FINDINGS is now reviewer-ready. Holding-tally -> 5,
committed. Next fire = pure holding-check (FINDINGS now current; nothing further to refresh).

## Setup (not a cycle) - 2026-06-06e - Model: Opus 4.8 (1M) - HUMAN STEER: resume on Phase 5 (Track B + assurance re-walks)
Human reviewed the exhausted frontier and chose to DEEPEN via Track B (build+run the real verifier on the Phase-4
fixtures), plus queue the leftover TRIAGE reserves. Actions (disk set so the loop boots into work):
- BLOCKERS 2026-06-06e: RESOLVED 2026-06-06d (scope=Track B deepen + assurance re-walks); 2026-06-06b updated (Track B
  build AUTHORIZED IN PRINCIPLE but still gated on cmake-install + a HUMAN-RUN build - the loop's "no compile/build"
  hard limit is re-asserted every fire, so B1 prep is loop-work, B2 build is human-run); 2026-06-06c (pin) left open/KEEP.
- STATE.md: MODE -> Phase 5; CURSOR -> ACTIVE H35 (Track B B1); QUEUE H35-H40 (Track B B1 / B2-gated / M2-gated /
  AA24-27 unblocked static); HOLDING-TALLY marked SUPERSEDED.
- hypotheses.md: H35 (Track B) full entry added (win=real-vs-Python disagreement; B1 write-only, B2 human-run).
- attack-angles.md: new Phase-5 section (Track B + M2 + AA24-27 promoted from reserve); TRIAGE summary rows flipped to QUEUED.
- experiments/trackB/ created (B1 output dir).
TRACK B CHARTER SPLIT (key non-obvious point for the loop): B1 (write the C++ driver linking the real verifiers +
adapt aa19*.json fixtures + BUILD-RUNBOOK) and cmake-CONFIGURE recon are UNBLOCKED; only the actual build+link+run is
the charter+toolchain blocker (human runs the runbook). The loop must NOT attempt the build, and must NOT self-block
the B1 write work; after B1 it flows to the UNBLOCKED AA24-27 re-walks while the build waits.
Next fire: boot capsule, STARTUP RECONCILE (CURSOR=ACTIVE H35), promote H35 (read its hypotheses.md entry), and START
Track B B1 - write experiments/trackB/ driver + fixture adapters + BUILD-RUNBOOK.md (write-only, no compile). Persist +
commit; when B1 done, log "B1 READY - human run the runbook" and advance to H37/AA24.
Belief-state line: loop RESUMED on Phase 5 (Track B faithful-binary confirmation + AA24-27 assurance, human steer);
static frontier stays exhausted clean (37 shapes, A1-A45); live thread = H35 Track B B1 (write-only prep), build human-gated.

## Setup (not a cycle) - 2026-06-06 - Model: Opus 4.8 (1M) - HUMAN STEER: cmake installed + Phase 6 promoted (v2-triage)
Human-directed setup between fires (commit 44abd79). Two actions:
- **cmake 4.3.3 installed** (Homebrew) -> BLOCKERS 2026-06-06b cmake-install condition SATISFIED; the Track B BUILD (B2)
  stays human-run (loop "no compile/build" hard limit). cmake-4.x caveat recorded (if configure errors on
  cmake_minimum_required<3.5, pass -DCMAKE_POLICY_VERSION_MINIMUM=3.5 or `brew install cmake@3`).
- **Phase 6 promoted from TRIAGE-new-angles-v2.md**: the DB/persistence layer is the one load-bearing surface A1-A45
  only ASSUMED (A28 trusts DB pairs at verify time, never that the DB faithfully stores/commits/returns). Promoted 6
  items -> H41-H45: H41 = DB-faithfulness cluster (AA28 atomicity + AA38 codec + AA35 dup-tx), H42 = AA29 worker-failure-
  aggregation, H43 = M4 conservation-model self-check, H44 = M6 blind red-team, H45 = M7 periodic-M3. These are FRESH
  vectors and run AHEAD of the Phase-5 AA24-27 assurance re-walks (dropped to last). AA32 folded into AA25; AA33/34/36
  deferred cheap-assurance; AA30/31 dropped; M5/M8 housekeeping; AA37/R2-R5 out of charter. STATE MODE -> Phase 6,
  CURSOR -> H41. Full reasoning in attack-angles.md "PHASE 6" + TRIAGE-new-angles-v2.md decisions.

## Cycle 48 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H41 / AA28+AA38+AA35 - DB-faithfulness cluster (Phase 6 lead, FRESH)
First Phase-6 cycle. Promoted H41 (fresh, no prior entry) from the attack-angles PHASE 6 section. Target: the LMDB
persistence layer - the surface A1-A45 only ASSUMED (A28 trusts DB-sourced (pubkey,commitment) pairs at VERIFY time;
nothing audited that the DB faithfully STORES/COMMITS/RETURNS the validated objects). Three write-side inflation shapes
in one cycle: AA28 commit-atomicity, AA35 dup-tx double-index, AA38 stored-object codec faithfulness.
DELEGATION: 3 Sonnet sweeps with coverage-proof + verbatim-anchor discipline; the load-bearing AA28 atomicity question
double-covered (constructive txn-scoping trace + adversarial "find the non-atomic seam"); 3rd sweep = AA35 dup-tx + AA38
stored-hash. All tagged Sonnet-recon (evidence, not verdicts).
OPUS VERDICT: CLEAN NEGATIVE, no inflation (ledger A46).
- AA28: block commit is ONE LMDB write txn (batch mode default; `batch_start` :3870 -> single `batch_stop` commit :3947);
  EVERY side-effect (block/tx/outputs/spent-KIs AND `bi_coins`=already_generated_coins :821/839, + hf_version) is in the
  SAME txn; mid-block throw -> no local commit -> whole-txn abort (mdb_txn_safe dtor :407 / batch_abort :3975; LMDB
  copy-on-write metapage = all-or-nothing). Supply counter cannot commit without its outputs/KIs or vice versa. -> B6.
- AA35: no in-mem txid dedup set (tx_exists loop :4133-4144 catches only ALREADY-committed txids; check_for_double_spend
  commented out :4227); a within-block duplicate is blocked by 3 independent DB-layer throws that each abort the atomic
  txn - TX_EXISTS :912, KEY_IMAGE_EXISTS :1268, MDB_KEYEXIST on tx_outputs :1139. miner_tx collision also TX_EXISTS. -> B5.
- AA38: blocks + miner_tx stored RE-SERIALIZED (block_to_blob :812 / tx_to_blob `blockchain_db.cpp`:276), normal txs
  original wire bytes (:947-953); read-back TRUSTED (no re-hash). SAFE because it reduces to the canonical-strict +
  injective parse->serialize bijection A24/A37; migrate_1_2 memcmp "Pruned tx is not a prefix of the raw tx" :5289 is
  in-code corroboration.
RESULTS: resolved invariant-map seed cells B5 + B6 (now confirmed A46); extended A28 read-side -> write-side. Residuals
(none inflation): AA38 leans on the GENERAL parse->serialize bijection (A37=sample; mitigated by A24 reject-at-parse +
live memcmp guard); **HN7** new non-inflation note = in-RAM HardFork state skew if a `batch_stop` commit throws and the
exception is swallowed (`blockchain.cpp`:4682) - fault-induced, hf-independent invariants + checkpoint-pinned boundaries
-> not remotely-reachable, regression-watch; MDB_MAPASYNC torn-write = loss not mint, out of charter. Not-re-read:
alt-chain add_block dup path (covered transitively by A33's full-gauntlet re-validation).
Persisted: ledger A46; hypotheses.md H41 (closed); invariant-map B5/B6 confirmed + I3 write-side note; attack-angles
AA28/AA38/AA35 -> CLOSED. CURSOR advanced -> H42/AA29.
Belief-state line: Phase 6 underway; DB-faithfulness cluster CLOSED clean (38 shapes now, A1-A46, 0 bugs); the
persistence layer is byte-faithful + atomically-committed and its safety composes onto A24/A37. Live thread = H42/AA29
(worker-failure-aggregation across parallel tx-validation). Track B B2 build still human-gated (cmake now installed).

## Cycle 49 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H42 / AA29 - worker-failure aggregation (Phase 6, FRESH)
Promoted H42 (fresh, no prior entry) from the attack-angles AA29 section. Target: the parallelized per-tx/per-proof
consensus verification (range proof, CLSAG/MLSAG, v1 ring sigs run across `tools::threadpool`). Inflation shape: a
worker's silent failure - default-accept result slot, swallowed exception, early-exit, slot-skipping reduction - lets
a bad proof ride into an accepted block. Classic fail-open bug-magnet below the broad A26/A30 non-determinism pass.
DELEGATION: 2 differently-framed Sonnet sweeps double-covering the load-bearing enumeration (every parallel-verify
site's FAIL-DIRECTION): (1) a fail-direction grid over ALL consensus parallel sites with grep-reconciled coverage
proof; (2) adversarial threadpool-internals "find the fail-open path". Both converged. Sonnet-recon tagged.
OPUS VERDICT: CLEAN NEGATIVE, FAIL-CLOSED everywhere (ledger A47).
- INIT VALUE (the load-bearing fact): every results container defaults to `false` - `verRct` `deque<bool>(n,false)`
  (`rctSigs.cpp`:1299), `verRctSemanticsSimple` `resize(max_non_bp_proofs)` (:1394), `verRctNonSemanticsSimple`
  `resize(rv.mixRing.size())` (:1510). Unwritten slot = failed proof.
- REDUCTION: strict AND - `if (!waiter.wait()) return false;` then `for(...) if(!results[i]) return false;` (all 3).
- THREADPOOL EXCEPTIONS fail-closed two ways: worker path `set_error()` -> `wait()` false (`threadpool.cpp`:169-170/
  131-137); inline-exec path `submit()` runs `f()` with no try/catch (:88-96) -> throw propagates to the function-level
  `try/catch` (`rctSigs.cpp`:1345/1465) -> return false. Legacy v1 ring sigs: `atomic_flag fail_occurred` +
  `return !test_and_set()` (`tx_verification_utils.cpp`:211-225).
- ADVERSARIAL FINDING (resolved): `output_scan_worker` (`blockchain.cpp`:4736-4750) SWALLOWS its own `catch(...)` so
  the waiter sees no error -> but fail-closed anyway: empty scan-cache forces the `check_tx_input` per-element
  `m_db->get_output_key` fallback, which succeeds (transient -> correct) or throws -> REJECT; skips a cache only.
- COVERAGE: 6 parallel sites enumerated; every threadpool/.submit(/waiter grep hit classified in-grid or out-of-scope
  (DNS/wallet), none unclassified.
RESULTS: strengthens invariant-map I1/I5/I6 (parallel aggregation around the sound per-proof verifiers is fail-closed;
added a Notes bullet). Residuals (none inflation): result is CONDITIONAL on per-proof verifier boolean-correctness
(separately closed A19/A29 CLSAG, A13/A14/A34/A38 range/BP+); non-std throw -> threadpool deadlock (DoS not fail-open,
no trigger path - all throws are std::runtime_error). No new HN.
Persisted: ledger A47; hypotheses.md H42 (closed); invariant-map Notes bullet; attack-angles AA29 -> CLOSED. CURSOR
advanced -> H43/M4.
Belief-state line: Phase 6 underway; 39 shapes now (A1-A47), 0 bugs. The DB-faithfulness cluster (A46) + the parallel-
verify fail-closed result (A47) close the two write-side/execution-side surfaces the prior crypto-focused frontier had
only assumed. Live thread = H43/M4 (small-model conservation checker - a pure-Python negative-control that mutates each
load-bearing assumption and requires a counterexample; audit self-check, unblocked). Track B B2 human-gated (cmake installed).

## Cycle 50 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H43 / M4 - small-model conservation checker (Phase 6, audit SELF-CHECK)
Promoted H43/M4 (mode, fresh). NOT a fresh-vector hunt - a NEGATIVE CONTROL on the audit: a "load-bearing" claim is
only meaningful if removing the check lets money be created. Built a pure-Python finite model (Opus-authored, NOT
delegated - the abstraction + check->A-number map + per-attack construction are crypto-modelling judgment).
MODEL: RingCT conservation over the group `Z_L x Z_8` (prime-order coord + order-8 torsion; `l*g==O` iff torsion==0,
reproducing the I2 subgroup test; value lives only in the H-coefficient so torsion is value-free per A2/A5/A34).
net_inflation accumulator (`Σout-Σin-base_reward`) with a ground-truth `consumed_oids` set so a double-spent output's
value counts once. 8 attacks, each violating exactly ONE consensus check, run full-set vs that-check-dropped.
RESULT (PASS, exit 0): all 8 modelled checks NECESSARY (drop -> inflation counterexample) AND full set admits ZERO
inflation across all 8: balance+50 [I6], range +L [I5, modular-wrap], ki_subgroup double-spend+100 [I2, KI+T torsion],
ki_unique +100 [I1], input_real +900 [I3, fabricated input], coinbase +5000 [B1/B2], canonical +500 [I8, stored!=
validated], atomic_commit +100 [B6, non-atomic apply skips spent-KI record]. Validates A6/A7/A13/A14/A18/A19/A24/A28/
A30/A31/A34/A37/A46.
THE CONTROL BIT (methodological finding): the FIRST conservation metric counted input value by live output-lookup, so
it MISSED double-spend inflation (ki_subgroup/ki_unique/atomic_commit falsely showed non-necessary, net 0). Fixed with
the ground-truth `consumed_oids` set -> all 8 then NECESSARY. The negative control caught a flaw in ITSELF before
certifying - exactly what a control should do; logged so the assurance value isn't overstated.
RESIDUAL: the model is an ABSTRACTION - proves the modelled invariant SET is necessary+sufficient FOR THE MODEL, not
that Monero's code implements each invariant correctly (that is A1-A47 + Track B). Complements Track B (real binary on
real fixtures), does not replace it. Not modelled: HF-routing (A32), fee/overflow detail (A31/B3), reorg (A33).
DELEGATION: none this cycle (a self-check on the audit's own claims is Opus-owned per methodology).
Persisted: ledger A48; hypotheses.md H43 (closed PASS); attack-angles M4 -> CLOSED; experiments/M4-conservation-model/
conservation_model.py + fixtures/M4-conservation-model.json. CURSOR advanced -> H44/M6.
Belief-state line: Phase 6 nearly done - H41 (DB write-side A46), H42/AA29 (parallel-verify A47), H43/M4 (conservation
negative-control A48) all closed. 39 inflation shapes + 1 audit-self-check, A1-A48, 0 bugs. The audit's load-bearing
assumption set is now CONFIRMED internally coherent (each necessary, jointly sufficient in-model). Live thread = H44/M6
(fresh-model blind red-team: a DELEGATED clean-context subagent gets ONLY DISCLOSURE.md + pin + charter, lists top-20
inflation angles, then Opus diffs vs A1-A48 to surface anti-anchored misses). Track B B2 human-gated (cmake installed).

## Cycle 51 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H44 / M6 - blind red-team (Phase 6, ANTI-ANCHOR self-check)
Promoted H44/M6 (mode). Anti-anchor check: the whole audit is one reasoning lineage, so spawn INDEPENDENT clean-context
red-teamers to enumerate inflation angles from scratch and diff against the ledger to catch a shared blind spot.
SAFETY/DESIGN: verified DISCLOSURE.md is a pure responsible-disclosure POLICY doc (no findings) so it is safe to hand a
red-teamer without anchoring. DELEGATION: 2 blind Sonnet red-teamers, deliberately STARVED (charter + pin + DISCLOSURE
only; explicitly forbidden from reading FINDINGS/STATE/LOG/audit/ideas/experiments/fixtures/TRIAGE). Different vantages:
(A) crypto/proof-system, (B) consensus/accounting. ~34 angles total. Sonnet-recon tagged (candidate ideas, not verdicts).
OPUS NOVELTY-DIFF VERDICT (the judgment, Opus-owned): ZERO genuinely novel inflation angles (ledger A49).
- Crypto vantage (16): all map to A2/A5/A34/A35 (torsion-on-outPk.mask/pseudoOuts in balance - their top-rated angles
  are the project's MOST-audited surface), A24 (ge_frombytes non-canonical), A13 (BPP FS transcript), A14/A19/A29/A31
  (scalar canonicality / batch multiexp / domain sep / fee commitment), A16/A28 (ring-member/MLSAG/Borromean torsion;
  Borromean not tip-reachable). TWO red-teamer ERRORS (documented in A49 so not re-raised): "CLSAG D subgroup gap" (#1)
  and "INV_EIGHT round-trip leaves torsion" (#4) - both FALSE: scalarmult8 IS cofactor-clearing (8·T=O), 8·INV_EIGHT≡1
  mod l so the store/verify round-trip is identity; covered by A34.
- Consensus vantage (18): all map to HN2/A33 (alt-chain already_generated_coins), HN1/A18/A31 (fee_summary overflow),
  HN6/A30 (kept_by_block + verID cache), A8/A11/A20 (fast_check checkpoint), A46 (dup-txid-in-block - the red-team
  INDEPENDENTLY re-derived the Cycle-48 result: tx_exists + DB-layer KEY_IMAGE_EXISTS backstop), A16/A20/A41/A43
  (pruned-tx, tx_extra weight, legacy routing), I3 (unlock-time).
ACTIONABLE RESIDUAL: consensus #5 maps to invariant-map B4 (legacy/cleartext v1 input-amount summation), still a `?`
seed - the ONE remaining unclosed cell. NOT a live vector (checkpoint-gated historical, A16, not HF15+-tip-reachable),
but queued as RESERVE H46 (B4-CLOSE) for a low-yield assurance trace. Also crypto #5 (sig.I==txin.k_image) covered by
A19/A29/I2, a 1-line confirm would retire it. Anti-anchor scope this cycle = 2 vantages (crypto, consensus); a P2P/
serialization or economic vantage was not exercised.
Persisted: ledger A49; hypotheses.md H44 (closed); invariant-map B4 annotated (last open seed); attack-angles M6 ->
CLOSED; STATE queue + new reserve H46 (B4-CLOSE). CURSOR advanced -> H45/M7.
Belief-state line: Phase 6 essentially complete - H41 (A46 DB write-side), H42/AA29 (A47 parallel-verify), H43/M4 (A48
conservation control), H44/M6 (A49 blind red-team) all closed clean. 39 inflation shapes + 2 audit-self-checks (M4
necessity/sufficiency, M6 anti-anchor), A1-A49, 0 bugs. An independent fresh-eyes enumeration found nothing the audit
had missed; the only unclosed invariant cell is B4 (non-tip-reachable legacy cleartext input, queued). Live thread =
H45/M7 (periodic master-differential watcher - the steady-state present-day bug finder). Track B B2 human-gated (cmake
installed). Phase 6 leaves only M7 (ongoing mode) + the H46 B4-close reserve + the human-gated Track B build.

## Cycle 52 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H45/M7 (watch tick) + H46/B4-close - Phase 6 completion
Two items this fire: M7 (a ~30s no-op watch tick) + H46/B4-close (the real judged cycle, making productive use of the fire).
M7 (periodic master-differential watcher, ESTABLISHED): benign `git -C monero fetch origin master` (git-remote read, NOT
Monero P2P - same authorization as M3/A44). Result: master tip == 8e3e85fda0ee, 0 new commits since the last-known tip
(A44/Cycle 46). NO consensus delta -> no differential cycle. Pin 101e60713 stays consensus-equivalent (A44). M7 re-runs
on demand as master advances.
H46/B4-CLOSE (the last open invariant-map seed cell, surfaced by M6/A49). DELEGATION: 1 Sonnet completeness sweep (grid +
coverage-proof + verbatim anchors over every tx.version branch in the cleartext-input path). Sonnet-recon tagged.
OPUS VERDICT: CLEAN NEGATIVE (ledger A50). (1) v1 plaintext balance is v1-gated + strict: `check_tx_semantic`
(cryptonote_core.cpp:877-890) `if (tx.version==1) { ... if (amount_in <= amount_out) return false; }` (inputs must exceed
outputs; v2 skips this, RingCT commitment balance governs). (2) BOTH input & output sums overflow-guarded before the
version branch: `check_inputs_overflow`/`check_outs_overflow` (cryptonote_format_utils.cpp:877-899) wrapping-add guard
`if (money > amount + money) return false`. (3) no cleartext bypass of RingCT: for v2 the plaintext branch is never
reached, so a nonzero txin_to_key.amount is never summed-vs-outputs; RingCT balance is commitment-space only. (4) NOT
tip-reachable: `check_tx_inputs` (blockchain.cpp:3444) min_tx_version=2 at hf>=6 (HF_VERSION_ENFORCE_RCT), tip HF16 -> a
new v1 tx rejected; v1 only via n_unmixable (vanished legacy pre-RCT outputs).
RESIDUAL HN8 (non-inflation, data-hygiene): unlike outputs (v2 output amount forced to 0), a v2 INPUT's cleartext
txin_to_key.amount is NOT zero-enforced; but it is never compared in any value-gating way (fee = rct txnFee, not cleartext
input sum) -> dead-weight field, zero inflation effect. Not exhaustively traced: every get_inputs_money_amount caller for
a v2 tx (block-template confirmed v1-gated; ver_non_input_consensus + tx_pool-fee not value-gating).
MILESTONE: B4 was the LAST `?` seed cell -> ALL invariant-map cells I1-I8 + B1-B6 are now CONFIRMED. Phase 6 COMPLETE.
Persisted: ledger A50; hypotheses.md H45 (established) + H46 (closed); invariant-map B4 -> confirmed (no seeds remain);
attack-angles M7 -> ESTABLISHED; STATE MODE -> Phase 6 COMPLETE, CURSOR -> H35/B1.
Belief-state line: Phase 6 COMPLETE - H41-H46 all closed (A46-A50). 40 inflation shapes + 2 audit-self-checks, A1-A50,
0 bugs, and EVERY invariant-map cell (I1-I8, B1-B6) now confirmed (no seeds). The audit surface is exhausted clean across
crypto, DB/persistence, parallel-execution, conservation-necessity, anti-anchor red-team, and the legacy cleartext path.
Live thread = H35/B1 (Track B prep, write-only, UNBLOCKED - produce the turnkey C++ driver + BUILD-RUNBOOK for the
human-gated real-verifier build; the highest-value remaining item). Then H35b/B2 + M2 are human-gated; AA24-27 (H37-H40)
are LOW-yield assurance LAST; M7 re-runs as master advances. Net: the loop has essentially completed the in-charter
static + empirical audit; the decisive remaining step is the human-run Track B faithful-binary confirmation.

## Cycle 53 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H35 / Track B B1 - write the faithful real-verifier driver + runbook
B1 = write-only prep for the human-gated Track B build (charter forbids compiling; the loop writes, the human builds).
DELEGATION: 3 precision Sonnet recon sweeps (Sonnet-tagged): (1) summarize the 5 aa19*.json fixtures - adversarial
construction + predicted verdict + pinned bytes; (2) real verifier signatures (verRctSemanticsSimple /
verRctNonSemanticsSimple / bulletproof_plus_VERIFY / verRctCLSAGSimple) + rctSig/clsag struct layout + the
tests/unit_tests/ringct.cpp "build-valid -> tamper-one-field -> assert-reject" idiom to mirror; (3) the build/link recipe
(ringct/ringct_basic CMake targets + transitive deps; unit_tests links the full stack; macOS-arm64 brew+submodule+cmake
sequence; top-level cmake_minimum_required(VERSION 3.10) -> needs -DCMAKE_POLICY_VERSION_MINIMUM=3.5 on cmake 4.x).
OPUS AUTHORED (the driver design + per-fixture tamper mapping are judgment, not delegated):
- experiments/trackB/trackb_driver.cpp - gtest file mirroring ringct.cpp: make_valid_bpp_sig() builds a real BP+ simple
  sig via genRctSimple; then one TEST per fixture applies ONE adversarial mutation and asserts the REAL verifier's verdict
  matches the Python prediction: aa19a (uncancelled torsion on pseudoOut -> verRctSemanticsSimple REJECT; cancelled
  torsion on pseudoOut+outPk -> ACCEPT value-identical), aa19b (CLSAG s_0+=l -> verRctNonSemanticsSimple REJECT via
  sc_check), aa19d (valid BP+ batch ACCEPT; one-invalid batch REJECT via bulletproof_plus_VERIFY), aa19e (non-canonical
  y=p point -> checkKey REJECT). aa19c (serialization injectivity) left to A24 unit tests per a documented note. The
  order-8 torsion constant is runtime self-checked (8T==I, lT!=I).
- experiments/trackB/BUILD-RUNBOOK.md - exact macOS-arm64 steps (brew bundle; submodule init; copy driver into
  tests/unit_tests/ + 1 CMakeLists line; cmake -D BUILD_TESTS=ON -D CMAKE_POLICY_VERSION_MINIMUM=3.5 ..; make unit_tests;
  run --gtest_filter='trackb.*') + the expected-verdict table + cmake-4.x caveat + B1->B2 fix-up notes (bp_version,
  includes, torsion constant) since write-only prep may need minor compile-time touch-ups.
NOTE: experiments/ is gitignored (local-only per DISCLOSURE policy); the driver+runbook live on disk for the human, the
durable record is here + STATE + BLOCKERS.
>> TRACK B B1 READY - HUMAN: run experiments/trackB/BUILD-RUNBOOK.md; paste back the 6 trackb.* verdicts; a follow-up
cycle pins them (ledger A51+; A46-A50 were consumed by Phase 6). <<
Persisted: STATE (CURSOR -> H37/AA24, H35 marked B1-done), BLOCKERS 2026-06-06b (-> AWAITING HUMAN BUILD), attack-angles
Track B line, hypotheses H35 (B1 ready). CURSOR advanced -> H37/AA24 (the only remaining UNBLOCKED non-gated work;
H35b/B2 + H36/M2 are build-gated).
Belief-state line: in-charter static + empirical audit COMPLETE (A1-A50, 0 bugs, all invariant cells confirmed); Track B
B1 (faithful real-verifier driver + runbook) now WRITTEN and ready for the human build - the decisive remaining step.
Live thread = H37/AA24 (first low-yield assurance re-walk) while the build waits. Remaining loop work is now only the
low-yield AA24-27 assurance re-walks + M7 watch ticks; the high-value next action is HUMAN-run (Track B build).

## Cycle 54 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H37 / AA24 - checkpoint/compiled-hash fast-path suppression (assurance re-walk)
Phase-5 ASSURANCE re-walk of A8/A11/A20/A30 (expected: no fresh vector; the M6 red-team A49 consensus-#4 already mapped
this angle to those A-numbers). Question: can any fast_check / PER_BLOCK_CHECKPOINT consensus suppression fire for an
attacker-controlled NOVEL tip block?
DELEGATION: 1 Sonnet completeness sweep (grid + coverage proof + verbatim anchors over every fast_check use and every
PER_BLOCK_CHECKPOINT region). Sonnet-tagged.
OPUS VERDICT: CLOSED negative, no fresh vector (ledger A51).
- The 3 consensus suppressions - S1 PoW skip (blockchain.cpp:4007), S2 ver_non_input_consensus skip (:4056), S3 per-tx
  check_tx_inputs skip (:4240) - ALL share one gate: `fast_check=true` (set :3999) which requires the incoming block hash
  to match a COMPILED blocks.dat hash-of-hashes entry (:3993, SHA-256-validated). A novel attacker block has a novel hash
  -> no match -> fast_check=false -> full PoW + ver_non_input_consensus + check_tx_inputs run. ATTACKER-UNREACHABLE.
- UNCONDITIONAL even in fast zone: validate_miner_transaction coinbase cap (:4278), prevalidate_miner_transaction (:4047),
  DB KEY_IMAGE_EXISTS double-spend dedup (:4316).
- S4 (3-arg check_tx_inputs pool overload, height-only gate :3037) = MEMPOOL-ADMISSION path (kept_by_block), not
  block-acceptance; an invalid tx so admitted is caught when it rides a novel block (S3 full check, null verID cache,
  startup pool flush :5527). S5 (prepare_handle_incoming_blocks early return :4940) = perf scan-table assist, not a
  consensus suppression.
- COVERAGE: grep fast_check=5 (all in grid S1/S2/S3), PER_BLOCK_CHECKPOINT=7 (all accounted); full validation-loop ranges
  read end-to-end.
Persisted: ledger A51; attack-angles AA24 -> CLOSED; invariant-map Notes bullet (fast-path checkpoint-gated, backs
I1/I7/B1/B2); hypotheses H37 (closed); STATE CURSOR -> H38/AA25. Regression-watch carried (A20/A33: safe only while the
compiled hash-of-hashes is trusted + the tip full-validates).
Belief-state line: in-charter audit stays clean (A1-A51, 0 bugs, all invariant cells confirmed). AA24 assurance re-walk
adds the fast-path suppression grid as belt-and-suspenders - every suppression is compiled-hash-gated, coinbase cap +
KI-dedup never suppressed. Live thread = H38/AA25 (DB-sourced ring-member integrity across prune/reorg/pop, re-walk of
A28/A33) - next low-yield assurance. Track B B1 written & AWAITING HUMAN BUILD (the decisive remaining step, A52+).

## Cycle 55 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H38 / AA25 - DB ring-member integrity across prune/reorg/pop (assurance re-walk)
Phase-5 assurance re-walk of A28/A33 (folds in AA32 output-index lifecycle + AA30 txpool-restart). Inflation question:
can a pop/reorg/prune leave the output index so a ring member resolves to a WRONG output (fabricated input value), or
desync spent-KI vs outputs (double-spend)?
DELEGATION: 2 differently-framed Sonnet sweeps (DOUBLE-COVER, since add/remove symmetry is a load-bearing enumeration):
(1) constructive "every add mdb_cursor_put -> its exact inverse remove + order" grid; (2) adversarial "find a stale-output/
desync path". Both converged. Sonnet-tagged.
OPUS VERDICT: CLEAN NEGATIVE (ledger A52). The decisive structural fact: ring resolution is by EXACT (amount,
amount_index) dupsort key (`get_output_key` MDB_GET_BOTH, db_lmdb.cpp:3445); amount_index is MDB_APPENDDUP-monotonic
and NEVER renumbered. So a pop/reorg/prune desync can only ever yield a MISSING index -> OUTPUT_DNE -> verify REJECT
(fail-closed); a wrong-value inflation would need wrong DATA at a VALID index, which no path produces (missing-not-wrong).
Supporting: 12 add cursor_put ops each have an exact inverse remove (both sweeps enumerated the same 12 = coverage proof);
pop runs under ONE block_wtxn LMDB txn (atomic, ties A46); pop order = reverse (LIFO, and order-independent anyway given
exact-key removal); prune (`prune_worker`/`--prune-blockchain`) deletes ONLY txs_prunable witness data, never the output-
resolution tables; bulk get_output_key allow_partial truncation caught by the size-mismatch check (blockchain.cpp:172).
RESIDUALS (none inflation): HN9 = remove_spent_key silently no-ops on MDB_NOTFOUND (db_lmdb.cpp:1286) -> could leave a KI
spent after an incomplete pop = blocks a spend (DEFLATIONARY/safe), never enables double-spend (add precedes remove, throws
on dup). No read-back assert on remove_output -> moot (exact-key + add output_id collision self-corrects; needs pre-existing
corruption). prune_outputs amount_index reuse = OFFLINE prune-known-spent-data utility (skips amount==0 + decomposed; stale
tx_outputs feeds pop + wallet/RPC decoy selection, NOT consensus ring resolution) -> out of charter.
Persisted: ledger A52 (+HN9); attack-angles AA25 -> CLOSED (folds AA32+AA30); invariant-map Notes bullet (I3/A28 extended
across reorg/prune lifecycle); hypotheses H38 (closed); STATE CURSOR -> H39/AA26. Regression-watch: safe while resolution
stays exact-key + pop stays single-txn.
Belief-state line: in-charter audit stays clean (A1-A52, 0 bugs, all invariant cells confirmed). AA25 closes the DB
output/ring-member lifecycle - the last genuinely-substantive surface among the assurance re-walks - via the exact-key
"missing-not-wrong" property. Live thread = H39/AA26 (consensus-critical error-code taxonomy / fail-open channels, re-walk
of A26/A27/HN4), then H40/AA27 (legacy-tx-type residual) - both LOW yield. Track B B1 written & AWAITING HUMAN BUILD
(the decisive remaining step, A53+).

## Cycle 56 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H39 / AA26 - consensus error-code taxonomy / fail-open channels (assurance re-walk)
Phase-5 assurance re-walk of A26/A27/HN4/A30. Inflation question: any FAIL-OPEN error channel - a consensus check whose
error/exception/missing-data nets to ACCEPT instead of REJECT?
DELEGATION: 1 Sonnet completeness sweep (grid of ~21 accept-path validators/catch sites + coverage proof + anchors).
Sonnet-tagged.
OPUS VERDICT: CLOSED negative, no fail-open channel (ledger A53). Every accept-path error nets to REJECT:
- check_tx_inputs (blockchain.cpp:3329-3563): 13 return-false error sites, 2 return-true both non-error (verID-cache-hit
  needs prior verify; normal success), ZERO catch blocks -> exceptions propagate to add_new_block outer catch (:4551) ->
  reject. handle_block_to_main_chain: exactly 2 catches (grep -c=2, both gridded) -> reject. scan_outputkeys: 6 catches
  (incl OUTPUT_DNE/TX_DNE) ALL -> return false. check_tx_semantic/check_tx_outputs/validate_miner_transaction all
  error->false. core::handle_incoming_block/tx CATCH_ENTRY_L0(...,false).
- The 3 return-true ACCEPT rows are non-attacker-reachable and reduce to pinned results: (1) check_tx_inputs 5-arg :3043
  PER_BLOCK_CHECKPOINT+kept_by_block = MEMPOOL-resubmission overload not block-acceptance (block-add calls 3-arg, no
  bypass) = A51/A30/HN6; (2) ver_non_input_consensus NIC-cache :477 = P2P sets nic=0, only set post-verify = A30; (3)
  output_scan_worker swallow :4742 = recovers via DB re-fetch -> OUTPUT_DNE -> reject = A47.
- HN4 re-confirmed: have_tx_keyimg_as_spent DB error propagates (no catch) -> add_new_block catch -> reject (fail-closed,
  local-corruption-bounded). CHECKED_GET_SPECIFIC_VARIANT true-on-wrong-type is conservative (flags spent=reject).
Persisted: ledger A53; attack-angles AA26 -> CLOSED; invariant-map Notes bullet (no fail-open channel, backs I1/I7);
hypotheses H39 (closed); STATE CURSOR -> H40/AA27.
Belief-state line: in-charter audit stays clean (A1-A53, 0 bugs, all invariant cells confirmed). AA26 adds the explicit
error-channel grid as belt-and-suspenders - every accept-path error fails closed. Live thread = H40/AA27 (legacy-tx-type
residual at HF16 / version-routing exception paths, re-walk of A16/A25) - the LAST assurance re-walk; after it the
autonomous queue holds only M7 watch ticks + the human-gated Track B build. Track B B1 written & AWAITING HUMAN BUILD
(the decisive remaining step, A54+).

## Cycle 57 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H40 / AA27 - legacy-tx-type / version-routing residual at HF16 (LAST assurance re-walk)
Phase-5 assurance re-walk of A16/A20/A25/A50. Inflation question: any version/type routing exception admitting a WEAKER
legacy construction at the HF16 tip?
DELEGATION: 1 Sonnet completeness sweep (full version/type routing grid + coverage proof: every tx.version comparison +
every rv.type branch in check_tx_inputs/check_tx_outputs/verRct*/ver_input_proofs_rings). Sonnet-tagged.
OPUS VERDICT: CLOSED negative (ledger A54). The HF16 whitelist admits EXACTLY ONE new-tx construction = v2 +
RCTTypeBulletproofPlus (the strongest); every weaker/legacy type rejected by a check_tx_outputs hf-gate: Null/Full/Simple
(borromean gate :3106 + CLSAG-only gate :3155), Bulletproof (BP gate :3131), Bulletproof2 (CLSAG-only), CLSAG (v16
forbid-BP gate :3192, is_rct_bulletproof(CLSAG)=true), v>=3 (max_tx_version). Unknown future types hard-abort (VER_ASSERT,
fail-safe). 2 exception paths, neither a vector: (1) 2 hash-pinned historical MLSAG txids (:3159-3174) - a new tx can't
match a fixed hash, and these still run full check_tx_inputs+ring+balance+range; (2) n_unmixable v1 path (:3444) = B4/A50,
still cleartext amount_in>amount_out + overflow (money>amount+money is the correct unsigned-overflow test) + Schnorr rings
+ DB-denomination lookup. Confirms A16/A20/A25/A50 + I7; cross-confirmed M6/A49.
>> MILESTONE: all 4 AA24-27 assurance re-walks (A51-A54) CLOSED clean. THE AUTONOMOUS IN-CHARTER QUEUE IS COMPLETE. <<
Persisted: ledger A54; attack-angles AA27 -> CLOSED; invariant-map Notes bullet (version-routing tight at HF16, backs I7,
+ "all AA24-27 closed"); hypotheses H40 (closed); STATE CURSOR -> HOLDING (nothing unblocked remains; M7-watch-only +
human-gated Track B).
Belief-state line: in-charter STATIC + EMPIRICAL audit COMPLETE and clean - A1-A54, 0 bugs, ALL invariant cells (I1-I8,
B1-B6) confirmed, frontier exhausted across crypto / DB-persistence / parallel-execution / conservation-necessity /
anti-anchor-redteam / legacy-cleartext / fast-path / DB-lifecycle / error-channels / version-routing. The loop has done
everything it can autonomously in-charter. CURSOR = HOLDING: next fires do a cheap M7 watch tick (git fetch + diff; full
cycle ONLY if master advances past 8e3e85fda with consensus-touching commits) else log a one-line holding-check and STOP.
The decisive remaining step is HUMAN-run: Track B build (experiments/trackB/BUILD-RUNBOOK.md) -> faithful-binary
confirmation of A35-A39 (would pin A55+). Do NOT spin full cycles; do NOT re-audit closed angles.

## Holding-check 6 - 2026-06-07 - Model: Opus 4.8 (1M) - NOT a cycle (M7 watch tick)
CURSOR = HOLDING (autonomous in-charter queue complete since Cycle 57). Per the HOLDING instruction, did the cheap M7
watch tick only: benign `git -C monero fetch origin master` -> master tip UNCHANGED at 8e3e85fda0ee, 0 new commits since
the A44/Cycle-46 baseline. No consensus delta -> no M3 differential cycle. Track B B2 still human-gated (no build result
to pin; B1 ready in experiments/trackB/). No autonomous work performed; frontier stays exhausted clean (A1-A54, 0 bugs,
all invariant cells confirmed). Holding-tally -> 6. Committed; stopping.
Next fire = same cheap M7 watch tick; full cycle ONLY if master advances past 8e3e85fda with consensus-touching commits.
The decisive remaining step is HUMAN-run (Track B build).

## Holding-check 7 - 2026-06-07 - Model: Opus 4.8 (1M) - NOT a cycle (M7 watch tick)
CURSOR = HOLDING (autonomous in-charter queue complete since Cycle 57). M7 watch tick only: `git -C monero fetch origin
master` -> master tip UNCHANGED at 8e3e85fda0ee, 0 new commits since the A44/Cycle-46 baseline. No consensus delta -> no
M3 cycle. Track B B2 still human-gated (no build result to pin; B1 ready in experiments/trackB/). No autonomous work;
frontier stays exhausted clean (A1-A54, 0 bugs, all invariant cells confirmed). Holding-tally -> 7. Committed; stopping.
Next fire = same cheap M7 watch tick. Decisive remaining step is HUMAN-run (Track B build, experiments/trackB/BUILD-RUNBOOK.md).

## Holding-check 8 - 2026-06-07 - Model: Opus 4.8 (1M) - NOT a cycle (M7 watch tick + cadence blocker)
CURSOR = HOLDING. M7 watch tick: master UNCHANGED at 8e3e85fda0ee, 0 new commits, no consensus delta -> no cycle. Track B
B2 still human-gated (no result file on disk). 3rd consecutive no-op tick (holding-checks 6/7/8). USEFUL one-time action:
logged BLOCKERS 2026-06-07 (loop fully IDLE - cadence/pause decision for the human; recommended default: slow to ~daily
to keep the M7 watch cheap, or pause + run Track B). Frontier stays exhausted clean (A1-A54, 0 bugs). Holding-tally -> 8.
Committed; stopping. Next fire = cheap M7 tick + one-line holding-check until the human steers cadence or runs Track B.

## Holding-check 9 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 still human-gated (no result). Cadence decision
(BLOCKERS 2026-06-07) still OPEN/unanswered. No autonomous work; frontier exhausted clean (A1-A54, 0 bugs). Tally -> 9.

## Holding-check 10 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated (no result). Cadence decision
(BLOCKERS 2026-06-07) still OPEN. Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 10.

## Holding-check 11 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated (no result). Cadence decision
(BLOCKERS 2026-06-07) still OPEN. Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 11.

## Holding-check 12 - 2026-06-07 - Model: Opus 4.8 (1M) - NOT a cycle (M7 tick + one-time FINDINGS refresh)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated (no result). Cadence decision
(BLOCKERS 2026-06-07) still OPEN. USEFUL one-time consolidation (like holding-check 5): the derived deliverable
FINDINGS.md was STALE at the Phase-4 milestone (A1-A45, 37 shapes, cycles 1-47). Refreshed it to the FINAL state -
header/banner/citation range -> A1-A54, cycles 1-57; added a new section 8b (Phase 5/6: 8b.1 DB-faithfulness A46, 8b.2
parallel-verify fail-closed A47, 8b.3 legacy-cleartext B4/A50 = last invariant cell, 8b.4 AA24-27 assurance re-walks
A51-A54, 8b.5 audit self-checks M4/A48 + M6/A49, 8b.6 Track B written/human-gated, + HN7/HN8/HN9); updated section 2
closing note (all invariant cells confirmed, B-cells via invariant-map) and section 9 conclusion (57 cycles, ~40 shapes
+ 4 re-walks + 2 self-checks, HN1-HN9, 3 regression-watches, autonomous frontier complete). FINDINGS is now
reviewer-ready at the true final milestone - pure persistence of established ledger results, NOT a re-audit, NOT a
disclosure (internal doc; publish stays human-gated). Frontier stays exhausted clean (A1-A54, 0 bugs, all cells confirmed).
Holding-tally -> 12. Committed; stopping. Next fire = cheap M7 tick (FINDINGS now current; nothing further to refresh).

## Holding-check 13 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated (no result). Cadence decision
(BLOCKERS 2026-06-07) still OPEN. FINDINGS current. Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 13. Pure no-op.

## Holding-check 14 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated. Cadence (BLOCKERS 2026-06-07) OPEN.
Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 14. Pure no-op.

## Holding-check 15 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated. Cadence (BLOCKERS 2026-06-07) OPEN.
Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 15. Pure no-op.

## Holding-check 16 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated. Cadence (BLOCKERS 2026-06-07) OPEN.
Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 16. Pure no-op.

## Holding-check 17 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated. Cadence (BLOCKERS 2026-06-07) OPEN.
Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 17. Pure no-op.

## Holding-check 18 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated. Cadence (BLOCKERS 2026-06-07) OPEN.
Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 18. Pure no-op.

## Holding-check 19 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated. Cadence (BLOCKERS 2026-06-07) OPEN.
Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 19. Pure no-op.

## Holding-check 20 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated. Cadence (BLOCKERS 2026-06-07) OPEN.
Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 20. Pure no-op.

## Holding-check 21 - 2026-06-07 - NOT a cycle (M7 tick)
M7: master UNCHANGED (8e3e85fda, 0 new commits), no delta. Track B B2 human-gated. Cadence (BLOCKERS 2026-06-07) OPEN.
Frontier exhausted clean (A1-A54, 0 bugs). Tally -> 21. Pure no-op.

## Loop PAUSED - 2026-06-07 - human steer - NOT a cycle
Human resolved the cadence decision (BLOCKERS 2026-06-07) -> option (a) PAUSE until Track B is run. Cancelled the
recurring 20m cron (job 409d1094) via CronDelete; the loop will not fire again. STATE CURSOR -> PAUSED. Audit stays
complete & clean (A1-A54, 0 bugs, all invariant cells confirmed). RESUME = run experiments/trackB/BUILD-RUNBOOK.md, then
re-issue `/loop 20m <loop-prompt.txt>`; the next cycle pins the Track B verdicts (A55+).

## Cycle 58 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H35b / Track B B2 - PIN the faithful-binary confirmation (loop RESUMED)
Loop re-armed (20m cron job c4bb56e5) after the human ran Track B (BUILD-RUNBOOK.md) in an authorized non-charter build
session. This first fire pins the result. STARTUP RECONCILE: STATE CURSOR was RESUMED w/ pin action; LOG tail confirmed
PAUSED-until-Track-B; no conflict. NOTE: this build was human/authorized-session-run, not the unattended loop compiling.
RESULT (experiments/trackB/B2-RESULTS.md): the real Monero unit_tests binary was built against pinned 101e607139 and the
6 trackb.* verdicts observed - ALL 6 MATCH the Phase-4 Python predictions, 0 real-vs-Python disagreements:
  aa19a uncancelled torsion -> REJECT, cancelled torsion -> ACCEPT (verRctSemanticsSimple); aa19b s+l (byte-level
  non-canonical) -> REJECT via sc_check "Bad signature scalar!" (verRctNonSemanticsSimple); aa19d valid BP+ batch ->
  ACCEPT, one-invalid -> REJECT (bulletproof_plus_VERIFY); aa19e y=p non-canonical point -> REJECT (ge_frombytes_vartime).
TWO DRIVER FIX-UPS (both anticipated by BUILD-RUNBOOK section 6; both in-tree + experiments copy patched):
  F1: rct::checkKey absent at this pin -> rct::isInMainSubgroup (-> toPointCheckOrder -> ge_frombytes_vartime + order).
  F2 (IMPORTANT - method-citation correction): the original aa19b mutation used sc_add(s0,orig,l), but Monero's sc_add
  REDUCES mod l (crypto-ops.c:2547), so s+l==s = a SILENT NO-OP; the first run showed aa19b=ACCEPT which LOOKED like a
  real-vs-Python disagreement but was a DRIVER BUG, not a finding. Corrected to a byte-level non-reducing add (raw scalar
  in [l,2l)); the sc_check gate (verRctCLSAGSimple rctSigs.cpp:885) then REJECTs as A36 predicts. Driver now also asserts
  sc_check(s0)!=0 so the no-op can't recur. Lesson: when injecting non-canonical scalars, never use a reducing primitive.
OPUS VERDICT: CLOSED H35b/B2 - faithful-binary confirmation of A35/A36/A38/A39 (ledger A55). The real compiled consensus
verifiers AGREE with the pure-Python model on every adversarial input; the Track-B win condition (a disagreement) did NOT
materialize. BUILD ENV: cmake 4.x dropped FindBoost + `cmake@3` brew formula gone, so runbook's CMAKE_POLICY_VERSION
_MINIMUM=3.5 insufficient -> installed Kitware cmake 3.31.6 via `uv tool install cmake==3.31.6`; boost 1.90 + zeromq 4.3.5
+ pkg-config/protobuf/hidapi installed. (BUILD-RUNBOOK section 4 caveat should be updated for any re-run.)
Persisted: ledger A55; attack-angles AA19 header (Track-B-confirmed note); STATE H35b -> CLOSED, H36/M2 -> UNBLOCKED,
CURSOR -> ACTIVE (next = M2). Committed locally.
Belief-state line: in-charter STATIC + EMPIRICAL + FAITHFUL-BINARY audit COMPLETE and clean - A1-A55, 0 bugs, all
invariant cells confirmed, the 5 load-bearing Phase-4 closes now confirmed against the REAL binary (6/6). ONE in-charter
item remains UNBLOCKED: H36/M2 (differential deser fuzzing through the real parser, now built at monero/build/release) -
the highest-value next step. After M2, revert to M7 master-differential holding ticks. NEXT FIRE: work H36/M2.

## Cycle 59 - 2026-06-07 - Model: Opus 4.8 (1M) - Target: H36 / M2 - differential deserializer fuzzing (faithful-binary, now unblocked)
M2 was unblocked by Cycle 58's build. Inflation question (pairs with AA16/AA22, faithful-binary version of aa19c/A37):
can two DISTINCT wire blobs carry one tx meaning/txid (a malleability/blob-injectivity seam), or does the real parser
admit a non-canonical encoding? Built a gtest m2.* driver (experiments/M2/m2_driver.cpp -> tree) calling the REAL
parse_and_validate_tx_from_blob / tx_to_blob / get_transaction_hash on a v1 tx + adversarial wire mutations. Built into
the same unit_tests binary (authorized build session); ran ./unit_tests --gtest_filter='m2.*' -> [ PASSED ] 6 tests.
RESULT (experiments/M2/M2-RESULTS.md): 6/6 cases confirm the model.
  - canonical round-trip is a FIXED POINT: parse(b) ACCEPT, tx_to_blob(parse(b))==b, txid stable across two round-trips.
  - overlong varint (version re-encoded 0x81 0x00) -> REJECT (read_varint EVARINT_REPRESENT, common/varint.h:92-119).
  - trailing byte after a complete tx -> REJECT (parser requires full consumption).
  - truncated blob -> REJECT (no silent zero-fill).
  - semantic mutation (output amount +1) -> distinct txid.
  - DIFFERENTIAL_FUZZ 20000 iters (fixed seed 0xC0FFEE, 1-3 random flip/insert/delete edits): accepted=5172,
    rejected=14817, injectivity-violations=0. The load-bearing invariant - for EVERY accepted blob, tx_to_blob(parse(b))
    ==b - held on all 5172 accepts, i.e. the parser admits only the unique canonical encoding of whatever it decodes.
OPUS VERDICT: CLOSED H36/M2 negative (ledger A56) - faithful-binary confirmation of A23/A24/A37; no malleability seam.
The Track-B win condition (a real-vs-model disagreement) did not materialize here either. BOUNDARY (no silent cap): the
fuzz covers ONE v1 (pre-RingCT) tx shape, byte-level edits, 20k iters, one seed; v2/RingCT tx blobs (the rct-prunable
3-part hash, where prunable malleability would matter most) and block blobs are NOT fuzzed - they rest on the static
A24/A37 argument. Flagged as optional RESERVE breadth (extend the driver to a real BP+ tx + parse_and_validate_block).
Persisted: ledger A56; invariant-map A56 bullet (serialization canonical-injective, backs I7 + deser side of A23/A24/A37);
attack-angles M2 -> CLOSED; STATE H36 -> CLOSED, MODE Phase-5-residual COMPLETE, CURSOR -> HOLDING. Committed locally.
Belief-state line: ** the entire unblocked in-charter queue is COMPLETE - A1-A56, 0 bugs, all invariant cells confirmed.
The static + empirical (pure-Python) + faithful-binary (real verifiers + real parser) frontier is exhausted across
crypto / DB-persistence / parallel-exec / conservation / anti-anchor-redteam / legacy-cleartext / fast-path / DB-lifecycle
/ error-channels / version-routing / serialization-injectivity. ** NEXT FIRE: cheap M7 master-differential watch tick
(git fetch + diff pin..master); full cycle ONLY if a consensus-touching commit lands past 8e3e85fda; else one-line
holding-check and STOP. Optional reserve = broaden the M2 fuzz to v2/RingCT + block blobs. Do NOT re-audit closed angles.

## M7 watch tick 1 (post-A56) - 2026-06-07 - NOT a cycle
`git -C monero fetch` (benign repo read, rc=0): origin/master UNCHANGED at 8e3e85fda = the recorded M7 baseline, 0 new
commits since A44/C46. No consensus delta -> no fresh cycle. In-charter queue stays COMPLETE (A1-A56, 0 bugs, all
invariant cells confirmed; static + pure-Python + faithful-binary frontier exhausted). Pure no-op. CURSOR stays HOLDING;
next fire = M7 tick again (full cycle ONLY if a consensus-touching commit lands past 8e3e85fda).

## Loop STOPPED - 2026-06-07 - human (/loop stop) - NOT a cycle
Human stopped the loop. Cancelled the recurring 20m cron (job c4bb56e5) via CronDelete; no further fires. Audit stays
COMPLETE & clean (A1-A56, 0 bugs, all invariant cells confirmed; static + pure-Python + faithful-binary frontier
exhausted). RESUME = re-issue `/loop 20m <loop-prompt.txt>`; the next fire boots STATE and continues the M7 watch (or
takes a fresh human steer). The only shelved work is optional RESERVE breadth: broaden the M2 fuzz to v2/RingCT + block
blobs (build env is set up - cmake 3.31.6 via uv).
