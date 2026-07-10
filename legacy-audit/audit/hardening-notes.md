# hardening-notes.md - defense-in-depth observations (NON-inflation)

Pinned commit `101e6071…`. These are code observations found during the inflation audit that are
**NOT exploitable inflation/double-spend vectors** but are worth recording for an eventual
disclosure-readiness writeup (potential hardening suggestions to the Monero Research Lab) and so a
future cycle does not re-investigate them as live bugs. Each entry: what, why-not-a-bug, why-record.

Status vocab: `observation` (recorded) | `reported` (sent upstream, with ref) | `dismissed`.

---

## HN1 - Block-level fee summation and coinbase bound use unguarded uint64 additions (Cycle 14, H12)
- **What:** `fee_summary += fee` (`blockchain.cpp::handle_block_to_main_chain`:4260) accumulates per-tx
  plaintext `txnFee` with a raw `+=` (no overflow guard). The coinbase bound `base_reward + fee < money_in_use`
  (`validate_miner_transaction`:1413) also adds without an overflow check. If `fee_summary` wrapped uint64,
  the coinbase bound would be tested against a small wrapped value and could admit an inflated coinbase.
- **Why NOT a bug (unreachable):** the sum of all tx fees in a valid block is bounded by the sum of all
  real input amounts consumed in that block, which (no double-spend in-block + outputs range-proven to
  [0,2^64) + emission capped at MONEY_SUPPLY=2^64-1) is <= total emitted < 2^64. So `fee_summary` cannot
  wrap, and `base_reward + fee <= remaining_supply + circulating_supply = MONEY_SUPPLY < 2^64`. The guard's
  absence is backstopped by the (audited-sound) RingCT balance + emission cap, i.e. reaching the overflow
  would already require breaking inflation by another route. Defense-in-depth only.
- **Why record:** a single explicit `if (fee_summary > UINT64_MAX - fee) reject` (mirroring `check_outs_overflow`)
  would make block-fee summation self-protecting rather than relying on a global economic invariant. Cheap
  hardening. Worth a one-line note to MRL.

## HN2 - Alt-chain vs main-chain `already_generated_coins` advance is inconsistent (Cycle 14, H12)
- **What:** main chain advances `already_generated_coins` by `base_reward` (emission only,
  `blockchain.cpp`:4297); the alt-chain path advances by `get_outs_money_amount(miner_tx)` = base_reward + fees
  (:1968-1970). The two paths track supply differently.
- **Why NOT a bug:** the alt-chain formula OVER-counts (adds fees as if newly emitted), which makes
  `(MONEY_SUPPLY - already_generated_coins)` smaller and future `base_reward` SMALLER -> deflationary bias,
  not inflation. Both nodes run identical code so it is deterministic (no consensus split). Fees are not new
  coins, so the main-chain `base_reward`-only advance is the correct one.
- **Why record:** the inconsistency is a latent correctness smell (a future refactor that promotes the
  alt-chain accounting could matter). Worth confirming upstream that the alt-chain over-count is intentional
  / harmless. Low priority.

## HN3 - Block-tx ingest uses trailing-byte-tolerant parse overloads (Cycle 26, H15/AA3)
- **What:** transactions arriving INSIDE a block (and pruned txs) are parsed with the lax overloads
  `parse_and_validate_tx_base_from_blob` (no EOF check; `cryptonote_format_utils.cpp`:212 via `serialize_base`)
  and, for the prefix, `serialize_noeof` (`serialization.h`:372-377, trailing bytes accepted), e.g. block-tx
  ingest `blockchain.cpp`:5088, fluffy pruned tx `cryptonote_protocol_handler.inl`:122, `take_tx` pruned
  `tx_pool.cpp`:573. Only the MEMPOOL new-tx path uses the strict EOF-enforcing `parse_and_validate_tx_from_blob`.
  So the same logical tx is parsed strict via mempool but lax via the block path - a strictness asymmetry, and
  the lax path tolerates trailing bytes after the (un)prunable portion.
- **Why NOT a bug (no inflation / no split):** every node runs the SAME lax code on the block path, so the parse
  is deterministic across nodes -> no accept-vs-reject split (the AA3/A24 determinism argument). txid and block
  hash are computed over the CANONICAL re-serialization of the parsed struct (A23), so trailing bytes cannot
  change identity; at most two wire encodings map to ONE block hash (a benign relay/dup nuisance, not a fork).
  The leniently-parsed tx still passes through full ring-signature, balance, and double-spend validation. Pruned
  txs are additionally confined to the compiled-hash / checkpointed region (A8/A11), so no new-tx substitution.
- **Why record:** the strict/lax asymmetry is a canonicality looseness with no current consequence but a latent
  smell - a future change that made any consensus decision (e.g. a size/weight figure) depend on the raw blob
  length rather than the parsed struct could turn trailing-byte tolerance into a divergence. Making the block-tx
  parse enforce EOF (or strip-and-recanonicalize on ingest) would remove the asymmetry. Low priority.

## HN4 - Spent-key-image lookup fails OPEN on a non-NOTFOUND LMDB error (Cycle 27, H16/AA10)
- **What:** the consensus double-spend gate `check_tx_inputs`:3488 -> `have_tx_keyimg_as_spent` -> `has_key_image`
  (`db_lmdb.cpp`:3548/3555) computes `ret = (mdb_cursor_get(..., MDB_GET_BOTH) == 0)`. ANY non-zero return code -
  not only `MDB_NOTFOUND` but a genuine error (e.g. `MDB_CORRUPTED`, `EINVAL`, `MDB_BAD_TXN`) - maps to
  `ret = false` = "key image NOT spent". A false "unspent" on an already-spent key image would admit a double-spend.
- **Why NOT a bug (not remotely reachable):** on a healthy DB, `mdb_cursor_get` with `MDB_GET_BOTH` returns only
  `0` (found) or `MDB_NOTFOUND` (not found); a real error code requires local DB corruption / OOM / a programming
  fault - a LOCAL condition, not network-inducible, and not consensus-propagated (each node's spent-key DB is
  local). The same fail-open shape was already noted benign in the RPC batch path (A12). It fails open only when
  the DB is already broken, at which point all correctness bets are off anyway.
- **Why record:** distinguishing `MDB_NOTFOUND` from a genuine error and failing CLOSED on the latter (treat
  "cannot determine" as reject/abort, not "unspent") would remove a defense-in-depth gap. Low priority.

## HN5 - Ring key-offset prefix-sum has no uint64 overflow guard (Cycle 29, H17/AA5)
- **What:** `relative_output_offsets_to_absolute` (`cryptonote_format_utils.cpp`:1520-1526) converts relative
  `key_offsets` to absolute output indices via an unchecked running sum `res[i] += res[i-1]` in `uint64_t`. A
  crafted offset list can wrap the sum (well-defined unsigned overflow), producing an absolute index different
  from the naive sum. The `check_tx_inputs_ring_members_diff` guard (`cryptonote_core.cpp`:1057-1059) only rejects
  a zero relative delta (n>=1), not an overflowing one.
- **Why NOT a bug (no inflation / no fork):** unsigned overflow is deterministic and identical on every node
  (no consensus split). Any wrapped absolute index is still subject to the existence check
  (`absolute_offsets.size() != outputs.size()` -> hard reject, `blockchain.cpp`:175/200/238), so it either
  resolves to a REAL on-chain output (just a weird decoy choice) or the tx is rejected. The attacker still must
  produce a valid CLSAG (know a secret for one resolved member) and a unique key image, so a wrapped offset
  cannot forge a spend, inflate, or dodge the per-member maturity check (which is applied to whatever the index
  actually resolves to). At most it is an odd decoy-selection edge.
- **Why record:** an explicit overflow check (reject if the running sum decreases) would remove a latent edge and
  make ring construction strictly monotone in absolute index. Low priority.

## Non-inflation observations from the H17/AA5 sweep (Cycle 29, NOT separately numbered)
- **min-age check uses the last ring member's block height, not the max:** the spendable-age check
  (`blockchain.cpp`:~3520, `CRYPTONOTE_DEFAULT_TX_SPENDABLE_AGE`) was recon-flagged as evaluating only the final
  resolved offset's height via `*pmax_used_block_height`. NON-inflation: coinbase maturity (the inflation-relevant
  one - cannot spend unconfirmed coinbase) is enforced independently on EVERY ring member via
  `is_tx_spendtime_unlocked` (:3748). Recon-flagged, not Opus-re-derived; if pursued it is a reorg-policy nicety,
  not a mint vector.
- **No cross-input decoy dedup:** the same on-chain output may appear as a decoy in the rings of two different
  inputs of one tx. NON-inflation (each input has its own key image; reusing a decoy creates no money). Privacy
  nicety only.

## HN6 - `kept_by_block` skips pool-level key-image checks and forgives failed input verification (Cycle 31, H19/AA6)
- **What:** in `tx_memory_pool::add_tx`, a tx flagged `kept_by_block=true` (e.g. returning to the pool from a
  block popped during a reorg) (a) SKIPS the pool-level key-image-already-spent check (`tx_pool.cpp`:207, with an
  upstream `// TODO: Investigate why not?`), and (b) if its `check_tx_inputs` FAILS, is added to the pool anyway
  with `tvc.m_verifivation_impossible=true` (`tx_pool.cpp`:233-270) rather than rejected; its key images are still
  inserted into the pool table.
- **Why NOT a bug (no inflation / no double-spend reaches the chain):** these relaxations are POOL-level only.
  When such a tx is later pulled into a block, `handle_block_to_main_chain` runs the full 3-arg `check_tx_inputs`
  (`blockchain.cpp`:4245, no kept_by_block forgiveness) including the against-chain double-spend check
  (`have_tx_keyimg_as_spent` :3488), and `m_db->add_block` throws `KEY_IMAGE_EXISTS` on any in-block duplicate.
  So two pool txs sharing a key image cannot both be mined; an actually-invalid forgiven tx is rejected at
  block-add (outside the compiled-checkpoint zone). The relaxation only affects what transiently sits in the
  mempool, not what consensus accepts.
- **Why record:** the explicit upstream TODO marks the pool-KI skip as not-fully-understood; a future change that
  trusted pool membership as a consensus signal (rather than re-validating at block-add) could turn this into a
  real gap. Defense-in-depth: re-checking key images even for kept_by_block (or documenting why it is safe to
  skip) would close the TODO. Low priority.
