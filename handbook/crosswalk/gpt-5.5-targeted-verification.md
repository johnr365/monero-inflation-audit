## Verdict

**ACCEPT-WITH-CORRECTIONS.**

The handbook/cross-walk is reliable enough to use as the FCMP++ coverage yardstick after two localized corrections: fix the A57 checkpoint-count wording, and either add per-edge provenance to `relations.md` or document that it is an uncited mechanically-derived edge list. Neither issue changes the coverage verdict. The matrix currently has 94 non-`none` cells, 25 in-charter cells, and all 25 are `COVERED` (`crosswalk.md:7-16`; `coverage-verdict.md:22-45`).

Follow-up resolution: the A57 checkpoint-count wording was corrected, the all-16-heights external-history claim was narrowed to source-pinned/HF16-corroborated/checkpoint-pinned evidence, and `relations.md` now documents that it is an edge-list projection rather than a per-edge citation table.

Source evidence was checked from the clean pinned worktree at `$STAGING/monero`, with `HEAD == 101e607139dd26e1b58006ac1d4b9c86b8c7c418` and empty `git status --short`.

## High-priority findings

### 1. `A57` overstates the hardcoded checkpoint count

- **Type:** `unsupported-claim`, localized; not verdict-changing.
- **Affected files/cell:** `legacy-audit/audit/assumption-ledger.md:65`, `coverage-verdict.md:59-62`, `gaps.md:16-18`; cell `hardforks / chain_split`.
- **Why it matters:** `A57` is the sole post-G1 element that moved `hardforks / chain_split` from `PARTIAL` to `COVERED` (`crosswalk.md:79`, `crosswalk.md:121`). Its checkpoint-pinning claim should be precise.
- **Evidence:** `ADD_CHECKPOINT2` calls `add_checkpoint(h, hash, difficulty)` (`checkpoints.h:38-39`). `add_checkpoint` stores one hash checkpoint in `m_points[height]` and, when difficulty is present, one difficulty checkpoint in `m_difficulty_points[height]` (`checkpoints.cpp:77-99`). Mainnet hardcoded entries run from `checkpoints.cpp:213` through the last entry at `checkpoints.cpp:273`, height `3,661,900`; counted entries are 68 checkpoint heights, each also carrying a difficulty value. `is_in_checkpoint_zone` and alt-block gating use `m_points`, not `m_difficulty_points` (`checkpoints.cpp:109-111`, `checkpoints.cpp:139-151`).
- **Suggested correction:** replace “136 checkpoints / cps” with “68 hardcoded checkpoint heights plus 68 difficulty checkpoints, last checkpoint height 3,661,900.” Keep the last-height and ~972k-block-margin statements.

### 2. `relations.md` does not cite source per edge

- **Type:** isolated `mechanical-error`; not verdict-changing.
- **Affected file:** `relations.md`.
- **Why it matters:** the verifier plan asks that `relations.md` entries cite source files or CMake/includes. The file says it is mechanically derived from CMake and include edges (`relations.md:1-3`), but the CMake and include edge lists are bare `component -> component` code blocks (`relations.md:5-106`, `relations.md:108-230`) with no per-edge source path/line.
- **Evidence:** examples such as `hardforks -> _src-root` and `ringct -> crypto` appear without the originating `CMakeLists.txt` or `#include` citation (`relations.md:65`, `relations.md:76-78`).
- **Suggested correction:** either regenerate `relations.md` with columns `from | to | basis | source`, or add a companion machine-readable provenance file with the exact CMake/include source lines.

### 3. `A57` external-height match should cite its independent source

- **Type:** `unsupported-claim` / residual evidence gap; not verdict-changing for supply coverage.
- **Affected files/cell:** `A57`, `coverage-verdict.md:59-62`, `gaps.md:16-18`; cell `hardforks / chain_split`.
- **Why it matters:** `A57` says all 16 mainnet hard-fork heights match the canonical published network history. From disk, I verified the code tables and the HF16 corroboration, but the artifact does not cite a disk-available independent source for all 16 published heights.
- **Evidence:** source tables show 16 strictly increasing mainnet rows ending at v16 height `2,689,608` (`hardforks.cpp:34-76`) and runtime loading through `add_fork` (`blockchain.cpp:330-333`). `legacy-audit/FINDINGS.md` independently states the last legacy block is `2,689,607`, matching HF16 minus one (`legacy-audit/FINDINGS.md:200-203`). That corroborates the final boundary, not all 16 boundaries.
- **Suggested correction:** add the independent published hard-fork-height source used for all 16 values, or narrow the claim to what is evidenced: static table monotonicity, HF macro consistency, HF16 corroboration, checkpoint coverage, and fail-closed supply behavior.

## Cross-walk spot checks

### Verdict reconstruction

The row math is internally consistent.

- `crosswalk.md` lists 94 total non-`none` cells: 25 `COVERED`, 0 `PARTIAL`, 0 `UNCOVERED`, 52 `OUT-OF-CHARTER`, and 17 `OUT-OF-INFLATION-CHARTER` (`crosswalk.md:7-16`).
- In-charter rows are exactly `COVERED/PARTIAL/UNCOVERED`; all 25 in-charter rows are `COVERED` (`crosswalk.md:16`).
- `coverage-verdict.md` reports the same 25/0/0 in-charter result and the same class counts (`coverage-verdict.md:22-45`).
- The resulting verdict follows the plan's rule: no in-charter `PARTIAL` or `UNCOVERED` row remains, so the matrix implies `ADEQUATE`.

### Targeted high-risk cells

- **`hardforks / chain_split` (`COVERED`, high):** A57's runtime well-formedness claim is source-supported. `HardFork::add_fork` rejects version zero, non-increasing version/height/time, and threshold >100 (`hardfork.cpp:73-91`). The three tables are strictly monotonic with 16 rows each and threshold zero throughout (`hardforks.cpp:34-128`). The seeding loop calls `add_fork` and ignores the return (`blockchain.cpp:320-333`), so malformed rows are dropped rather than merged. Corrections above concern wording and external citation, not the source behavior.
- **`cryptonote_core / inflation` (`COVERED`, high):** source supports the page claim. `validate_miner_transaction` is called at block accept (`blockchain.cpp:4275-4283`), and `already_generated_coins` is capped at `MONEY_SUPPLY` for the next reward computation (`blockchain.cpp:4293-4297`). Non-coinbase RingCT semantics run through `ver_non_input_consensus` rule 7 (`tx_verification_utils.cpp:297-307`, `tx_verification_utils.cpp:394-461`).
- **`cryptonote_core / double_spend` (`COVERED`, high):** source supports the page claim. `check_tx_inputs` checks `have_tx_keyimg_as_spent` before ring verification (`blockchain.cpp:3478-3493`), and the DB final gate throws `KEY_IMAGE_EXISTS` on duplicate insertion (`db_lmdb.cpp:1259-1270`), which the core catches at block add (`blockchain.cpp:4310-4320`).
- **`ringct / inflation` (`COVERED`, high):** source supports the page claim. `verRctSemanticsSimple` checks arities, compares `sumPseudoOuts` against `sumOutpks + fee*H`, and rejects failed range proofs (`rctSigs.cpp:1360-1462`). `ver_mixed_rct_semantics` dispatches accepted RCT types into those checks (`tx_verification_utils.cpp:394-461`).
- **`ringct / consensus_dos` (`OUT-OF-INFLATION-CHARTER`, med):** classification is plausible. The verification cost is real and input-shaped, but the row is pure liveness in the cross-walk (`crosswalk.md:95`) and the page itself routes upstream size/weight limits to `cryptonote_core` (`ringct.md:114-118`).
- **`serialization / consensus_dos` (`OUT-OF-INFLATION-CHARTER`, med):** classification is plausible. Containers and strings bound allocation to remaining bytes but still loop over attacker-selected counts (`container.h:115-141`, `string.h:36-50`). This is liveness/DoS, not supply.
- **`checkpoints / chain_split` and `checkpoints / consensus_dos` (`OUT-OF-INFLATION-CHARTER`, med):** classification is plausible. DNS checkpoints can add rejecting hash anchors (`checkpoints.cpp:313-364`), but `check_block` can only reject mismatching checkpointed blocks or permit non-checkpoint heights (`checkpoints.cpp:114-125`); this is split/liveness, not minting.
- **`cryptonote_protocol`, `p2p`, and `rpc` OOIC consensus-DoS rows:** sampled source supports liveness-only framing. Pruned-block acceptance is constrained to compiled-hash area (`cryptonote_protocol_handler.inl:1224-1255`, `cryptonote_protocol_handler.inl:1986-1994`); DNS seed resolution and RPC parse/query paths are DoS surfaces, not supply acceptors (`net_node.inl:753-785`, `core_rpc_server.cpp:2106-2145`).

### Top gaps

`gaps.md` now records G1 as resolved and preserves G2-G10 as out-of-charter or out-of-inflation-charter scope items (`gaps.md:9-23`, `gaps.md:29-54`). The top-five gap handling is consistent with the matrix: G2/G3/G4 are theft, G5/G6 are RPC/wallet DoS, and none are counted as inflation-audit failures (`crosswalk.md:42-44`, `crosswalk.md:72-75`, `crosswalk.md:101-103`, `crosswalk.md:109`, `crosswalk.md:113-115`).

## Handbook page spot checks

### Mechanical page/source checks

All 27 component pages have front matter, nonempty `owned_paths`, all 7 risk keys, and the 11 required H2 sections. The field-label check must be backtick-agnostic as documented in `PROGRESS.md:83-84`; under that calibration, every non-`none` class has `attacker_input`, `effect`, `enforcing_check`, and `boundary_condition`, and every `none` class has `non_reachability`.

### Deep consensus pages

- **`_src-root`:** `MONEY_SUPPLY` and HF macros are present at the cited source lines (`cryptonote_config.h:53-56`, `cryptonote_config.h:176-198`). The component has no symbol annex by design (`PROGRESS.md:21-33`).
- **`cryptonote_core`:** the deep annex includes the accept path through `handle_block_to_main_chain`, `check_tx_inputs`, `validate_miner_transaction`, and `m_db->add_block` (`cryptonote_core.symbols.md:21-29`, `cryptonote_core.symbols.md:87-102`). Source spot checks support the highest-severity rows as described above.
- **`ringct`:** the annex includes `verRctSemanticsSimple`, `verRctNonSemanticsSimple`, `bulletproof_plus_VERIFY`, and arity/range/balance gates (`ringct.symbols.md:22-31`, `ringct.symbols.md:54-67`, `ringct.symbols.md:74-75`). Source spot checks support the highest-severity rows.
- **`cryptonote_basic`:** `get_block_reward` computes base/tail reward and rejects overweight penalty cases (`cryptonote_basic_impl.cpp:83-128`), while the annex correctly says the binding coinbase comparison is in `cryptonote_core` (`cryptonote_basic.symbols.md:23-30`, `cryptonote_basic.symbols.md:44-69`).
- **`blockchain_db`:** the annex correctly distinguishes the core caller, base `BlockchainDB::add_block`, LMDB add paths, and `KEY_IMAGE_EXISTS` terminus (`blockchain_db.symbols.md:21-33`, `blockchain_db.symbols.md:45-61`). Source supports `add_spent_key` duplicate rejection and `has_key_image` lookup (`db_lmdb.cpp:1259-1270`, `db_lmdb.cpp:3548-3563`).
- **`serialization`:** source supports canonical-varint and allocation-bound claims: `binary_archive<false>` defaults varint backward compatibility off and fails bad varints (`binary_archive.h:97-153`), `read_varint` rejects overflow and non-canonical representation (`common/varint.h:96-118`), and container/string decoders bound reservation/allocation by remaining bytes (`container.h:115-141`, `string.h:36-50`).
- **`crypto`:** sampled claims are carried by cross-walk rows through `ringct`/`cryptonote_core` for in-charter concerns. No source-visible omission changed a high/crit in-charter cell.
- **`hardforks`:** the annex accurately traces table rows into `Blockchain` seeding and `HardFork::add_fork` strict-order guards (`hardforks.symbols.md:33-34`, `hardforks.symbols.md:61-68`, `hardforks.symbols.md:88`).
- **`checkpoints`:** the annex correctly frames checkpoints as reject/rollback anchors, not acceptors (`checkpoints.symbols.md:38-43`, `checkpoints.symbols.md:58-67`). Source supports `check_block`, `is_in_checkpoint_zone`, and alt-block gating (`checkpoints.cpp:109-125`, `checkpoints.cpp:139-151`).

No obvious accept/reject symbol was missing from the 8 symbol-annex components in this targeted pass.

## Mechanical validation

- **Gate state:** `PROGRESS.md` says P0-P5 are done and `STATUS: COMPLETE` (`PROGRESS.md:11-19`, `PROGRESS.md:90-91`). No row remains `blocked` or `needs-review`.
- **Seal order:** commit order is `3d9e5f9` (blind handbook seal) before `acc0910` (first crosswalk), then `742792e`, then `906f8b2` for G1/A57. That satisfies seal integrity.
- **Source pin:** `$STAGING/monero` is clean at `101e607139dd26e1b58006ac1d4b9c86b8c7c418`; live `monero/` was not used as source evidence.
- **Ownership:** `component-map.json` declares ordered first-match semantics (`component-map.json:1-4`). Replaying those rules over the pinned `src/` tree covered 642 files, with zero unmatched files and all 27 components represented.
- **Index parity:** `index.md` has 27 component rows, matching the 27 component pages (`index.md:5-33`).
- **Med+ crosswalk coverage:** every page front-matter risk cell with `sev >= med` and `sev != none` has a matching `component + bug_class` row in `crosswalk.md`.
- **Contamination:** distinctive audit strings outside `crosswalk/` appear in deny/provenance/template contexts, not as blind-page findings. Bare namespace collisions are code-grounded or template text: RingCT/Bulletproof symbols such as `H2`, `A`, `A1`, `B`, `T1`, `T2`, and page-template/risk-taxonomy mentions of H2/H3 fields.
- **Relations:** mechanically useful, but fails the verifier's literal per-entry citation expectation; see finding 2.
- **Audit-artifact orphan check:** CLOSED A-number citations mostly resolve by unique basename to an owned `src/` component. Unmapped references are outside the handbook's `src/` ownership scope: papers (`sig.c` in the ledger's paper discussion), experiment/unit-test drivers, and compiled data (`blocks.dat`). Invariant-map source symbols resolve to `cryptonote_core`, `cryptonote_basic`, `ringct`, and `blockchain_db`; `blocks.dat` is intentionally outside `src/` component ownership.

## Residual risk

This was a bounded targeted verification, not a rebuild of the handbook or a full Monero audit. It did not line-check all 94 cross-walk rows, all 189 risk cells, or every relation edge. It did not reproduce the empirical Track B/M2 binaries, and it did not independently prove all 16 historical hard-fork heights against an external canonical publication from disk. The remaining corrections are documentation/provenance issues, not evidence of an inflation or double-spend candidate.
