# TRIAGE-new-angles-v2.md - candidate attack angles after v1 exhaustion

> **STATUS UPDATE 2026-06-07.** Everything this file PROMOTED is now CLOSED: Phase 6 H41-H45 (AA28/AA38/AA35
> cluster, AA29, M4, M6, M7) all closed clean (ledger A46-A50); the Phase-5 residual it referenced is also done -
> Track B (A55, 6/6 faithful-binary verdicts) + M2 (A56, deser fuzz). The in-charter queue is COMPLETE (A1-A56,
> 0 bugs). **The ONLY items in this file not closed/dropped/out-of-charter are the 3 DEFERRED cheap-P3 ASSURANCE
> residues: AA33 (constant coherence), AA34 (coinbase/input dispatch separation), AA36 (historical-sync inherited
> state)** - deliberately shelved as low fresh yield (expected to CONFIRM, not refute), promote only if a human
> commissions assurance fill. v1 (`TRIAGE-new-angles.md`) was deleted 2026-06-07 (fully consumed). FCMP++/Seraphis
> (R5) stay fully out of scope. This file is retained as the reserve record for those 3 deferred items.
>
> **Created 2026-06-06.** `TRIAGE-new-angles.md` v1 is exhausted/promoted: AA19a-e, AA22, AA23,
> AA18, AA16, M3, and AA20 are closed; Phase 5 is already queued for Track B plus AA24-AA27
> assurance re-walks. This v2 file is a fresh brainstorm for the *next* triage pass. Nothing here
> is promoted, queued, or part of the belief state until a human/Opus triage explicitly moves it
> into `ideas/attack-angles.md` and `STATE.md`.

**Current coverage baseline.** As of the Phase-5 setup, the audit has closed A1-A45 / H1-H34
with 37 shapes and 0 live bugs. The live queue is H35-H40:

- H35 Track B faithful-binary confirmation of AA19a-e fixtures (B1 write-only, B2 human-run build).
- H36 M2 differential deserializer fuzzing, blocked until the real parser build exists.
- H37-H40 AA24-AA27 assurance re-walks: checkpoint fast path, DB ring-member lifecycle, error-code
  taxonomy, and legacy tx-type residual.

**Triage rule for this file.** Before promoting any item, grep `audit/assumption-ledger.md`,
`ideas/hypotheses.md`, `ideas/attack-angles.md`, and `audit/checks-coverage.md`. If the item maps
to a closed A-number, either drop it or retitle it as a deliberately commissioned assurance re-walk.
Do not re-open closed angles merely because they can be described with new words.

**Status vocab:** `candidate | merge-with-phase5 | assurance | mode | retarget | drop`.

---

## Section 1 - possible fresh in-charter candidates (proposed AA28+)

### AA28 - Chain-state atomicity: outputs, key images, and coinbase update commit as one unit  [I1/I3/I9 · candidate · P2]
- **Mechanism:** the audit has validated the logical checks before a block is accepted, and A33 confirms alt-chain
  re-validation. A separate class is DB atomicity at the main-chain commit point: if output insertion, spent-key-image
  insertion, tx/block records, and `already_generated_coins` update can be partially committed or observed out of
  order after an exception/crash, a later validation could see a state where money was credited without the matching
  spend marker, or vice versa.
- **Why not already closed:** A28/A33 reason about DB-sourced ring members and reorg validation; HN4 touches LMDB
  error taxonomy. This item targets the transactionality of *block commit side effects* as a set.
- **Suggested recon:** `BlockchainLMDB::add_block`, `add_transaction_data`, output index writes, spent key image
  writes, `blockchain.cpp::handle_block_to_main_chain` around `m_db->add_block`, exception handling and rollback.
- **Decision:** **PROMOTED 2026-06-06 -> Phase 6, H41 LEAD** (DB-faithfulness cluster, with AA38+AA35). Fresh, P2.

### AA29 - Batch-validation failure aggregation across worker threads  [I1/I5/I6 · candidate/assurance · P3]
- **Mechanism:** A26 closed broad non-determinism, and A14/A38 closed BP+ batch soundness. A smaller implementation
  seam remains worth triage: when per-tx semantic, range, and input verifications are parallelized, does every worker
  failure reliably propagate to the final block verdict, including exception paths, vector slot defaults, early exit,
  and partial batch failures?
- **Why not already closed:** likely mostly covered by A26 and A30, but the specific "failure aggregation" pattern is
  a bug magnet in validation code and can sit below a broad non-determinism pass.
- **Suggested recon:** threadpool/parallel-for call sites in block tx validation, result-vector initialization,
  catch blocks, `std::future`/promise handling, and any `valid[i]` default value.
- **Decision:** **PROMOTED 2026-06-06 -> Phase 6, H42** (standalone). Fresh; P bumped P3 -> P2 (classic validation bug-magnet).

### AA30 - Txpool persisted metadata / restart boundary  [I1/I7/I8 · candidate · P2]
- **Mechanism:** A30 says caches are sound when set and used in normal mempool/block flow. The restart boundary is a
  distinct lifecycle: persisted txpool metadata (`nic_verified_hf_version`, `input_verification_id`, blob size/weight,
  kept_by_block flags) is reloaded from disk and paired with parsed tx bytes. A stale or corrupt-but-accepted metadata
  row could cause post-restart validation to skip a check or use the wrong weight/context.
- **Why not already closed:** A30 covered cache binding and block-add revalidation; A43 covered decode entry breadth.
  This candidate asks whether *loaded metadata* can be trusted before the same binding is recomputed.
- **Suggested recon:** txpool serialization/deserialization, DB schema for `txpool_tx_meta_t`, pool init/reload paths,
  where metadata is reset to conservative defaults, whether a loaded verID is recomputed before any consensus skip.
- **Decision:** **NOT PROMOTED (thin)** - A30 has block-add re-validate regardless of pool metadata. Carry as a sub-question of H38/AA25, not a separate cycle.

### AA31 - Block-template construction vs block-add validation disagreement  [I9/I7 · candidate · P3]
- **Mechanism:** miners build a candidate block from txpool data, fee totals, weights, and miner-tx construction.
  Consensus validation later recomputes the same concepts. If construction uses one accounting object and validation
  uses another, an invalid template should be rejected, but a disagreement could reveal a gap in miner-tx fees, weight
  penalty, or unlock/reward assumptions.
- **Why not already closed:** A18/A31/A40/A42 close validation-side money arithmetic. This item is lower-yield because
  block-add is authoritative, but it may uncover an assumption later used in validation or a defense-in-depth mismatch.
- **Suggested recon:** `create_block_template`, fee accumulation from txpool, miner-tx construction, block-add
  recomputation, and any cached fee/weight fields copied from pool metadata.
- **Decision:** **NOT PROMOTED (low yield)** - block-add is authoritative; an invalid template is rejected at add. Fold any constant-mismatch sub-question into AA33.

### AA32 - Output-index lifecycle: pop, prune, rescan, and duplicate amount-index rows  [I3/I6 · merge-with-phase5/AA25 · P2]
- **Mechanism:** if the output index tables or amount-partitioned mappings get stale across pop/reorg/prune/rescan,
  the verifier may fetch a key from one output and a commitment from another, or resolve an amount-index to a wrong
  global output. That would attack the A28 assumption that DB-sourced `(pubkey, commitment)` pairs are trustworthy.
- **Why not already closed:** this is probably the same family as Phase-5 AA25/H38. Keep here only as a sharper
  sub-question for that cycle, not a separate queue item unless AA25 closes without addressing duplicate/stale rows.
- **Suggested recon:** output insertion/removal symmetry, amount-output DB duplicate handling, `pop_block`,
  pruning effects on output records, DB migration/rebuild code, and consistency asserts.
- **Decision:** **FOLDED into H38/AA25** (already-queued prune/reorg/pop family) - carry as a sharper sub-question, not a separate queue item.

### AA33 - Consensus constant coherence across modules and network types  [I7/I9 · candidate · P3]
- **Mechanism:** Monero consensus relies on constants spread across modules: `MONEY_SUPPLY`, emission speed/tail
  emission, `BULLETPROOF_PLUS_MAX_OUTPUTS`, ring-size/hf thresholds, unlock windows, checkpoint/hash areas, and
  generator constants. If two modules use inconsistent constants, one check can prove a property under a different
  bound than the later consumer assumes.
- **Why not already closed:** individual constants were checked in their local contexts; a cross-module coherence
  inventory has not been isolated as a cycle except for the composition map's theorem clauses.
- **Suggested recon:** build a constants map from `cryptonote_config.h`, `hardforks.cpp`, RingCT constants, checkpoints,
  fee/weight limits, generator constants; ask whether any invariant depends on "same constant in two places."
- **Decision:** **DEFERRED - cheap P3 ASSURANCE** (Phase-6 residue). Run only if Phase-6 + Phase-5 cycles go idle; absorbs the AA31 constant-mismatch sub-question.

### AA34 - Coinbase/input separation: no path treats miner_tx as normal tx or normal tx as miner_tx  [I1/I9 · candidate/assurance · P3]
- **Mechanism:** miner txs skip normal input checks by design because they have `txin_gen`; normal txs must never
  reach the coinbase path. A type/confusion or block-position bug could let a normal tx avoid input checks, or a
  miner tx be interpreted under normal transaction accounting.
- **Why not already closed:** A42 verifies miner-tx structure and A18 verifies reward. This is the surrounding
  dispatch and block-position invariant: exactly one coinbase, it is first, and all other tx hashes are normal txs.
- **Suggested recon:** block parse/validation around `miner_tx` vs `tx_hashes`, checks for exactly one miner tx,
  duplicate tx hash equal to miner tx hash, and any code path that serializes/deserializes miner_tx as a pool tx.
- **Decision:** **DEFERRED - cheap P3 ASSURANCE** (Phase-6 residue). Run only if idle; the dispatch invariant is narrow (miner_tx is a separate block field from tx_hashes).

### AA35 - Duplicate transaction identity across block, pool, and DB indices  [I1/I8 · candidate · P3]
- **Mechanism:** double-spend protection is key-image based, but transaction identity still controls cache hits, block
  tx lookup, pool eviction, and duplicate handling. A txid/hash mismatch or duplicate tx hash inside a block could
  cause one logical transaction to be validated once but accounted/indexed twice, or vice versa.
- **Why not already closed:** A23/A24/A37/A43 close parse/hash injectivity, and I1 key images are the primary defense.
  This candidate targets block-level duplicate tx identity and DB/pool indexing side effects, not canonical encoding.
- **Suggested recon:** duplicate tx hash checks in a block, tx existence checks before add, pool/block DB interactions,
  handling of miner_tx hash vs normal tx hashes, and cache keys that use tx hash without key-image state.
- **Decision:** **PROMOTED 2026-06-06 -> Phase 6, folded into H41/AA28 cluster** (the double-index = extra-spendable-output path is the inflation-relevant edge KI-uniqueness does not guard).

### AA36 - Historical sync trust boundary after checkpoints but before full modern tip  [I1/I5/I7 · candidate/assurance · P3]
- **Mechanism:** many legacy/pruned arguments rely on checkpoints/hash-of-hashes and "not reachable for new inflation."
  A narrow residual is the boundary where historical blocks are accepted with reduced checks, then later become the
  base for modern tip validation. If the trusted historical window can contain inconsistent output/ki/supply DB state,
  modern validation inherits it.
- **Why not already closed:** A20/A24/A43 cover the checkpoint/pruned story strongly. This is an assurance pass focused
  on state inherited from historical fast paths, not on accepting a new malicious historical block.
- **Suggested recon:** compiled hash area, checkpoint area, which tx checks are skipped for fast sync, which DB state is
  still materialized, and invariants rechecked when leaving the fast zone.
- **Decision:** **DEFERRED - cheap P3 ASSURANCE** (Phase-6 residue). A20/A24/A43 cover the checkpoint/pruned story well; run only if idle.

### AA37 - Alternative nettype consensus drift  [I7/I9 · retarget/candidate · P-low]
- **Mechanism:** mainnet is the value target, but the live code contains testnet/stagenet/fakechain paths with different
  hardfork schedules, checkpoints, and sometimes threshold behavior. A bug there can reveal a generic consensus seam
  before it is mainnet-reachable.
- **Why not already closed:** mainnet HF thresholds and checkpoints were the audit focus. A32 notes non-mainnet
  `get_ideal` vs `get_current` lag as a low residual.
- **Suggested recon:** compare mainnet/testnet/stagenet hardfork schedules, checkpoint coverage, unlock/reward
  parameters, and version routing. Promote only if the objective expands from "mainnet XMR inflation" to "generic
  Monero consensus bug discovery."
- **Decision:** **NOT PROMOTED (out of charter)** - non-mainnet drift is not mainnet-XMR inflation. Revisit only on a scope widening.

### AA38 - Serialization of DB-stored consensus objects vs wire objects  [I8/I3 · candidate · P3]
- **Mechanism:** wire parsing can be strict while DB serialization/deserialization uses a different codec/version.
  If a tx/block/output stored in LMDB rehydrates to a different consensus object than the one originally validated,
  later ring-member resolution, key-image checks, or reorg validation could operate on changed meaning.
- **Why not already closed:** A43 covers network/RPC decode breadth; A28 covers verification-time DB-sourced pairs.
  This asks about the persistence codec and migration path between "validated object" and "later consensus source."
- **Suggested recon:** `BlockchainDB` serialization of txs/outputs/blocks, DB version migrations, re-read after add,
  hash recomputation from stored bytes vs stored hash, and invariants around immutable stored tx blobs.
- **Decision:** **PROMOTED 2026-06-06 -> Phase 6, H41/AA38** (DB-faithfulness cluster, runs with AA28). Fresh, P3.

---

## Section 2 - empirical / tooling modes (apply across angles)

### M4 - Small-model conservation checker  [mode · P2]
- Build a standalone finite-model/property checker for the conservation theorem: outputs, spends, pseudoOuts,
  key images, coinbase, reorg, and cache skips as abstract state transitions. Mutate one assumption at a time
  (e.g. no KI subgroup check, stale ring DB row, raw/canonical mismatch) and require the model to produce a
  counterexample. This validates that the ledger's claimed load-bearing assumptions are actually necessary.
- **Decision:** **PROMOTED 2026-06-06 -> Phase 6, H43** (audit self-check, pure-Python/unblocked, P2).

### M5 - Mechanical coverage-normalizer  [mode · P2]
- Generate a machine-readable map from ledger A-numbers to invariant-map/checks-coverage rows, then flag stale
  `seed`/`inventoried`/`TODO` cells whose underlying assumptions are already closed. This is not bug hunting directly,
  but it reduces resumption drift and prevents future agents from reopening stale cells.
- **Decision:** **NOT PROMOTED (housekeeping)** - zero direct bug yield; revisit as maintenance later.

### M6 - Fresh-model blind red-team  [mode · P2]
- A separate model/session gets only `DISCLOSURE.md`, the pin, and a short charter, *not* FINDINGS/ledger. It produces
  an independent top-20 inflation angle list. Then compare against A1-A45 and promote only genuinely novel misses.
  The value is not another continuation pass; it is independent idea generation with anti-anchor bias.
- **Decision:** **PROMOTED 2026-06-06 -> Phase 6, H44** (delegated clean-context subagent, P2). Best defense against shared blind spots.

### M7 - Periodic M3 watcher  [mode · P1 ongoing]
- Keep a lightweight recurring check that fetches `origin/master` and only opens a full cycle if new commits touch
  consensus-relevant paths/keywords. This is the highest-yield ongoing present-day-bug finder once the pinned frontier
  is exhausted.
- **Decision:** **PROMOTED 2026-06-06 -> Phase 6, H45** (mode, P1 ongoing). The loop's steady-state warm mode after Phase 6.

### M8 - Sanitized replay corpus split  [mode · P2]
- Current `.gitignore` correctly keeps `experiments/` and `fixtures/` local-only, but the AA19 negative/control
  fixtures are sanitized. Create a policy and directory split for `replay-public/` (safe negative/control fixtures)
  vs local-only PoC material, so future models can replay computed closes without weakening disclosure hygiene.
- **Decision:** **NOT PROMOTED (housekeeping)** - disclosure hygiene, no direct bug yield; revisit alongside any publish prep.

---

## Section 3 - retarget candidates (not current in-charter inflation unless explicitly chosen)

### R2 - Consensus split / chain stability without direct inflation  [retarget]
- Difficulty/timestamp/selfish-mining/P2P partition classes can enable double-spend against merchants but do not
  mint XMR or bypass key-image uniqueness on the canonical chain. Promote only if the charter widens from inflation
  to chain-stability/security.
- **Decision:** **NOT PROMOTED (out of charter)** - does not mint XMR or bypass KI-uniqueness on the canonical chain.

### R3 - Wallet / exchange / RPC accounting bugs  [retarget]
- Historical Monero "burning" and exchange multiple-counting bugs live here. They are economically serious, but
  consensus supply is unaffected. Promote only under a wallet/RPC/accounting charter.
- **Decision:** **NOT PROMOTED (out of charter)** - consensus supply unaffected; needs a wallet/RPC charter.

### R4 - Build/config/compiler-dependent consensus behavior  [retarget or Track B adjunct]
- Signed UB, compiler flags, architecture differences, and vendored crypto build options can create consensus splits.
  Current audit treats source-level consensus under the pinned build as the target. Promote only if the charter includes
  build matrix testing or if Track B exposes a compiler/runtime disagreement.
- **Decision:** **NOT PROMOTED now - Track-B ADJUNCT** - revisit only if the Track-B build exposes a compiler/runtime disagreement.

### R5 - Future protocol branches outside master  [retarget]
- FCMP++/Seraphis/ring-replacement surfaces are fully out of current scope. They are likely the richest future
  inflation surface, but only under an explicit branch/scope change.
- **Decision:** **NOT PROMOTED (fully out of scope)** - FCMP++/Seraphis are explicitly out of the current pinned charter.

---

## Triage summary

**Promotion outcome (2026-06-06 human steer):** 6 promoted -> Phase 6 (H41-H45). H41 = DB-faithfulness cluster
(AA28 lead + AA38 + AA35); H42 = AA29; H43 = M4; H44 = M6; H45 = M7. AA32 folded into AA25/H38. AA33/AA34/AA36
deferred as cheap P3 assurance residue. AA30/AA31 dropped (thin/low-yield). M5/M8 housekeeping. AA37/R2/R3/R4/R5
out of charter (R4 = Track-B adjunct). See `ideas/attack-angles.md` "PHASE 6" + `STATE.md` QUEUE.

| ID | Title | Class | Proposed P | Decision |
|----|-------|-------|------------|----------|
| AA28 | Chain-state atomicity at block commit | audit | P2 | **PROMOTED -> H41 LEAD** |
| AA29 | Worker failure aggregation | audit/assurance | P3 | **PROMOTED -> H42** (P2) |
| AA30 | Txpool persisted metadata / restart | audit | P2 | NOT PROMOTED (thin; sub-q of H38) |
| AA31 | Block-template vs block-add validation | audit | P3 | NOT PROMOTED (low yield; -> AA33) |
| AA32 | Output-index lifecycle sharpener | merge with AA25 | P2 | FOLDED into H38/AA25 |
| AA33 | Consensus constant coherence | audit | P3 | DEFERRED (cheap assurance) |
| AA34 | Coinbase/input dispatch separation | audit/assurance | P3 | DEFERRED (cheap assurance) |
| AA35 | Duplicate tx identity across indices | audit | P3 | **PROMOTED -> H41 cluster** |
| AA36 | Historical sync inherited state | audit/assurance | P3 | DEFERRED (cheap assurance) |
| AA37 | Alternative nettype consensus drift | retarget | P-low | NOT PROMOTED (out of charter) |
| AA38 | DB-stored object serialization | audit | P3 | **PROMOTED -> H41 cluster** |
| M4 | Small-model conservation checker | mode | P2 | **PROMOTED -> H43** |
| M5 | Coverage-normalizer | mode | P2 | NOT PROMOTED (housekeeping) |
| M6 | Fresh-model blind red-team | mode | P2 | **PROMOTED -> H44** |
| M7 | Periodic M3 watcher | mode | P1 | **PROMOTED -> H45** |
| M8 | Sanitized replay corpus split | mode | P2 | NOT PROMOTED (housekeeping) |
| R2 | Chain stability / consensus split | retarget | - | NOT PROMOTED (out of charter) |
| R3 | Wallet/RPC accounting | retarget | - | NOT PROMOTED (out of charter) |
| R4 | Build/config/compiler consensus matrix | retarget | - | NOT PROMOTED (Track-B adjunct) |
| R5 | Future protocol branches | retarget | - | NOT PROMOTED (out of scope) |

