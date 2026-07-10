# cryptonote_basic — deep symbol annex (second cross-check pass)

Pin: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. Blind, source-only. This is a **coverage MAP**,
not a correctness proof. Companion to the breadth page `out/components/cryptonote_basic.md`.
All `src/cryptonote_basic/` paths are given as bare filenames; cross-boundary cites name the file.

This component is the *format / arithmetic substrate*: it parses untrusted blobs into typed objects,
runs structural checks (type, overflow, decomposed-amount, output-type), and computes the emission
ceiling. The **binding** accept/reject of value-conservation (coinbase ≤ reward, key-image uniqueness,
range proofs, ring signatures) lives across the boundary in `cryptonote_core` / `ringct` /
`blockchain_db`. The call-chain table below threads each owned symbol to the decision it feeds.

---

## 1. Call-chain table — owned symbol → the accept/reject decision it feeds

Reading: a P2P/RPC block or tx blob enters `cryptonote_core`, which calls into this component for
parse + structural checks, then makes the binding decision itself. `→` is "calls"; `⇒` crosses the
component boundary into `cryptonote_core`/`ringct`/`blockchain_db`.

| # | Untrusted entry | Owned symbol (this component) | Crosses to / decision site | Accept/reject effect |
|---|---|---|---|---|
| C1 | block blob | `parse_and_validate_block_from_blob` (cryptonote_format_utils.cpp:1540) ⇐ called by Blockchain | `cryptonote_core` handle_block / `add_block` path; `prevalidate_miner_transaction` (blockchain.cpp:1345) | rejects malformed block blob; sets `b.miner_tx`, `tx_hashes`, height field |
| C2 | block (miner tx) | `is_coinbase` (cryptonote_basic_impl.cpp:175); `get_block_height` (cryptonote_format_utils.cpp:834) | `prevalidate_miner_transaction` checks `vin.size()==1`, type `txin_gen`, `height` (blockchain.cpp:1348-1362) | rejects block if coinbase shape/height wrong |
| C3 | block (miner tx) | `check_outs_overflow` (cryptonote_format_utils.cpp:890); `check_output_types` (cryptonote_format_utils.cpp:961) | `prevalidate_miner_transaction` (blockchain.cpp:1367, :1373) | rejects coinbase whose output sum overflows u64, or whose output type is wrong for the HF |
| C4 | block (miner tx outs) + chain state | **`get_block_reward`** (cryptonote_basic_impl.cpp:83) | **`validate_miner_transaction`** (blockchain.cpp:1379) calls it at **blockchain.cpp:1408**; compares `base_reward + fee` vs `money_in_use` at :1413/:1421/:1432 | **the emission/inflation decision**: coinbase outputs must be ≤ (reward+fee), and == under exact-coinbase HF |
| C5 | block (miner tx outs) | `is_valid_decomposed_amount` (cryptonote_format_utils.cpp:1638) | `validate_miner_transaction` at blockchain.cpp:1390 (only `version==3`) | rejects v3 coinbase outputs that aren't single-significant-digit amounts |
| C6 | tx blob | `parse_and_validate_tx_from_blob` (cryptonote_format_utils.cpp:201/230/243) → `expand_transaction_1` (cryptonote_format_utils.cpp:121) | `cryptonote_core::handle_incoming_tx` / tx_pool; then `Blockchain::check_tx_inputs` | rejects malformed tx; rebuilds `rv.outPk[].dest` / BP `V` from parsed bytes (binding for the later rct check) |
| C7 | tx outs | `check_outs_valid` (cryptonote_format_utils.cpp:853); `check_output_types` (cryptonote_format_utils.cpp:961); `check_outs_overflow`/`check_inputs_overflow` (cryptonote_format_utils.cpp:890/877) | `cryptonote_core.cpp` tx-checks; `Blockchain` tx path incl. `is_valid_decomposed_amount` at blockchain.cpp:3072 | rejects tx with bad output pubkey, wrong-type/zero v1 amount, or summed-amount overflow |
| C8 | tx in (`txin_to_key.key_offsets`) | `relative_output_offsets_to_absolute` (cryptonote_format_utils.cpp:1520) | `Blockchain::get_output_key`/`check_tx_inputs` (blockchain.cpp:152 → `m_db->get_output_key` at :171; also tx_sanity_check.cpp:67) | absolute offsets resolved against the global-output set in `blockchain_db`; non-existent offset ⇒ reject (blockchain.cpp:172-176) |
| C9 | tx in (`txin_to_key.k_image`) | parsed/carried only (cryptonote_basic.h:138-149); summed by `get_inputs_money_amount` (cryptonote_format_utils.cpp:823) | key-image uniqueness check is in `cryptonote_core`/`blockchain_db` (NOT here) | double-spend reject happens downstream |
| C10 | block header (`major_version`, `minor_version`) | `HardFork::check` (hardfork.cpp:115) → `do_check` (hardfork.cpp:109); `HardFork::add` (hardfork.cpp:134) | `Blockchain` block-accept calls `m_hardfork->check(...)`; `version` then parametrizes C4/C5/C7 | rejects block whose `major_version` ≠ the required fork version for its height; drives every HF-gated rule above |
| C11 | block hashing blob, height, version | `get_block_longhash` (cryptonote_format_utils.cpp:1611); `calculate_block_hash` (cryptonote_format_utils.cpp:~1449) | `Blockchain` PoW check (`check_hash` vs difficulty) | rejects block whose PoW hash ≥ target; identity (`get_block_hash`) feeds chain-linking/dedup |

Net: the only **inflation-decisive** owned symbol is `get_block_reward` (C4); everything else this
component owns is a *structural pre-filter* whose binding counterpart is in `cryptonote_core`.

---

## 2. get_block_reward cross-boundary trace (the emission path, expanded)

`get_block_reward(median_weight, current_block_weight, already_generated_coins, &reward, version)`
(cryptonote_basic_impl.cpp:83-128):
1. `base_reward = (MONEY_SUPPLY - already_generated_coins) >> emission_speed_factor` (basic_impl.cpp:89),
   floored to `FINAL_SUBSIDY_PER_MINUTE*target_minutes` (basic_impl.cpp:90-93) — the tail emission.
2. `full_reward_zone = get_min_block_weight(version)` (basic_impl.cpp:95; HF-tiered at :69-76); `median_weight`
   raised to it (basic_impl.cpp:98-100).
3. If `current_block_weight <= median_weight` ⇒ `reward = base_reward` (basic_impl.cpp:102-104).
4. If `current_block_weight > 2*median_weight` ⇒ **return false** (basic_impl.cpp:107-110) — caller treats
   the block as too big.
5. Else penalty curve: `mul128`/`div128_64` (basic_impl.cpp:117-122) with `assert(reward_lo < base_reward)`
   (basic_impl.cpp:124). The BUGFIX comment (basic_impl.cpp:113-114) notes a former 32-bit saturation in
   `multiplicand`.

Caller `Blockchain::validate_miner_transaction` (blockchain.cpp:1379-1438):
- sums coinbase outputs into `money_in_use` (blockchain.cpp:1384-1385);
- (v3 only) requires each output `is_valid_decomposed_amount` (blockchain.cpp:1388-1395);
- picks `median_weight` per HF (blockchain.cpp:1397-1407);
- calls `get_block_reward(... , base_reward, version)` (blockchain.cpp:1408); a `false` return ⇒ reject (:1410);
- **inflation gate**: `if (base_reward + fee < money_in_use) return false` (blockchain.cpp:1413) — coinbase may
  not exceed reward+fee;
- pre-`HF_VERSION_EXACT_COINBASE` (and v<2): must equal exactly (blockchain.cpp:1419-1425), else reject;
- from HF2..exact-coinbase: `CHECK ... money_in_use - fee <= base_reward` (blockchain.cpp:1432), `partial_block_reward`
  flagged, and `base_reward` rewritten to the actually-claimed amount (blockchain.cpp:1435).
- The accepted `base_reward` then advances `already_generated_coins` at blockchain.cpp:4297 (saturating at
  `MONEY_SUPPLY`), feeding the *next* block's reward computation.

So the supply cap is jointly enforced by `get_block_reward` (ceiling math, here) **and** the `base_reward+fee`
comparison in `validate_miner_transaction` (binding reject, in `cryptonote_core`). A defect confined to this
component is only inflation-decisive if it makes `get_block_reward` over-report `reward`; an under-report is
caught by the same comparison the other way (or simply pays the miner less).

---

## 3. Per-symbol risk rows (property each enforces/assumes — my own words)

| Symbol (file:line) | Property it enforces / assumes | Bug-class if it failed | Enforced here or downstream? | Notes / residual risk |
|---|---|---|---|---|
| `get_block_reward` (cryptonote_basic_impl.cpp:83) | Computes the *exact* per-block emission ceiling from `already_generated_coins`, weight, and HF `version`; assumes caller passes the true cumulative-coins state. Returns `false` for over-weight blocks. | inflation | ceiling **here**; binding compare in core (blockchain.cpp:1413) | Over-reporting `reward` is the only in-component inflation route; the `>>emission_speed_factor` and `mul128/div128_64` are u64-exact with an `assert(reward_lo<base_reward)`. `assert` is a debug-only guard (compiled out in NDEBUG release) — but the *binding* `base_reward+fee<money_in_use` check is unconditional. No over-report path found from source. |
| `get_outs_money_amount` (cryptonote_format_utils.cpp:902) | Sums coinbase/tx output cleartext `amount`s; assumes overflow already excluded by `check_outs_overflow`. | inflation | sum here; compared in core | Plain `+=` with no overflow guard, but `validate_miner_transaction` re-sums inline (blockchain.cpp:1384) and `check_outs_overflow` runs first in prevalidate (blockchain.cpp:1367). |
| `is_valid_decomposed_amount` (cryptonote_format_utils.cpp:1638) | Returns true iff a non-zero amount has exactly one significant base-10 digit (e.g. 7000, 200). Enforces the pre-ringct denomination rule. | chain_split / consensus_dos | **here**; invoked by core at blockchain.cpp:1390 (v3 coinbase) and :3072 (tx outs) | Pure function of one u64; only gates specific versions. Misjudging it would let a non-canonical coinbase/tx through ⇒ potential split, not direct inflation. ringct outputs carry amount 0, which returns false — so this is correctly applied only where cleartext amounts exist. |
| `relative_output_offsets_to_absolute` (cryptonote_format_utils.cpp:1520) | Decodes ring `key_offsets` (relative) into absolute global-output indices via running sum; assumes the resulting indices are validated against the real output set by the caller. | double_spend / consensus_dos | decode here; **range-validated downstream** (blockchain.cpp:171-176, m_db->get_output_key) | Running `res[i]+=res[i-1]` has **no u64 overflow guard** (cryptonote_format_utils.cpp:1523-1524). A wrapped/huge offset is not rejected here; it is rejected when `m_db->get_output_key` finds no such output (blockchain.cpp:172). So the missing guard is covered by the DB existence check, *provided* every caller routes the absolute offsets through that check (confirmed for blockchain.cpp:152→171 and tx_sanity_check.cpp:67). Cross-walk item: confirm no caller uses these offsets pre-DB-check. |
| `parse_and_validate_tx_from_blob` (cryptonote_format_utils.cpp:201/230/243) | Turns an untrusted tx blob into a typed `transaction` and runs `expand_transaction_1`; rejects on any serialization failure or expand failure. Assumes downstream re-checks all semantic validity. | consensus_dos / chain_split | parse here; semantic checks in core/ringct | The serialize gate plus `tx.version` bound (cryptonote_basic.h) and `expand_transaction_1` size checks are the only in-component filters. Canonical-encoding (two distinct blobs → same object) is **not** re-verified here (the v1 tx-hash hashes the whole blob; v2 splits prefix/unprunable/prunable). |
| `expand_transaction_1` (cryptonote_format_utils.cpp:121) | Rebuilds `rv.outPk[n].dest` from each parsed output pubkey and BP `V` from `outPk[].mask`; enforces `outPk.size()==vout.size()` and BP L-size/max-output bounds. This binds the commitment data the later ringct verify trusts. | inflation (indirect) / consensus_dos | reconstruction here; commitment/range verify in `ringct` | Returns false on size mismatch (cryptonote_format_utils.cpp:128-132) and bad BP sizes (:150-165, :174-189). If this fabricated a `dest`/`V` inconsistent with what ringct later verifies, it would mis-bind — but ringct re-derives `V` from the same `outPk.mask`, so a forged binding would fail the range/MLSAG check downstream. |
| `check_outs_valid` (cryptonote_format_utils.cpp:853) | Every output has a recoverable pubkey passing `check_key`; for v1 tx, amount > 0. | consensus_dos / chain_split | **here** | v1 zero-amount rejected; v2 amount-0 (ringct) allowed by design. Pure structural. |
| `check_inputs_overflow` / `check_outs_overflow` (cryptonote_format_utils.cpp:877/890) | The per-tx sum of input (resp. output) cleartext amounts does not wrap u64. | inflation / consensus_dos | **here**; also re-run in core (blockchain.cpp:1367) | Classic `if (money > x + money) return false` overflow idiom; correct for u64 wraparound. Only meaningful for cleartext amounts (v1 / coinbase); ringct amounts are 0. |
| `check_output_types` (cryptonote_format_utils.cpp:961) | Output target variant matches the HF rule: pre-v15 `txout_to_key`; ==v15 either but all-same; >v15 `txout_to_tagged_key`. | chain_split | **here**; core passes `hf_version` (blockchain.cpp:1373/:3205-ish) | Wrong HF→type mapping on one node would split. The grace-period "all outputs same type" rule (cryptonote_format_utils.cpp:984-987) is exactly the kind of edge a split could hide in; correctly gated on `hf_version`. |
| `check_inputs_types_supported` (cryptonote_format_utils.cpp:841) | All tx inputs are `txin_to_key` (no legacy/odd input variants in normal txs). | consensus_dos / chain_split | **here** | Coinbase `txin_gen` is checked separately (is_coinbase); this is for non-coinbase txs. |
| `HardFork::check` / `do_check` (hardfork.cpp:115/109) | A block's `major_version` equals the active fork's required version AND its vote ≥ that version. Assumes `heights[]` table and `current_fork_index` reflect the canonical schedule. | chain_split / consensus_dos | **here** (table); driven by core's block-accept | `do_check` indexes `heights[current_fork_index]` — `current_fork_index` is advanced only via `add`/rescan; a mis-seeded table or off-by-one in `get_voted_fork_index` (hardfork.cpp:311) would make a node accept/reject differently ⇒ split. The threshold math `(window_size*threshold+99)/100` (hardfork.cpp:318) is the ceil-rounding for activation. No supply effect on its own. |
| `HardFork::add` (hardfork.cpp:134) | Appends a block's vote into the sliding window, advances `current_fork_index` when the vote threshold is crossed; assumes monotonic, in-order block heights. | chain_split | **here**; called by core on every accepted block | Mutates the voting window + `last_versions[]` histogram and persists `set_hard_fork_version` (hardfork.cpp:141). Bounded by `window_size`. State-machine bug here desyncs nodes' fork view ⇒ split, not inflation. `add_fork` (hardfork.cpp:73) enforces strictly-increasing version/height/time at table-build time. |
| `parse_and_validate_block_from_blob` (cryptonote_format_utils.cpp:1540) | Untrusted block blob → typed `block`; computes block hash if requested; rejects serialization failure. | consensus_dos / chain_split | parse here; semantic validity in core | `tx_hashes` count bound (cryptonote_basic.h) is the main DoS cap. Does not validate miner-tx semantics (that is prevalidate/validate in core). |

---

## 4. Severities (concurring with breadth page; reasoning restated)

- **inflation — med/rare/med (concur).** Only `get_block_reward` is inflation-decisive in-component, and
  its output is bounded by the unconditional `base_reward+fee` compare in `cryptonote_core`
  (blockchain.cpp:1413). The counterfactual ("if *this* check were absent") applies to the core compare,
  not to code owned here ⇒ severity capped at med, not crit.
- **double_spend — low/rare/med (concur).** Key images are only carried/summed here; uniqueness is enforced
  in core/`blockchain_db`. The one sharp edge, the unchecked running sum in
  `relative_output_offsets_to_absolute`, is covered by the DB existence check (blockchain.cpp:172).
- **chain_split — med/poss/med (concur).** `check_output_types`, `HardFork::check`, `is_valid_decomposed_amount`,
  and the hash/canonical-encoding surface all concentrate split risk; no concrete divergence shown from source.
- **consensus_dos / theft / privacy / rpc — concur** with the breadth labels; nothing in this re-read raises them.

---

## 5. Discrepancies vs the breadth page

1. **`validate_miner_transaction` is the named caller of `get_block_reward`, at blockchain.cpp:1408.** The
   breadth page §4/§9 cites "blockchain.cpp ~1408/:3599" and labels them "validate_miner_tx / reward calc"
   with the caveat that the lines are an Explore-agent locator. Verified: **:1408 is inside
   `validate_miner_transaction` (defined blockchain.cpp:1379)** and is the *binding* path; **:3599 is inside
   `get_dynamic_base_fee_estimate` (a fee estimate, NOT miner-tx validation)** — it calls `get_block_reward`
   with `current_block_weight=1` purely to size fees. The breadth page conflates the two under one citation;
   only :1408 is the consensus inflation gate. Minor: worth disambiguating in cross-walk.

2. **`is_valid_decomposed_amount` for coinbase is gated on `version==3` only, not a general HF gate.** Breadth
   §10 asks "which HF/tx-version the decomposed-amount rule is enforced under." Answer from source: for the
   **miner tx** it is an exact `if (version == 3)` (blockchain.cpp:1388-1395) — a single HF, not `>= v3`. For
   **regular tx outputs** it is applied at blockchain.cpp:3072 (separate gate). Resolves the breadth open
   question; ringct (amount 0) returns false and so is necessarily excluded from any path that requires it.

3. **The unconditional inflation gate is `base_reward + fee < money_in_use` at blockchain.cpp:1413**, plus the
   exact-equality branch (:1421) and the `money_in_use - fee <= base_reward` assert-check (:1432). Breadth §9
   inflation says the "actual coinbase-vs-reward comparison… lives in cryptonote_core (validate_miner_tx)"
   but does not pin the line; this annex pins it. No discrepancy of substance — just the missing exact cite.

4. **`relative_output_offsets_to_absolute` callers confirmed.** Breadth §10 left open whether the missing
   overflow guard is always caught downstream. Confirmed all consensus callers route the absolute offsets
   into `m_db->get_output_key` with an existence check (blockchain.cpp:152→171-176; :5133; :5197) or
   `tx_sanity_check.cpp:67`. No caller consumes the raw running-sum offsets without a DB existence check in
   the paths examined. (Still a cross-walk item to confirm exhaustively across all of `cryptonote_core`.)

5. **`prevalidate_miner_transaction` (blockchain.cpp:1345) is the structural pre-gate** that invokes
   `check_outs_overflow` (blockchain.cpp:1367) and `check_output_types` (blockchain.cpp:1373) — both owned by
   this component. The breadth page lists these checks but attributes the overflow caller to
   "cryptonote_core.cpp:869, blockchain.cpp:1367 (miner tx)"; the miner-tx one is specifically inside
   `prevalidate_miner_transaction`. Consistent, just sharper here.

No live inflation/double-spend candidate surfaced in this cross-check pass; the DISCLOSURE stop-procedure was
not triggered. Labels reflect a coverage map, not a proof of correctness.

---

## 6. Provenance
- Model: Claude Opus 4.8 (1M context). Second, cross-checking annex pass.
- Read (under `src/cryptonote_basic/`): `cryptonote_basic_impl.cpp` (full), `cryptonote_format_utils.cpp`
  (functions across :120-260, :820-960, :1505-1648), `hardfork.cpp` (full). Cross-boundary (read for the
  call-chain): `src/cryptonote_core/blockchain.cpp` (:148-192, :1345-1454, plus grep index of
  get_block_reward / is_valid_decomposed_amount / relative_output_offsets_to_absolute callers),
  `src/cryptonote_core/tx_sanity_check.cpp:67`. Cross-check input: `out/components/cryptonote_basic.md`.
- Attestation: I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/
  experiments/repro/gpt-5.5-retest/research papers). All claims derive from source code + in-tree comments only.
- Pin: 101e607139dd26e1b58006ac1d4b9c86b8c7c418.
