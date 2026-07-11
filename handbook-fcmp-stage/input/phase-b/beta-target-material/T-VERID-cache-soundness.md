# T-VERID — VerID cache short-circuit soundness + domain separation

**Verdict: REFUTED — Phase-A static.** The verification-ID cache cannot skip a tx whose proof
wasn't actually verified against the resolved tree root. Every cache HIT requires a **fresh
recompute == stored token, byte-for-byte**, where the recompute uses the **freshly-resolved current**
tree root; on any mismatch the token is nulled and full verification runs; the token is only ever set
**after** successful input verification. Domains are distinct and non-prefixing, and the
domain-selecting type is committed in `tx_hash`. No skip-without-verify, no aliasing, no
stale-root reorg seed.

Pins: FORK `8ed2f78`.

---

## Risk hypothesis (from the plan)

If a "valid" verID could be returned for a tx whose balance/semantics/proof never ran, or if
`HASH_KEY_TXHASH_AND_TREE_ROOT` aliases/prefixes `HASH_KEY_TXHASH_AND_MIXRING`, a spend proof could
satisfy another tx's check → double-spend / skipped-verification inflation. Kill criterion: show
every cache HIT requires a fresh recompute == stored, with the stored value only ever set post-verify
against the resolved root.

## Domain separation (no aliasing)

`cryptonote_config.h:298-299`: `HASH_KEY_TXHASH_AND_MIXRING = "txhash_and_mixring"` (legacy/ring),
`HASH_KEY_TXHASH_AND_TREE_ROOT = "txhash_and_tree_root"` (FCMP). Both share the prefix
`"txhash_and_"` (11 bytes) then diverge: byte 11 is `'m'` vs `'t'`. Neither is a prefix of the
other, and they differ at a fixed offset before any attacker-influenced bytes, so
`domain_A ‖ … ≠ domain_B ‖ …` always. The variant is selected by `is_rct_fcmp(tx.rct_signatures
.type)` (`tx_verification_utils.cpp:758`), and `tx.rct_signatures.type` is committed in
`get_transaction_hash(tx) = tx_hash`, which is itself hashed into the verID. So the domain is
type-bound and unspoofable.

FCMP verID = `H("txhash_and_tree_root" ‖ tx_hash ‖ dereferenced_fcmp_root)`
(`make_input_verification_id`, `tx_verification_utils.cpp:735-752`). `tx_hash` binds the entire tx
including the prunable FCMP proof bytes, pseudoOuts and key images; the tree root binds the
membership reference data. These two together are the complete set of inputs to FCMP input
verification — nothing verified is left uncommitted.

## Fresh-recompute / compare / null / populate (blockchain.cpp:3922-3998)

1. **Root freshly resolved (3922-3935):** for an FCMP tx, `ref_tree_root` is read from the **current
   DB** via `get_fcmp_tx_tree_root(m_db, tx, ref_tree_root)`, which "enforces that the ref block is
   in the chain." It is NOT carried inside the token. If the tx's `reference_block` is no longer in
   the chain (reorg/orphan), resolution fails → `return false` (no skip, no accept).
2. **Cache HIT requires byte-exact fresh recompute (3946-3955):** only if a token was passed in
   (`valid_input_verification_id_inout != null_hash`) is `calculated_input_verification_id =
   make_input_verification_id(tx, pubkeys, ref_tree_root)` computed fresh; `return true` (skip) is
   reached **only** when `calculated == stored` byte-for-byte (`:3951-3954`).
3. **Mismatch → null → full verify (3956-3991):** any mismatch logs "perhaps a reorg," nulls the
   token (`:3961`), and falls through to the real proof check (`ver_input_proofs_fcmps`,
   `:3978-3986`). A stale or foreign token can never cause a skip — at worst it forces full work.
4. **Populate-after-verify (3993-3996):** this line is reached only after input proofs passed (no
   early `return false`). The stored token = verID against the **same** freshly-resolved root just
   verified against. Set post-verify, never pre-verify.

## Reorg stale-root residual — closed

Because the recompute (`:3949`) uses the freshly-resolved current root, a HIT means the
current-root-derived verID equals the stored token, which (collision-resistance of `get_blob_hash`/
Keccak) implies the current resolved root **equals** the root the proof was verified against (and the
tx, incl. proof, is identical). So a skip can never use a root the proof wasn't verified against. A
reorg either (a) changes the resolved root → fresh recompute mismatches → full verify, or (b)
orphans the reference_block → `get_fcmp_tx_tree_root` fails → reject. Either way fail-closed.

## Conclusion

The verID cache is a pure optimization with a fail-closed gate: skip ⇔ a byte-identical
fresh recompute against current chain state, and tokens are minted only after a real verify. No path
returns "valid" for an unverified tx; no domain aliasing; no stale-root replay. T-VERID killed.

## Anchors

- `src/cryptonote_config.h:298-299` — the two domain strings.
- `src/cryptonote_core/tx_verification_utils.cpp:715-733` (ring variant), `:735-752` (FCMP variant),
  `:754-762` (type-bound dispatch).
- `src/cryptonote_core/blockchain.cpp:3922-3935` (fresh root resolve), `:3946-3962` (recompute /
  compare / null-on-mismatch), `:3993-3996` (populate-after-verify), `:3981` (`ver_input_proofs_fcmps`
  full path).
