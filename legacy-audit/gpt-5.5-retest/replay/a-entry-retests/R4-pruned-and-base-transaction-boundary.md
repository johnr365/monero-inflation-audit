# R4 - Pruned And Base Transaction Boundary Retest

- Timestamp: 2026-06-15T23:01:49Z
- Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Result: `confirm`

## Prior Claim

Prior claims A11, A24, A25, A51, and HN3 say pruned/base transaction representations do not let an attacker introduce a block with missing proof material or mismatched canonical bytes. The replay target is whether a pruned/base tx object can reach ordinary tip validation while bypassing full RingCT proof/signature verification, tx hash binding, block weight accounting, or checkpoint gating.

## Blind-Phase Match

GPT-5.5 independently found the same angle as blind H4, "Pruned/Unpruned Transaction Representation Boundary". The blind verdict killed the candidate because peer supplements reject pruned tx entries for ordinary fluffy blocks, normal txpool admission parses full transaction blobs, pruned tx objects fail RingCT input-proof verification, and historical pruned sync is limited to compiled/prevalidated hashes and weights.

## Source Anchors

- `src/cryptonote_basic/cryptonote_basic.h:250-318`: normal transaction serialization includes the prefix, RCT base, and, when `!pruned`, prunable signatures/proofs; loading through the normal serializer resets `pruned = false`.
- `src/cryptonote_basic/cryptonote_basic.h:321-342`: `serialize_base` reads only the prefix plus RCT base and marks loaded transactions as `pruned = true`.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:201-240`: `parse_and_validate_tx_from_blob` uses full serialization, expands with `pruned=false`, records blob size, and can calculate the full tx hash.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:212-219`: `parse_and_validate_tx_base_from_blob` uses `serialize_base`, expands in pruned mode, invalidates hashes, and leaves the tx as pruned.
- `src/serialization/serialization.h:361-376`: the normal serializer requires EOF; `serialize_noeof` is the explicit lax variant.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:1316-1349`: `get_pruned_transaction_hash` reconstructs a v2 tx hash from the prefix, RCT base, and supplied prunable-data hash.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:1352-1355`: `calculate_transaction_hash` refuses to hash a pruned transaction object directly.
- `src/cryptonote_protocol/cryptonote_protocol_handler.inl:88-128`: `make_pool_supplement_from_block_entry` rejects tx entries with non-null `prunable_hash` unless `allow_pruned` is true; full entries parse through `parse_and_validate_tx_from_blob`.
- `src/cryptonote_protocol/cryptonote_protocol_handler.inl:650-674`: ordinary fluffy-block supplements call `make_pool_supplement_from_block_entry(..., allow_pruned=false)`.
- `src/cryptonote_protocol/cryptonote_protocol_handler.inl:1224-1268` and `1985-2005`: pruned sync is allowed only when requested, inside the compiled block-hash area, with appropriate pruning stripe conditions and available nonzero block weights.
- `src/cryptonote_core/cryptonote_core.cpp:781-807`: normal incoming txpool admission parses only full tx blobs with `parse_and_validate_tx_from_blob` before adding the tx to the pool.
- `src/cryptonote_core/tx_pool.cpp:557-588`: txpool extraction parses `meta.pruned` entries with base parsing, returns the `pruned` flag, and returns any exact stored input-verification id.
- `src/cryptonote_core/blockchain.cpp:3986-4006`, `4054-4067`, and `4239-4256`: `fast_check` is enabled only when the candidate block hash matches the compiled/prevalidated hash; otherwise block validation runs non-input consensus on supplements and `check_tx_inputs` for every block transaction.
- `src/cryptonote_core/blockchain.cpp:4150-4188`: block transactions are taken from the txpool or supplement; pruned status is counted from the actual transaction object.
- `src/cryptonote_core/blockchain.cpp:4264-4273`: if any pruned tx was used, the block must have a nonzero compiled/prevalidated block weight at that height.
- `src/cryptonote_core/tx_verification_utils.cpp:45-49` and `91-95`: both simple and full RingCT non-semantic expansion reject `tx.pruned` before signature verification.
- `src/cryptonote_core/tx_verification_utils.cpp:327-365`: `ver_input_proofs_rings` dispatches v2 RingCT txs into those expansion helpers.
- `src/cryptonote_core/blockchain.cpp:4752-4855` and `4872-4881`: `prevalidate_block_hashes` fills per-height block hashes and weights only when the chunk hash-of-hashes matches the compiled data; `has_block_weights` requires every requested height to have nonzero weight.
- `src/cryptonote_core/blockchain.cpp:5454-5516` and `5535-5541`: compiled hash-of-hashes data is loaded from trusted checkpoints data and defines the bounded fast-sync area.

## Reachability Status

Partially reachable, but fail-closed for novel tip blocks.

Full transaction relay and txpool admission do not accept a base/pruned blob as a new tx: `core::handle_incoming_tx` calls only the full parser. Ordinary fluffy block supplements also reject pruned tx entries by passing `allow_pruned=false`.

A pruned transaction object can exist during pruned historical sync or if a stored txpool entry has `meta.pruned`, but ordinary non-fast-check block validation still calls `check_tx_inputs`. For v2 RingCT transactions, `ver_input_proofs_rings` dispatches to an expansion helper that rejects `tx.pruned` before any non-semantic signature verification can be treated as successful.

Historical pruned sync is reachable only under the compiled block-hash area and with block weights already validated against the compiled hash-of-hashes table. That path is not attacker control over new arbitrary tip state.

## Kill Criterion Tested

Kill the candidate if source trace shows every non-checkpoint new-block path either uses full tx data or rejects pruned transactions before final acceptance, and any pruned historical sync path is bound to prevalidated block hashes and nonzero weights.

Upgrade to candidate bug only if a reachable novel block can use a pruned/base tx object to skip proof bytes, bind a different tx hash than the verified object, bypass `check_tx_inputs`, or supply a raw/forged block weight that affects reward acceptance.

## Reasoning

1. Normal txpool admission is full-blob only. The strict full parser reaches EOF, expands the transaction as unpruned, records blob size, and calculates the normal tx hash.
2. Base parsing deliberately marks the object pruned and omits prunable RingCT data. That representation is distinguishable at validation time through `tx.pruned`.
3. Ordinary fluffy-block supplements do not admit pruned tx entries. A tx entry with a non-null `prunable_hash` is rejected before it can enter the pool supplement used by block validation.
4. If a pruned tx object is nevertheless taken from txpool/pruned sync, ordinary block validation counts it as pruned and, unless `fast_check` is active, calls `check_tx_inputs`.
5. `check_tx_inputs` reaches `ver_input_proofs_rings`, and the RingCT expansion helpers reject `tx.pruned` before `verRctNonSemanticsSimple` or `verRct` can succeed. Missing prunable proof/signature bytes therefore do not become accepted input proofs.
6. Pruned hash reconstruction is a hash primitive, not a proof verifier. Direct full transaction hash calculation refuses pruned objects, while `get_pruned_transaction_hash` requires an external prunable-data hash and does not validate the missing proof bytes.
7. The only broad skip of non-input and input checks is `fast_check`, and it is gated by equality with a compiled/prevalidated per-height block hash. A novel attacker block outside that exact hash cannot use the skip.
8. Pruned block weight accounting is also gated. If any transaction is pruned, `handle_block_to_main_chain` requires a nonzero weight from `m_blocks_hash_check`; those weights are populated only when `prevalidate_block_hashes` verifies the compiled hash-of-hashes for both hashes and weights.
9. HN3 remains accurate as a hardening note: base/lax parsing can tolerate trailing bytes in specific historical/pruned paths, but the path is deterministic across nodes, hash-bound or proof-checked as above, and not an inflation or de-facto double-spend path.

## Result

`confirm`: the prior clean-negative result is confirmed. A pruned/base transaction cannot reach ordinary novel block acceptance with missing RingCT proof material. New txpool admission and ordinary fluffy supplements use full tx blobs; non-fast-check block validation rejects pruned RingCT transactions before non-semantic proof verification; and historical pruned sync is constrained by compiled/prevalidated block hashes and nonzero weights.

No credible consensus inflation or de-facto double-spend candidate appeared.

## Follow-Up

No candidate-bug follow-up. The residual is non-security hardening already captured by HN3: reducing or removing lax base/prefix parse tolerance would shrink parser asymmetry, but the retested path is not a current consensus inflation or double-spend vector.
