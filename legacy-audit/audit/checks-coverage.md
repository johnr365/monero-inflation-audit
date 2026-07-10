# checks-coverage.md - the consensus-check space (one matrix)

Merges what used to be coverage-matrix + version-routing-matrix + checks-inventory +
negative-space. Pinned commit `101e6071…`. **Active consensus today = hard fork >= 15**
(BulletproofPlus + CLSAG era), so a check gated `hf>=N` with N<=15 is LIVE for new txs;
gates tied to old hf or historical checkpoints are NOT reachable for new inflation.

Most rows below are a **Sonnet inventory (Cycle 1) - evidence, not yet Opus-verified.**
Status: `seed` (from grep) | `inventoried` (Sonnet-listed) | `traced` (Opus-read) | `closed` | `open-hyp`.
"Assumed-not-verified" = what the check presumes but does not itself check.

## A. Tx-input checks (Sonnet inventory, blockchain.cpp / tx_verification_utils.cpp / cryptonote_core.cpp)

| Check | symbol::line | Live path (hf>=15?) | Assumed-not-verified | Status |
|---|---|---|---|---|
| Key-image double-spend (chain) | `have_tx_keyimg_as_spent` blockchain.cpp:3488 | yes, all | KI canonicality (separate check) | inventoried |
| Key-image dup within tx | `check_tx_inputs_keyimages_diff` cryptonote_core.cpp:1038 | yes, all | cross-tx-in-block dup (separate) | inventoried |
| Key-image dup within block | scan_table blockchain.cpp:5106 | batch-sync path only | non-batch path coverage | inventoried |
| KI != identity | `check_tx_inputs_keyimages_domain` cryptonote_core.cpp:1071 | yes | - | inventoried |
| KI in prime-order subgroup | same ::1073 (`scalarmultKey(ki, l)==id`) | yes | runs in check_tx_semantic; **skipped under PER_BLOCK_CHECKPOINT fast_check** | inventoried |
| Ring member exists in DB | `scan_outputkeys_for_indexes` blockchain.cpp:171+ | yes | - | inventoried |
| Output maturity / unlock | `is_tx_spendtime_unlocked` blockchain.cpp:3748 | yes | unlock-time interpretation version-gated (hf13) | inventoried |
| Balance: sum(pseudoOut)=sum(out)+fee*H | `verRctSemanticsSimple` rctSigs.cpp:1415-1418 | yes, v2 | **that proof.V == these commitments (H2)** | inventoried |
| Output range proofs | `verRctSemanticsSimple` ::1438-1459 -> verBulletproofPlus | yes (BPP) | point canonicality pre-transcript (H1) | inventoried |
| Per-input ring sig (CLSAG) | `verRctNonSemanticsSimple` rctSigs.cpp:1511 | yes (CLSAG/BPP) | **skipped if verID cache hit (H6)** | inventoried |
| BP/BPP canonical layout | `is_canonical_bulletproof_plus_layout` tx_verification_utils.cpp:229-246 | yes | exactly 1 bp struct, 0<V.size()<=MAX_OUTPUTS | inventoried |
| Input money overflow (uint64) | `check_inputs_overflow` cryptonote_format_utils.cpp:877 | yes | - | inventoried |
| RCT type allowed for hf | `check_tx_outputs` blockchain.cpp:3092-3201 | yes | 2 grandfathered txids exempt | inventoried |
| Sorted inputs by KI (desc) | blockchain.cpp:3454-3471 | yes (hf>=7) | pre-hf7 unordered (not reachable now) | inventoried |
| Dup relative ring offsets (0) | `check_tx_inputs_ring_members_diff` cryptonote_core.cpp:1050 | yes (hf>=6) | pre-hf6 allowed dup abs offset (not reachable) | inventoried |
| Output min age (10 blocks) | blockchain.cpp:3518 | yes (hf>=12) | - | inventoried |

## B. Block-level / emission (seed - to inventory next)
| Check | symbol::line | Status |
|---|---|---|
| Coinbase total <= reward+fees | `validate_miner_transaction` blockchain.cpp:1413 (strict `<`; HF13+ exact `==` :1421) | **traced/closed (H12, A18)** |
| Fee summation across block | `fee_summary += fee` blockchain.cpp:4260 (raw `+=`; overflow unreachable, supply<2^64 - see HN1) | **traced/closed (H12)** |
| Emission / tail schedule | `get_block_reward` cryptonote_basic_impl.cpp:85-93 (capped at MONEY_SUPPLY :4297, no off-by-one) | **traced/closed (H12, A18)** |
| Block-weight penalty | `get_block_reward` cryptonote_basic_impl.cpp:107-127 (AM-GM: reward<=base_reward, only reduces) | **traced/closed (H12)** |
| Coinbase output sum overflow | `check_outs_overflow` cryptonote_format_utils.cpp:890 (prevalidate :1367, before bound) | **traced/closed (H12)** |

## C. Negative space / bypass & skip paths (HIGH interest - where a check does NOT run)

1. **verID cache skip** (blockchain.cpp:3526-3545; tx_verification_utils.cpp:327-372): per-input
   ring-sig verification (`ver_input_proofs_rings`) is **skipped** when a matching
   `make_input_verification_id = H(tx_hash || serialized_mixring)` is supplied (mempool-cached).
   -> mempool-vs-block disagreement candidate. **H6.** Reachable (v2, type<=BPP).
2. **PER_BLOCK_CHECKPOINT fast_check bypass** (blockchain.cpp:3037-3044, 4239-4256): whole
   `check_tx_inputs` skipped for blocks matching compiled-in checkpoint hashes. **Not reachable
   for new inflation** (only historical checkpointed blocks) - record, deprioritize.
3. **Unmixable-output carve-out** (blockchain.cpp:3407-3450): ring-size floor and even tx.version==1
   tolerated when unmixable non-RCT outputs present. Reachability on current chain: low/none for new
   txs (needs unmixable denominations) - verify before trusting.
4. **2 grandfathered MLSAG txids** (blockchain.cpp:3159-3166): specific historical hashes exempt from
   CLSAG-only rule. Not a general path.

## D. Version-routing angle - RESOLVED (H5 closed, Cycle 12; ledger A16)
- **Which RCT types are consensus-valid for NEW txs at the tip?** ANSWERED: at HF16, ONLY `RCTTypeBulletproofPlus`(6).
  `check_tx_outputs` (`blockchain.cpp`:3106-3201) applies 5 sequential hf-gates with NO fall-through:
  borromean{1,2} rejected `hf>8` (:3106); BP(3) rejected `hf>10` (:3131); `<=`BP2{0-4} rejected `hf>13` (:3155,
  +2 grandfathered hashes only); `is_rct_bulletproof`{3,4,5} rejected `hf>15` (:3192). Legacy BP/Borromean/CLSAG
  fully forbidden for new txs - reachable ONLY via historical sync (block hashes pinned by compiled checkpoints).
- **Every consensus-reachable type runs BOTH range AND balance.** Balance `equalKeys(sumPseudoOuts,sumOutpks)`
  (`rctSigs.cpp`:1416) is UNCONDITIONAL for all simple types(2-6) before the range dispatch (:1421-1460, closed
  branch: BP+ :1438 / BP :1445 / Borromean :1434). Full(1): `verRange` Borromean :1304 + balance in MLSAG last
  row `verRctMG` :1319/:826-835 (settled MRL-0005; gated out for new txs since hf9).
- **No weaker cell reachable for a new tx.** -> H5 CLOSED. See ledger A16 + hypotheses.md H5.
- **verID cache (C1) - does it let an unverified ring sig into a block?** ANSWERED NO (H6 closed, Cycle 6, A9):
  `input_verification_id = H(tx_hash ‖ resolved_mixRing)` recomputed live at skip time -> skip only on a
  byte-identical verification object; reorg-changed ring -> mismatch -> full re-verify.

### Routing grid (Sonnet-built, Opus-verified, Cycle 12)
| RCT type | range check | balance check | accepted for NEW tx @HF16? | reachable only via checkpointed sync? |
|---|---|---|---|---|
| 0 Null | none (coinbase) | none (coinbase) | N | coinbase only, not a vector |
| 1 Full | `verRange`(Borromean) :1304 | MLSAG last row `verRctMG` :1319 | N (`hf>8`) | YES (pre-hf9, deep checkpoints) |
| 2 Simple | `verRange`(Borromean) :1434 | `equalKeys` :1416 | N (`hf>8`) | YES |
| 3 Bulletproof | `verBulletproof` :1445 | `equalKeys` :1416 | N (`hf>10`) | YES |
| 4 Bulletproof2 | `verBulletproof` :1445 | `equalKeys` :1416 | N (`hf>13`, +2 grandfathered) | YES |
| 5 CLSAG | `verBulletproof` :1445 | `equalKeys` :1416 | N (`hf>15`) | YES (hf13-15) |
| 6 BulletproofPlus | `verBulletproofPlus` :1438 | `equalKeys` :1416 | **YES** (only survivor) | No - live type |
