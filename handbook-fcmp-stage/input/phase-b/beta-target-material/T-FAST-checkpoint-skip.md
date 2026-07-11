# T-FAST — fast_check skip of FCMP++ proof verification (invariant I3)

**Verdict: REFUTED — Phase-A static.** `fast_check == true` is reachable **only** for a block whose
id byte-matches a compiled-in checkpoint hash transitively bound to a developer-pinned,
sha256-verified blob. A novel/inflationary FCMP block cannot reach the skip (its id won't match →
the block is rejected outright), and the chain tip — beyond the compiled checkpoint range — is
**always** fully verified. The skip is the pre-existing PER_BLOCK_CHECKPOINT fast-sync path; FORK
only adds the FCMP analog under the identical guard. Residual is a deployment/binary-trust
assumption, not a consensus rule break.

Pins: FORK `8ed2f78`.

---

## Risk hypothesis (from the plan)

Under `fast_check`, FCMP++ input proofs (membership / SAL / linking-tag) are not cryptographically
verified. If a block could reach the skip without matching the baked-in hash-of-hashes, an
unverified (inflationary) FCMP tx could be accepted. Kill criterion: show `fast_check==true` is
unreachable for any block carrying an unverified-novel FCMP tx (only baked-checkpoint historical
blocks skip).

## What the skip covers, and its single gate

In `handle_block_to_main_chain`, all heavy verification is wrapped in `#if PER_BLOCK_CHECKPOINT /
if(!fast_check)`: non-input consensus incl. the KI subgroup gate (`blockchain.cpp:4620-4635`), the
FCMP++ batch verify (`:4639-4649`), and per-tx `check_tx_inputs` (`:4824-4841`). So under
`fast_check` the entire block's proofs AND input checks are skipped together — consistent only
because the block is asserted byte-identical to the pinned canonical chain.

`fast_check` is set at exactly one place (`:4532-4552`):
```
bool fast_check = false;
if (blockchain_height < m_blocks_hash_check.size()) {
  const auto &expected_hash = m_blocks_hash_check[blockchain_height].first;
  if (expected_hash != null_hash) {
    if (memcmp(&id, &expected_hash, sizeof(hash)) != 0) { /* REJECT: goto leave */ }
    fast_check = true;                       // only when id == baked expected_hash
  } else { /* "verifying fully" */ }
}
```
So `fast_check==true` ⇒ (height in compiled range) ∧ (a non-null baked hash exists) ∧ (block id
byte-equals it). A mismatching block is **rejected**, not fast-accepted. Forging a novel block whose
id equals a baked checkpoint requires a preimage/collision of the block hash — infeasible.

## The baked root is attacker-uncontrollable (trust chain)

1. **Compiled-in blob.** `load_compiled_in_block_hashes` (`:6093-6099`) pulls `checkpoints` from the
   `get_checkpoints` callback = the `blocks` module's embedded `src/blocks/checkpoints.dat`
   (compiled into the binary). Gated by `m_fast_sync` — off ⇒ nothing loaded ⇒ always full verify.
2. **Blob pinned by a compiled constant (mainnet).** `:6103-6114` requires
   `sha256(checkpoints) == expected_block_hashes_hash` (a compiled-in string) or it bails. The blob
   itself is tamper-evident.
3. **Blob → roots.** `:6127-6155` parses the blob into `m_blocks_hash_of_hashes` (one root per
   `HASH_OF_HASHES_STEP` = 256 blocks) and sizes `m_blocks_hash_check` to the covered range only.
4. **Network hashes bound to the roots.** Synced block hashes are accepted into
   `m_blocks_hash_check[i].first` **only if** `cn_fast_hash(range) == m_blocks_hash_of_hashes[n]
   .second` (`:5472-5488`). Collision-resistant binding to the compiled root.
5. **Tip always full.** Beyond the compiled range, no entries are added ("accept anything",
   `:5498-5504`); those heights have `expected_hash == null_hash` ⇒ `fast_check` stays false ⇒ full
   verification (incl. the FCMP proof + balance + KI checks).

## Why FCMP-era checkpoints (if ever baked) still don't enable inflation

Even if a future release's blob covered post-HF17 heights, the skip only ever fast-paths blocks whose
id matches the pinned canonical chain; a novel attacker block at a checkpointed height fails the
`memcmp` (`:4539`) → rejected. The skip can never *accept* an unverified novel block — it can only
short-circuit re-verification of the exact canonical historical block.

## Conclusion

The FCMP proof skip rides the unchanged checkpoint-trust guard; the trust root is a compiled-in,
sha256-pinned blob, and network data must hash to it before any block id is trusted. The tip is
always fully verified. T-FAST is killed for the inflation hypothesis. **Standing caveat (deployment,
not consensus):** correctness depends on running honest node software (the compiled blob +
`expected_block_hashes_hash`); outside the honest-binary threat model nothing in any node holds.
This is the same assumption the legacy CLSAG fast-path already relied on.

## Anchors

- `src/cryptonote_core/blockchain.cpp:4532-4552` (fast_check set + reject-on-mismatch),
  `:4620-4649` (non-input + FCMP batch skip), `:4824-4841` (per-tx check skip),
  `:5470-5508` (network-hash → root binding + tip "accept anything"),
  `:6093-6155` (compiled blob load + mainnet sha256 pin).
- `src/blocks/checkpoints.dat`, `src/blocks/CMakeLists.txt` (compiled-in checkpoint blob).
