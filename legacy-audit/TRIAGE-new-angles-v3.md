# Next Angles - same-branch / current-charter follow-ups

Created 2026-06-07 after review of the post-v2 state; revised 2026-06-07 (added the
block-pipeline empirical harness, tag discipline, regression-watch register, HN disclosure
prep, pin-advance decision, M4 extension, parser differential).

**STATUS: in-charter queue COMPLETE (A1-A56, 0 bugs).** Nothing below is a live lead. These are
assurance passes, empirical-breadth deepening, disclosure prep, and current-master monitoring.
A computed/observed REFUTATION of any pinned close is still the win condition; the expected
outcome of almost everything here is confirmation.

Scope: follow-ups that do **not** expand to other protocol branches (no FCMP++/Seraphis, no
wallet/RPC retarget, no chain-stability retarget). Those need a deliberate human charter change.

**Per-item tag:** `[yield · build-gated · human-auth · expected]`
- *yield* = chance of a fresh finding (low / med).
- *build-gated* = needs the compiled monero binary (the charter hard-limit: the loop may WRITE
  drivers/fixtures but the build+run is a human-authorized session; cmake 3.31.6 via uv is set up).
- *human-auth* = needs an explicit human decision before acting.
- *expected* = confirm (hardens a close) / win (would be a genuine finding).

---

## Band I - ongoing monitoring (the steady state)

### 1. M7 periodic master differential  `[med · no · no · confirm/win]`
- **Why:** highest-yield ongoing in-charter activity. The pinned audit is complete, so the best
  chance of a new live issue is a future upstream consensus-touching commit.
- **Trigger (concrete paths, not prose):** fetch `origin/master`; open a real M3-style cycle only
  if commits after the rolling last-seen tip touch any of
  `src/ringct/`, `src/cryptonote_core/`, `src/cryptonote_basic/`, `src/crypto/`,
  `src/blockchain_db/`, `hardforks.cpp`, `cryptonote_config.h`; keyword fallback
  (`reward`, `emission`, `key_image`, `verRct`, `bulletproof`, `check_tx`, `MONEY_SUPPLY`,
  `already_generated_coins`).
- **Rolling marker:** record the last-watched master tip (currently `8e3e85fda`) and advance it
  after each tick, so already-triaged commits are never re-triaged. Do NOT hard-code one tip.
- **Cadence:** event-driven or weekly. NOT a 20-minute no-op loop (pin is consensus-equivalent to
  a barely-moving master, A44).
- **Output:** one short watch entry if no consensus delta; full M3-style cycle if there is one.
- **Pairs with:** the regression-watch register (#10) - watch the symbols the conditional closes
  depend on at higher priority than generic consensus paths.

---

## Band II - empirical breadth (build-gated; needs a human build session)

> Track B (A55) confirmed the crypto verifiers against the real binary and M2 (A56) confirmed the
> tx parser. Everything ELSE in the ledger - the block-validation pipeline and the DB/persistence
> layer - was closed by READING, not by exercising the binary. This band closes that gap. It is the
> single most valuable same-branch work left, and it is newly feasible because the build env exists.

### 2. Block-pipeline / DB-commit empirical harness  `[med · YES · yes · confirm/win]`  ** (the biggest gap) **
- **Why:** the whole Phase 6 rationale was "the DB/persistence layer is the one load-bearing surface
  only ASSUMED, not audited." It was then closed by reading code (A46 commit atomicity, A33 reorg
  re-validation, A30 cache-skip, A47 parallel aggregation, A52 DB ring-member integrity, A35/B5
  no-double-index). NONE of these were exercised against the real binary. This item does for the
  block + DB layer what Track B did for crypto and M2 did for the parser.
- **Target:** drive adversarial blocks and a forced reorg through the REAL `cryptonote::core` +
  `BlockchainLMDB` (the unit_tests harness already links them) and assert:
  - supply conservation (`already_generated_coins` matches the emission formula after each block);
  - commit atomicity (A46): inject a mid-block throw between sub-writes; assert the whole LMDB txn
    aborts (no outputs/KIs/coins partially committed);
  - reorg re-validation (A33): build a longer alt chain with one invalid block; assert
    `switch_to_alternative_blockchain` re-runs the full gauntlet and rolls back on failure;
  - no double-index (A35/B5): submit a block with a duplicate tx hash; assert one of the 3 DB throws
    (TX_EXISTS / KEY_IMAGE_EXISTS / MDB_KEYEXIST) aborts the txn;
  - parallel aggregation (A47): a block where one tx has a bad range proof; assert the worker failure
    propagates to a block reject.
- **Win condition:** a partial commit, a supply mismatch, an alt block that becomes spendable without
  full re-validation, a double-indexed output, or a swallowed worker failure.
- **Expected:** clean (these are the reasoned closes), but converts 5+ ledger closes from
  "reasoned safe" to "computed safe" - the natural next empirical frontier after Track B/M2.
- **Loop vs human:** the loop WRITES the gtest driver + fixtures + a BUILD-RUNBOOK (write-only,
  unblocked, mirror the Track B B1 pattern); the build+run is the human-authorized session.

### 3. Broaden M2 parser fuzzing to v2/RingCT and block blobs  `[med · YES · yes · confirm/win]`
- **Why:** A56 confirmed canonical-injective parsing against the real parser, but the corpus was
  bounded to ONE v1 (pre-RingCT) tx shape. v2/RingCT and block blobs still rest on the static
  A24/A37 argument.
- **Method fix (important):** A56 was explicitly NOT structure-aware. Blind byte-flips on a v2 blob
  get rejected in the first few fields and never reach the interesting depth. Make the v2 fuzzer
  **grammar/structure-aware**: mutate within valid field boundaries (vary a varint length, a BP+
  vector count, the rct-base vs rct-prunable split) rather than blind edits.
- **Target:** v2/RingCT/BP+ tx blobs - especially the prefix / rct-base / rct-prunable boundaries
  and the **pruned-tx serialization** (the prunable hash + pruned round-trip is the genuinely new
  surface vs v1); plus block blobs via `parse_and_validate_block_from_blob`.
- **Win condition:** any accepted blob where `serialize(parse(blob)) != blob`, txid instability, a
  pruned/unpruned round-trip mismatch, or a non-canonical alternate accepted by the real parser.
- **Expected:** clean, but the best empirical breadth still inside the current branch.

### 3b. Parser differential: real C++ parser vs pure-Python (aa19c)  `[low · YES · yes · confirm/win]`
- **Why:** M2 (#3) checks `serialize(parse(blob)) == blob` on ONE parser - a single-parser round-trip
  cannot catch a parser-vs-parser disagreement (the consensus-split class).
- **Method:** run each fuzzed blob through BOTH the real C++ `parse_and_validate_tx_from_blob` and the
  aa19c pure-Python parser; require identical accept/reject AND identical parsed structure.
- **Win condition:** a blob the two parsers disagree on (accept vs reject, or different parsed fields).
- **Folds under:** the M2 broadening cycle (#3); same driver, one extra assertion.

### 4. Build/config/compiler matrix (optional, low yield)  `[low · YES · yes · confirm/win]`
- **Why:** Track B confirmed the model against one build. A second toolchain would look for a
  consensus-split (R4 / build-dependent UB) rather than a source-level logic bug.
- **Caveat:** genuinely low yield - the crypto is deterministic and A26 already swept UB /
  non-determinism. Only worth doing if a build session is open anyway.
- **Scope:** same pinned/current branch only. Re-run `trackb.*` + `m2.*` under a second compiler /
  optimization level / architecture if available.
- **Win condition:** different verdicts or parse/serialization behavior across builds.

---

## Band III - pure-loop assurance + disclosure hygiene (no build needed)

### 5. AA33 consensus constant coherence  `[low · no · no · confirm]`
- **Why:** low-yield but finite assurance. Checks whether consensus constants read by different
  modules agree where an invariant depends on equality.
- **Method (the actual test, not just a list):** for each constant, find the 2+ modules that read it
  and assert the invariant holds only if they read the SAME value - e.g. `MONEY_SUPPLY` in
  `get_block_reward` vs the `already_generated_coins` cap; emission/tail-emission across template
  build vs block-add; ring-size / BP+ output limits across construct vs verify.
- **Constants:** `MONEY_SUPPLY`, emission/tail-emission, unlock windows, hardfork heights, RingCT
  proof limits, ring-size limits, checkpoint/hash areas, generator constants, fee/weight limits.
- **Win condition:** one invariant checked under constant X but consumed under mismatched constant Y.

### 6. AA34 coinbase/input dispatch separation  `[low · no · no · confirm]`
- **Why:** validates the structural dispatch around `miner_tx` vs normal txs (confirms A42/A46/A54,
  closes a clean conceptual boundary).
- **Questions:** exactly one coinbase, always first? normal txs never take the miner path? miner tx
  never enters pool/normal-input validation as a spend? duplicate miner-tx hash cannot collide with
  normal tx indexing?

### 7. AA36 historical-sync inherited-state assurance  `[low · no · no · confirm]`
- **Why:** checkpoints/hash-of-hashes make historical substitution attacker-unreachable, but it is
  useful to verify which DB state is materialized from reduced-check historical paths.
- **Target:** fast-check zones, pruned historical sync, checkpoint transitions, output/KI/supply DB
  state inherited by modern tip validation.
- **Win condition:** a historical fast path can create inconsistent output/KI/supply state that
  modern validation later trusts.

### 8. Extend the M4 conservation model to the Phase-5/6 assumptions  `[low · no · no · confirm]`
- **Why:** M4 (A48) modeled 8 checks as a finite state machine and proved each NECESSARY, but it
  predates the Phase-6 closes. Extending it is the negative-control that proves the NEW assumptions
  bite.
- **Target:** model commit-atomicity (A46), DB ring-member integrity (A52), and parallel-aggregation
  fail-closed (A47) as abstract state transitions; drop each one and require an inflation
  counterexample.
- **Cheap, pure-Python, fully unblocked** - good loop fill that needs no build.

### 9. HN1-HN9 upstream-hardening disclosure prep  `[n/a · no · yes · disclose]`
- **Why:** the charter goal includes responsible disclosure. The 9 non-inflation observations are
  not remotely exploitable, but several are legitimate defense-in-depth reports for MRL - notably
  **HN4** (spent-key-image lookup fails OPEN on a non-NOTFOUND LMDB error) and **HN1** (unguarded
  uint64 fee-sum / coinbase-bound additions).
- **Task:** consolidate HN1-HN9 from `audit/hardening-notes.md` into one upstream note with
  severity / exploitability framing; keep it separate from any exploit-capable material.
- **human-auth:** any actual disclosure/contact is a human decision (charter hard-limit).

### 10. Regression-watch register (sharpens M7)  `[n/a · no · no · maintenance]`
- **Why:** several closes are explicitly CONDITIONAL: A33 (sound only because the reorg swap
  re-validates), A51 (safe only while the compiled hash-of-hashes is trusted), A46/HN7 (in-RAM
  HardFork skew on commit-failure), A56 (bounded to a v1 shape). M7 currently watches generic
  consensus paths.
- **Task:** build a small register mapping each conditional close to the specific symbols / files it
  depends on; feed those symbols into M7's trigger (#1) at higher priority. Turns M7 from "did
  consensus change" into "did anything a close DEPENDS ON change."

### 11. Pin-advance decision  `[n/a · no · YES · decision]`
- **Why:** BLOCKERS flags pin-advance as a human decision (2026-06-06c). `101e60713` is
  consensus-equivalent to current master (A44), so advancing the operational pin is low-risk and
  keeps the audit pinned to the tip M7 actually watches.
- **Task:** human decides whether to advance the pin to current master (or hold). If advanced,
  re-run M7's differential from the new base and note the two-pin transition in LOG/STATE.

### 12. Refresh synthesis and replay hygiene  `[n/a · no · no/yes · maintenance]`
- **Tasks:**
  - refresh `FINDINGS.md` from A1-A56 (currently lags A55/A56);
  - decide whether to create a sanitized tracked replay package for negative/control fixtures
    (`replay-public/`), keeping exploit-capable PoC material local-only per `DISCLOSURE.md`
    (human-auth for the publish decision);
  - update any stale runbook/build notes from the actual Track B environment (cmake 3.31.6 via uv,
    the FindBoost / `cmake@3` caveats already learned).

---

## Not included here (need a deliberate human charter change)

- Future protocol branches / non-master research (FCMP++, Seraphis) - the richest untapped inflation
  surface, but explicitly out of the current charter.
- Wallet / RPC / accounting retargets (the historical burning + exchange multi-counting class).
- Chain-stability / difficulty / P2P retargets.
