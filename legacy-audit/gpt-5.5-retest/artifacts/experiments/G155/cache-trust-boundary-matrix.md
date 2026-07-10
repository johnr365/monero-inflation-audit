# G155 Cache Trust Boundary Matrix

Source commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`

## Boundary

The cache-trust boundary is not one flag. It is a four-layer rule:

1. Pool admission metadata can retain a transaction and accelerate repeated checks.
2. Non-input consensus markers are trusted only for the same hard-fork version.
3. Input-verification IDs are trusted only after current-chain input preconditions rebuild the dereferenced ring.
4. Chain transition paths clear in-memory lookup caches and force revalidation on hard-fork changes.

This means cache state may skip repeated work only after the consensus state that could change spendability is already rechecked.

## Matrix

| Carrier | Stored where | What it can skip | Trust preconditions | State-transition handling | Inflation/double-spend result |
| --- | --- | --- | --- | --- | --- |
| `valid_input_verification_id` | Txpool metadata from `add_tx()` / `take_tx()` and popped or returned pool transactions | Ring-signature proof recomputation for the same full transaction hash plus dereferenced mix ring | `Blockchain::check_tx_inputs()` first checks current hard fork, ring size/version routing, sorted inputs, DB spent-key state, current output lookup/unlock, and output age; then recomputes `make_input_verification_id(get_transaction_hash(tx), pubkeys)` | Chain increment/decrement clear txpool input and parsed caches; stale verID mismatches fall back to proof verification | Killed. It cannot skip spent-key, missing-output, locked-output, too-young-output, hard-fork, or changed-ring rejection. |
| `nic_verified_hf_version` on single tx or pool supplement | Txpool `add_tx()` parameter and mutable `pool_supplement` marker | Non-input consensus checks for the same hard-fork version | Single tx skip requires `version == nic_verified_hf_version`; supplement skip requires `ps.nic_verified_hf_version == hf_version`; external supplements initialize as unverified | Hard-fork changes call txpool validation and re-add transactions with `nic_verified_hf_version = 0` | Killed. It is version scoped and cannot carry an old semantic acceptance across a hard-fork change. |
| `kept_by_block` | Derived from `relay_method::block` in txpool admission | Pool policy checks: fee threshold, tx-extra size, unlock-time policy, pool-local key-image rejection; can retain failed-current-input transactions | Only affects pool retention. Candidate block inclusion still calls `Blockchain::check_tx_inputs()` and later fee, reward, and DB insertion gates | Returned failed-block and popped-block transactions may be re-added as kept-by-block, but later block inclusion takes them from pool and rechecks current-chain inputs | Killed. It is not consensus evidence and does not weaken final block admission. |
| `m_input_cache`, `m_parsed_tx_cache`, `m_scan_table`, longhash cache | In-memory txpool and blockchain caches | Repeated parsing, input-check result lookup, output-key bulk lookup, block longhash work | Block admission uses `Blockchain::check_tx_inputs()` and DB-backed output lookup; scan-table misses or partial rows fall back to DB and missing rows reject | `on_blockchain_inc()` and `on_blockchain_dec()` clear txpool caches; block add/pop/cleanup clear scan and longhash tables | Killed. Chain changes do not leave a stale cache that can become consensus truth. |

## Transition Checks

| Transition | Cache state carried | Required recheck before acceptance | Verdict |
| --- | --- | --- | --- |
| Normal mempool to block | Txpool blob and `valid_input_verification_id` from `take_tx()` | Existing txid absence, current input gates, verID recomputation, fee summary, miner reward, DB insertion | Closed. |
| Popped block to pool | Locally computed verID and same-version NIC marker for accepted non-pruned txs | Later block inclusion rechecks current-chain inputs; hard-fork-version change triggers txpool validation | Closed. |
| Failed candidate block return to pool | Prior pool verID and same candidate hard-fork NIC marker for transactions actually taken from pool | The failed block is not committed; later inclusion repeats current-chain input gates | Closed. |
| Hard-fork change | Pool transactions are removed and re-added | `nic_verified_hf_version = 0` forces non-input consensus under the new version | Closed. |
| Alternative-chain switch | Blocks are replayed through main-chain block handling | Pop/add paths clear caches and re-enter normal validation | Closed. |

## Remaining Uncovered Transition

No new consensus-risk transition was identified. The useful future regression target is hardening-only: preserve tests or review checks that assert `kept_by_block` remains a pool-retention flag and that verID hits occur only after current-chain lookup and hard-fork gates.
