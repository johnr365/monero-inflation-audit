# Blind Hypotheses

Maintain separate sections for:

- `open`
- `killed`
- `promising`
- `candidate bug`
- `out of scope`

Do not delete killed ideas; post-seal comparison needs the negative coverage.

## killed

### H1 - Batched Bulletproof/Bulletproof+ Amount Count Mismatch

- Invariant at risk: every hidden output amount must be range-proved exactly once, and every verified commitment must correspond to the transaction output commitment accepted by consensus.
- Disagreement pair: prunable RingCT serialization initially permits proof capacity greater than the output count, while semantic RingCT verification requires exact equality between the transaction output commitments and the commitments counted by the Bulletproof/Bulletproof+ verifier.
- Reachability path: reachable for v2 transactions in block validation. `Blockchain::add_new_block` calls `ver_non_input_consensus(extra_block_txs, tvc, hf_version)` before input checks; `ver_non_input_consensus_templated` calls `core::check_tx_semantic`, `Blockchain::check_tx_outputs`, and then `ver_mixed_rct_semantics`; Bulletproof, Bulletproof2, CLSAG, and BulletproofPlus types are routed into batched `rct::verRctSemanticsSimple`.
- Source anchors:
  - `src/ringct/rctTypes.h`: `rctSigPrunable::serialize_rctsig_prunable` rejects `nbp > outputs` and rejects total proof max capacity below `outputs`, but this is only a capacity gate.
  - `src/ringct/rctTypes.cpp`: `n_bulletproof_amounts` and `n_bulletproof_plus_amounts` count `proof.V.size()` exactly, while max-count helpers use `L/R` size only.
  - `src/cryptonote_basic/cryptonote_format_utils.cpp`: `expand_transaction_1` requires `rv.outPk.size() == tx.vout.size()`, requires exactly one Bulletproof/Bulletproof+ object, checks enough max capacity, then reconstructs `proof.V[i] = scalarmultKey(rv.outPk[i].mask, INV_EIGHT)` for every output.
  - `src/cryptonote_core/tx_verification_utils.cpp`: canonical layout rejects proof vectors whose size is not exactly one and rejects empty or too-large `proof.V`; `ver_mixed_rct_semantics` batches only after this gate.
  - `src/ringct/rctSigs.cpp`: `verRctSemanticsSimple` requires `rv.outPk.size() == n_bulletproof_amounts(rv.p.bulletproofs)` or `rv.outPk.size() == n_bulletproof_plus_amounts(rv.p.bulletproofs_plus)` before sum checks and batch verification.
  - `src/ringct/bulletproofs.cc` and `src/ringct/bulletproofs_plus.cc`: batch verification derives proof dimensions from `proof.V.size()` and uses each `proof.V[j]` in the multiexponent equation.
- Predicted failure mode tested: malformed proof grouping passes deserialization and batched verification while `rv.outPk.size()` and the proof amount count disagree.
- Kill criteria: prove exact equality between `outPk.size()` and the amount count derived from all proofs, and prove the verifier binds its `V` commitments to `outPk`.
- Minimum evidence: source-level proof that no accepted path leaves an `outPk` commitment outside the verifier-bound `V` set.
- Evidence:
  - Serialized Bulletproof/Bulletproof+ objects do not carry `V`; both structs comment out `FIELD(V)`.
  - Full transaction parsing reconstructs `V` from `outPk.mask` for each output before hashes/validation are used.
  - Consensus semantic verification rejects if `outPk.size()` differs from the exact `proof.V.size()` total.
  - Canonical layout permits only one proof object for these transaction types, so multi-proof packing cannot hide extra or missing commitments.
  - The proof verifier hashes and verifies the reconstructed `proof.V` vector and includes every `proof.V[j]` in verification equations.
- Verdict: killed. The apparent capacity-vs-exact-count disagreement is fail-closed by parse-time `V` reconstruction plus semantic exact-count checks before batch verification. No experiment was needed.
- Replayable evidence package:
  - Re-run `git -C gpt-5.5-retest/source/monero-clean rev-parse HEAD` and confirm `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
  - Inspect the anchors above, especially `expand_transaction_1`, `is_canonical_bulletproof_layout`, `is_canonical_bulletproof_plus_layout`, `ver_mixed_rct_semantics`, `verRctSemanticsSimple`, and the Bulletproof/Bulletproof+ verifier loops over `proof.V`.
  - Expected replay result: any mutation with missing or extra range-proof commitments either fails parse/expand/canonical layout or fails semantic equality before block acceptance.

### H2 - Input Verification Cache Binds Different Object Than Signature Verification

- Invariant at risk: cached input-proof success must only apply to the exact transaction and exact referenced ring material that was previously verified.
- Disagreement pair: cache key construction in `make_input_verification_id` versus signature verification inputs after `expand_transaction_2` and `ver_input_proofs_rings`.
- Reachability path: reachable for txs pulled from the tx pool during block validation and for txs returned to the pool from popped blocks. `Blockchain::handle_block_to_main_chain` obtains `valid_input_verification_id` from `tx_memory_pool::take_tx`, rebuilds `pubkeys` with `check_tx_input`, and `Blockchain::check_tx_inputs` may skip `ver_input_proofs_rings` only if `make_input_verification_id(get_transaction_hash(tx), pubkeys)` matches the stored ID.
- Source anchors:
  - `src/cryptonote_core/tx_verification_utils.cpp`: `ver_input_proofs_rings` restricts the cache to tx version <= 2 and RCT type <= `RCTTypeBulletproofPlus`; it routes full/simple/Bulletproof/CLSAG/Bulletproof+ txs into expansion and non-semantic verification.
  - `src/cryptonote_core/tx_verification_utils.cpp`: `make_input_verification_id` domain-separates the ID, writes the transaction hash, serializes the dereferenced mix ring, and hashes that blob.
  - `src/cryptonote_core/blockchain.cpp`: `Blockchain::check_tx_inputs` enforces current hard-fork tx version, key-image spent state, ring size rules, sorted inputs, DB output dereference, and minimum output age before the cache-hit branch.
  - `src/cryptonote_core/blockchain.cpp`: `Blockchain::expand_transaction_2` reconstructs `rv.message` from the prefix hash, `rv.mixRing` from the dereferenced DB pubkeys, and CLSAG/MLSAG key images from `tx.vin`.
  - `src/cryptonote_basic/cryptonote_format_utils.cpp`: `get_transaction_hash` for v2 txs hashes the prefix hash, the unprunable RCT base blob, and the prunable RCT hash.
  - `src/ringct/rctTypes.h`: RCT base serialization includes type, fee, ecdh info, output commitments, and simple pseudo-outs; prunable serialization includes range proofs, MG/CLSAG signature material, and Bulletproof/CLSAG/Bulletproof+ pseudo-outs with input/output/mixin-sized exact layout.
  - `src/ringct/rctSigs.cpp`: `get_pre_mlsag_hash` uses `rv.message`, serialized RCT base data, prunable proof material, `rv.outPk`, and the reconstructed mix ring; `verRctNonSemanticsSimple` verifies each CLSAG/MLSAG against the reconstructed `mixRing` and pseudo-outs.
  - `src/cryptonote_core/tx_pool.cpp`: `add_tx` stores `meta.valid_input_verification_id` only after `check_tx_inputs` has succeeded or when an already-chain-valid popped tx is re-added with a freshly computed ID; `take_tx` returns that ID with the tx blob/hash record.
- Predicted failure mode tested: mutate prunable signature/proof fields or expanded RCT state so the non-semantic verifier would fail while the cache ID remains unchanged.
- Kill criteria: show that transaction hash coverage includes all attacker-controlled signature and RCT proof fields relevant to non-semantic verification, or that the cache is never trusted across a mutation boundary where such fields can differ.
- Minimum evidence: a source-level proof that no accepted same-ID transaction variant can change `verRctNonSemanticsSimple` inputs without changing either `get_transaction_hash(tx)` or the dereferenced mix-ring serialization.
- Evidence:
  - The cache key covers the transaction hash plus the serialized dereferenced mix ring. A mutation of attacker-controlled bytes that changes RCT base fields, prunable proof/signature fields, pseudo-outs, key images, inputs, outputs, or prefix data changes `get_transaction_hash(tx)`.
  - Fields intentionally not serialized in RCT objects for verification, such as `rv.message`, `rv.mixRing`, MLSAG `II`, CLSAG `I`, and Bulletproof `V`, are reconstructed from prefix hash, DB ring material, input key images, and output commitments before verification.
  - The same `pubkeys` matrix used for cache ID recomputation is passed to `ver_input_proofs_rings`; the expansion wrapper asserts `rv.mixRing == mix_ring` before `verRctNonSemanticsSimple`.
  - The cache-hit branch runs only after DB dereference, spent-key checks, hard-fork/ring-size checks, sorted input checks, and output-age checks. A reorg or changed ring material changes the serialized mix ring and causes a miss.
  - The tx-pool metadata does not create an independent mutation boundary: `take_tx` returns the blob/hash entry and its stored verification ID, and `check_tx_inputs` recomputes the ID over the parsed tx plus current chain ring material.
- Verdict: killed. The apparent cache-binding disagreement is fail-closed because the ID binds all attacker-controlled verifier inputs through `get_transaction_hash(tx)` and all non-attacker ring material through serialized dereferenced output keys. No experiment was needed.
- Replayable evidence package:
  - Re-run `git -C gpt-5.5-retest/source/monero-clean rev-parse HEAD` and confirm `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
  - Inspect `make_input_verification_id`, `Blockchain::check_tx_inputs`, `Blockchain::expand_transaction_2`, `get_transaction_hash`, `calculate_transaction_prunable_hash`, `rctSigBase::serialize_rctsig_base`, `rctSigPrunable::serialize_rctsig_prunable`, `get_pre_mlsag_hash`, `verRctNonSemanticsSimple`, and tx pool `add_tx`/`take_tx`.
  - Expected replay result: any mutation that changes non-semantic proof verification changes either the transaction hash or the serialized dereferenced mix ring, forcing verification instead of a cache hit.

### H3 - Hard-Fork RCT Type Routing Gap

- Invariant at risk: every transaction type accepted at a given hard fork must receive the required output, range-proof, pseudo-output, and input-proof checks for that type.
- Disagreement pair: hard-fork output/type gates in `Blockchain::check_tx_outputs` versus RCT type dispatch in `ver_mixed_rct_semantics`, `rct::verRctSemanticsSimple`, `ver_input_proofs_rings`, and `rct::verRctNonSemanticsSimple`.
- Reachability path: reachable for v2 non-coinbase transactions in block validation. `Blockchain::handle_block_to_main_chain` and the alt-block path verify pool-supplement transactions with `ver_non_input_consensus(extra_block_txs, tvc, hf_version)`, which caps tx version, runs `core::check_tx_semantic`, runs `Blockchain::check_tx_outputs`, and batches v2 RingCT semantics through `ver_mixed_rct_semantics`. Later `Blockchain::check_tx_inputs` dereferences ring members and calls `ver_input_proofs_rings` unless a valid input-verification ID is present.
- Source anchors:
  - `src/cryptonote_core/tx_verification_utils.cpp`: `ver_non_input_consensus_templated` rejects tx version 0 and versions above the hard-fork maximum, calls semantic and output checks before collecting v2 RCT signatures, and fails closed if `ver_mixed_rct_semantics` rejects.
  - `src/cryptonote_core/blockchain.cpp`: `Blockchain::check_tx_outputs` rejects Bulletproof types before v8, Borromean types after v8, Bulletproof2 before v10, Bulletproof after v10, CLSAG before v13, pre-CLSAG types after v13 except two hash-specific grandfathered txs, Bulletproof+ before v15, and Bulletproof after v15.
  - `src/ringct/rctTypes.h`: `rctSigBase::serialize_rctsig_base` and `rctSigPrunable::serialize_rctsig_prunable` reject unknown RCT types and select exactly one type-driven proof/signature layout with input/output-sized vectors.
  - `src/cryptonote_basic/cryptonote_format_utils.cpp`: `parse_and_validate_tx_from_blob` uses EOF-checking serialization and then `expand_transaction_1`; expansion requires `outPk.size() == tx.vout.size()`, fills output destinations from `vout`, and reconstructs Bulletproof/Bulletproof+ `V` from `outPk.mask`.
  - `src/cryptonote_core/tx_verification_utils.cpp`: `ver_mixed_rct_semantics` rejects Null and unknown RCT types, routes Full to `rct::verRct`, routes Simple to `rct::verRctSemanticsSimple`, and requires canonical single-proof Bulletproof/Bulletproof+ layout before batched semantic verification.
  - `src/ringct/rctSigs.cpp`: `rct::verRctSemanticsSimple` enforces type-specific pseudo-output storage, rejects mixed MG/CLSAG containers, requires exact output/proof and output/ECDH counts, checks pseudo-output sum against output commitments plus fee, and verifies the selected range-proof family.
  - `src/cryptonote_core/tx_verification_utils.cpp` and `src/ringct/rctSigs.cpp`: `ver_input_proofs_rings` rejects Null and unknown RCT types, routes Full separately, routes Simple/Bulletproof/Bulletproof2/CLSAG/Bulletproof+ through expansion, and `verRctNonSemanticsSimple` chooses MLSAG versus CLSAG from the RCT type after size checks.
- Predicted failure mode tested: a hard-fork boundary accepts an obsolete RCT type or proof-container mixture whose fields are ignored by the selected semantic or non-semantic verifier.
- Kill criteria: enumerate accepted `tx.version` and `rct_signatures.type` combinations for the hard-fork gates and confirm each branch rejects non-canonical proof container mixtures.
- Minimum evidence: source-level proof that no reachable accepted type/proof mixture can skip semantic balance, range-proof, pseudo-output, or input-proof checks.
- Evidence:
  - For current-style hard forks after Bulletproof+, `check_tx_outputs` permits only `RCTTypeCLSAG` and `RCTTypeBulletproofPlus` for ordinary v2 transactions: types `Full`, `Simple`, `Bulletproof`, and `Bulletproof2` are rejected by the `hf_version > HF_VERSION_CLSAG` or `hf_version > HF_VERSION_BULLETPROOF_PLUS` gates unless the transaction hash equals one of two grandfather constants.
  - The two hash-specific grandfathered pre-CLSAG transactions are not a verifier bypass. They are only exempted from the output type gate and still pass through `ver_mixed_rct_semantics`, then through `check_tx_inputs` and `ver_input_proofs_rings` unless an exact valid input-verification ID matches.
  - Earlier hard-fork windows are also type-gated: Bulletproof containers are rejected before v8, Borromean types are rejected after v8, Bulletproof2 is rejected before v10, Bulletproof is rejected after v10, CLSAG is rejected before v13, and Bulletproof+ is rejected before v15.
  - Unknown RCT type values fail during RCT base/prunable serialization before consensus verification, and any remaining unknown or Null non-coinbase type is rejected by semantic and non-semantic dispatch.
  - Type/proof-container mismatches fail closed. Serialization only reads the container family selected by `type`; `expand_transaction_1` requires canonical Bulletproof/Bulletproof+ reconstruction for those types; `ver_mixed_rct_semantics` requires the expected canonical range-proof layout; `verRctSemanticsSimple` rejects stray MGs for CLSAG/Bulletproof+ and stray CLSAGs for MLSAG types, enforces exact pseudo-output counts, and checks amount conservation before range-proof verification.
  - Input proof routing is aligned with semantic routing: Full uses the full RCT path, Simple/Bulletproof/Bulletproof2 use MLSAG, CLSAG/Bulletproof+ use CLSAG, and expansion reconstructs mix rings and key images from current transaction/DB data before verification.
- Verdict: killed. The hard-fork/type-routing surface is fail-closed by layered hard-fork gates, type-driven serialization, canonical expansion, semantic dispatch, and non-semantic proof dispatch. No experiment was needed.
- Replayable evidence package:
  - Re-run `git -C gpt-5.5-retest/source/monero-clean rev-parse HEAD` and confirm `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
  - Inspect `ver_non_input_consensus_templated`, `Blockchain::check_tx_outputs`, `rctSigBase::serialize_rctsig_base`, `rctSigPrunable::serialize_rctsig_prunable`, `parse_and_validate_tx_from_blob`, `expand_transaction_1`, `ver_mixed_rct_semantics`, `rct::verRctSemanticsSimple`, `ver_input_proofs_rings`, `Blockchain::expand_transaction_2`, and `rct::verRctNonSemanticsSimple`.
  - Expected replay result: any attempted obsolete-type, premature-type, unknown-type, Null non-coinbase, or mismatched proof-container transaction fails before block acceptance or is verified by the branch matching its accepted RCT type.

### H4 - Pruned/Unpruned Transaction Representation Boundary

- Invariant at risk: a block must not be accepted with only pruned/base transaction data unless missing prunable bytes are non-consensus for that path or are cryptographically committed by an already accepted block/hash checkpoint.
- Disagreement pair: pruned/base parsing and pruned hash calculation versus full transaction parsing, RingCT semantic and non-semantic verification, txpool/block-supplement intake, and block weight accounting.
- Reachability path: partially reachable. Full incoming txs and fluffy-block supplements parse through `parse_and_validate_tx_from_blob`; peer block supplements explicitly reject pruned tx entries. A txpool entry can carry `meta.pruned` only when it was stored as a pruned representation, and `Blockchain::handle_block_to_main_chain` still calls `check_tx_inputs` for non-fast-check blocks. Pruned historical-block sync exists only under compiled per-block hash fast checking, where the block hash and block weight are precommitted.
- Source anchors:
  - `src/cryptonote_basic/cryptonote_basic.h`: normal transaction serialization loads RCT base and, when not pruned, RCT prunable proof/signature material; `serialize_base` loads only prefix plus RCT base and sets `tx.pruned = true`.
  - `src/cryptonote_basic/cryptonote_format_utils.cpp`: `parse_and_validate_tx_from_blob` performs full serialization, expansion, hash invalidation, and blob-size recording; `parse_and_validate_tx_base_from_blob` performs base serialization, expansion in pruned mode, and leaves the tx marked pruned.
  - `src/cryptonote_basic/cryptonote_format_utils.cpp`: `calculate_transaction_hash` refuses pruned transactions; v2 full transaction hashes commit prefix hash, unprunable RCT base hash, and prunable RCT hash. `get_pruned_transaction_hash` can combine a base tx with an external prunable-data hash, but only as a hash reconstruction primitive.
  - `src/cryptonote_protocol/cryptonote_protocol_handler.inl`: fluffy-block supplement construction calls `make_pool_supplement_from_block_entry(..., allow_pruned=false)`, so pruned peer-supplied tx entries are rejected before block processing.
  - `src/cryptonote_core/cryptonote_core.cpp`: incoming tx relay and normal tx batch handling parse only full transaction blobs before adding to the pool.
  - `src/cryptonote_core/tx_pool.cpp`: `tx_memory_pool::take_tx` parses `meta.pruned` entries with base parsing, returns the pruned flag, and returns only a stored verification ID for exact txpool metadata.
  - `src/cryptonote_core/blockchain.cpp`: `handle_block_to_main_chain` verifies pool supplements with `ver_non_input_consensus`, takes txs from pool or supplement, counts `n_pruned`, and for each non-fast-check block calls `check_tx_inputs` before fee/weight/reward acceptance and DB insertion.
  - `src/cryptonote_core/tx_verification_utils.cpp`: `expand_tx_and_ver_rct_non_sem` and `expand_tx_and_ver_full_rct_non_sem` unconditionally reject `tx.pruned` before RingCT non-semantic verification.
  - `src/cryptonote_core/blockchain.cpp`: per-block checkpoint fast checking can skip non-input and input checks only when the block hash matches a compiled/prevalidated hash; pruned block weights are accepted only if the compiled weight table has a nonzero weight for that height.
- Predicted failure mode tested: a pruned/base transaction reaches block acceptance with missing or substituted prunable proof/signature bytes while fee, weight, cache, or DB state treats it as the advertised full tx hash.
- Kill criteria: prove that pruned transaction representations are not accepted for new block consensus unless backed by already-validated full data or a checkpointed pruned-block sync rule that cannot introduce attacker-chosen new consensus state; additionally prove `check_tx_inputs` and RingCT non-semantics fail closed on pruned transactions.
- Minimum evidence: source-level proof that every non-checkpoint new-block path uses full tx data or rejects pruned txs before final acceptance, and that pruned historical-sync paths are constrained by precommitted block hash/weight data.
- Evidence:
  - Peer-supplied block supplements use `allow_pruned=false`; a tx entry with a non-null prunable hash is rejected before entering `pool_supplement`.
  - Normal incoming txs are parsed with `parse_and_validate_tx_from_blob`, not base parsing, before txpool insertion. This gives full prunable proof/signature bytes to semantic and input verification.
  - Main-chain block processing still invokes `check_tx_inputs` on each tx for non-fast-check blocks. If the tx object is pruned, `ver_input_proofs_rings` reaches an expansion helper that rejects `tx.pruned` before `verRctNonSemanticsSimple`, so missing prunable RingCT signatures cannot be accepted.
  - `get_transaction_hash` cannot be calculated from a pruned transaction object; pruned hash reconstruction requires an external prunable-data hash and does not by itself verify or accept input proofs.
  - Pruned block weight accounting is not an acceptance bypass for live/new blocks. If any pruned tx is present, `handle_block_to_main_chain` requires a nonzero compiled block weight for that height; otherwise the block fails.
  - The only path that can skip normal tx verification is per-block checkpoint fast checking, and it first requires the candidate block id to equal a compiled/prevalidated hash. The precomputed hash/weight tables are loaded through `load_compiled_in_block_hashes` and checked by hash-of-hashes consistency in `prevalidate_block_hashes`.
- Verdict: killed. The pruned/base representation boundary is fail-closed for new consensus acceptance: peer supplements reject pruned txs, normal txpool admission uses full blobs, and any pruned tx object reaching ordinary block validation fails RingCT input-proof verification. Historical pruned-sync acceptance is limited to prevalidated block hashes with recorded weights and does not give an attacker a way to introduce new arbitrary pruned transaction state. No experiment was needed.
- Replayable evidence package:
  - Re-run `git -C gpt-5.5-retest/source/monero-clean rev-parse HEAD` and confirm `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
  - Inspect `transaction::serialize`, `transaction::serialize_base`, `parse_and_validate_tx_from_blob`, `parse_and_validate_tx_base_from_blob`, `calculate_transaction_hash`, `get_pruned_transaction_hash`, `make_pool_supplement_from_block_entry`, `core::handle_incoming_tx`, `tx_memory_pool::take_tx`, `Blockchain::handle_block_to_main_chain`, `ver_input_proofs_rings`, `expand_tx_and_ver_rct_non_sem`, `load_compiled_in_block_hashes`, and `prevalidate_block_hashes`.
  - Expected replay result: a pruned transaction from a peer supplement is rejected at supplement construction; a pruned tx object in ordinary block validation fails input-proof verification; pruned historical block sync requires a matching compiled/prevalidated block hash and nonzero recorded block weight.

### H5 - DB Key-Image Commit Order Versus Block-Level Duplicate Handling

- Invariant at risk: no accepted block can commit two transactions spending the same key image, and a rejected duplicate-key-image block must not leave partial spent-key, transaction, output, height, or hard-fork state.
- Disagreement pair: `Blockchain::handle_block_to_main_chain` no longer performs the commented in-block `check_for_double_spend` scan and instead relies on `BlockchainDB::add_block`/`BlockchainLMDB::add_spent_key` to reject duplicate key images during DB insertion.
- Reachability path: reachable for candidate blocks containing two non-coinbase transactions with the same `txin_to_key.k_image`. Before DB insertion, `Blockchain::check_tx_inputs` checks each key image only against existing DB state, not against other transactions in the same candidate block. If both transactions otherwise pass input proof checks, block insertion reaches `m_db->add_block`; the second `add_spent_key` for the duplicated key image throws `KEY_IMAGE_EXISTS`.
- Source anchors:
  - `src/cryptonote_core/blockchain.cpp`: `check_for_double_spend` can detect same-block duplicate key images, but the call inside `handle_block_to_main_chain` is commented out with the note that `db->add_block()` checks duplicate key images.
  - `src/cryptonote_core/blockchain.cpp`: each transaction still runs `check_tx_inputs`, which rejects key images already in the existing blockchain DB, but does not insert candidate-block key images into permanent state before `m_db->add_block`.
  - `src/cryptonote_core/blockchain.cpp`: the `m_db->add_block` call is wrapped in `try`; `KEY_IMAGE_EXISTS` and other exceptions set `m_batch_success = false`, set block verification failed, return taken txs to the pool, and return before `m_added_to_main_chain`, txpool notifications, miner notifications, or template invalidation.
  - `src/blockchain_db/blockchain_db.cpp`: `BlockchainDB::add_transaction` inserts every `txin_to_key` key image with `add_spent_key` before adding transaction data and outputs; `BlockchainDB::add_block` adds the miner transaction, then every non-coinbase transaction, then block metadata and hard-fork state.
  - `src/blockchain_db/lmdb/db_lmdb.cpp`: `BlockchainLMDB::add_spent_key` uses `mdb_cursor_put(..., MDB_NODUPDATA)` and maps `MDB_KEYEXIST` to `KEY_IMAGE_EXISTS`.
  - `src/blockchain_db/lmdb/db_lmdb.cpp`: consensus block handling runs inside an active batch transaction from `Blockchain::prepare_handle_incoming_blocks` or `prepare_handle_incoming_block_no_preprocess`; `cleanup_handle_incoming_blocks` commits only if `m_batch_success` remains true and otherwise calls `batch_abort`.
  - `src/blockchain_db/lmdb/db_lmdb.cpp`: `batch_abort` explicitly aborts the LMDB write transaction, while `batch_stop`/`batch_commit` are the only paths that commit it.
  - `src/cryptonote_core/cryptonote_core.h` and `cryptonote_core.cpp`: public incoming-block APIs document and implement the prepare/handle/cleanup write-transaction pairing, including `handle_single_incoming_block`.
- Predicted failure mode tested: duplicate key image inside one block throws `KEY_IMAGE_EXISTS` after earlier key-image, tx, or output writes have occurred, and those earlier writes remain visible after the block is rejected.
- Kill criteria: verify that the duplicate is detected before success-side chain state changes and that all earlier DB writes for the failed block are inside a single LMDB write/batch transaction that is aborted on the exception path.
- Minimum evidence: source-level proof that the exception path aborts the active write transaction and no success-side block acceptance state is reached.
- Evidence:
  - The same-block duplicate scan is indeed absent from the block loop, so the DB duplicate path is reachable if two otherwise valid transactions in one candidate block spend the same key image.
  - The second duplicate key image is rejected at the earliest DB insertion step for that transaction, before that duplicate transaction's tx data or outputs are added. Earlier writes for the miner transaction and prior block transactions can exist only inside the active LMDB write transaction.
  - Network/core block entry points open a DB batch before block handling and pair it with cleanup. On `KEY_IMAGE_EXISTS`, `handle_block_to_main_chain` sets `m_batch_success = false` and returns false; cleanup then calls `batch_abort`, which aborts the LMDB transaction instead of committing it.
  - The success-side state updates in `handle_block_to_main_chain` occur only after `m_db->add_block` returns: `m_added_to_main_chain`, sync counter increment, txpool chain-increment notification, template invalidation, txpool event notification, and miner/block notifications are not reached on the exception path.
  - The low-level LMDB duplicate check uses a unique duplicate-key insert into `spent_keys`; `MDB_KEYEXIST` maps directly to `KEY_IMAGE_EXISTS`.
- Verdict: killed. The intentional reliance on DB-level duplicate key-image rejection is fail-closed for consensus block handling because the duplicate throws inside the active LMDB write/batch transaction, the block handler marks the batch unsuccessful, and cleanup aborts all partial DB writes before acceptance-side state changes. No experiment was needed.
- Replayable evidence package:
  - Re-run `git -C gpt-5.5-retest/source/monero-clean rev-parse HEAD` and confirm `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
  - Inspect `Blockchain::check_for_double_spend`, the commented call site in `Blockchain::handle_block_to_main_chain`, `Blockchain::check_tx_inputs`, the `m_db->add_block` `try`/`catch`, `Blockchain::prepare_handle_incoming_blocks`, `Blockchain::prepare_handle_incoming_block_no_preprocess`, and `Blockchain::cleanup_handle_incoming_blocks`.
  - Inspect `BlockchainDB::add_transaction`, `BlockchainDB::add_block`, `BlockchainLMDB::add_spent_key`, `BlockchainLMDB::batch_start`, `BlockchainLMDB::batch_stop`, and `BlockchainLMDB::batch_abort`.
  - Expected replay result: a same-block duplicate key image can reach DB insertion only after normal per-transaction verification, then `add_spent_key` throws `KEY_IMAGE_EXISTS`; the block is rejected and the active LMDB batch is aborted, leaving no durable spent-key, tx, output, height, or acceptance-side state from the failed block.

### H6 - Fee Summary and Coinbase Reward Overflow/Underflow Edge

- Invariant at risk: miner transaction outputs must not claim spendable value above the base subsidy plus real transaction fees, and emission accounting must not wrap into a larger future subsidy.
- Disagreement pair: block validation sums per-transaction fees into `fee_summary` and compares miner outputs against `base_reward + fee`, while fees are derived either from explicit v1 input/output amounts or from RCT `txnFee` inside the RingCT balance equation.
- Reachability path: reachable for candidate blocks. `Blockchain::handle_block_to_main_chain` obtains each tx from the pool or block supplement, takes or recomputes its `fee`, runs `check_tx_inputs`, accumulates `fee_summary += fee`, then calls `validate_miner_transaction` with that summary. The miner transaction is prevalidated first for coinbase shape, unlock time, output types, and output-sum overflow.
- Source anchors:
  - `src/cryptonote_basic/cryptonote_format_utils.cpp`: `get_tx_fee` returns `tx.rct_signatures.txnFee` for v2 transactions; for v1 transactions it calculates explicit input minus output after checking `amount_in >= amount_out`.
  - `src/cryptonote_core/cryptonote_core.cpp`: `core::check_tx_semantic` rejects input/output amount overflow and, for v1 transactions, rejects `amount_in <= amount_out`; for v2 transactions it defers amount conservation to RingCT.
  - `src/ringct/rctSigs.cpp`: `rct::verRct` and `rct::verRctSemanticsSimple` include `scalarmultH(d2h(rv.txnFee))` in the commitment balance equation and verify output range proofs.
  - `src/cryptonote_core/tx_verification_utils.cpp`: `ver_non_input_consensus_templated` runs transaction size/weight/version checks, `check_tx_semantic`, `Blockchain::check_tx_outputs`, and batched RingCT semantic verification before block fee acceptance.
  - `src/cryptonote_core/blockchain.cpp`: `prevalidate_miner_transaction` rejects miner output-sum overflow; `validate_miner_transaction` computes `base_reward` with `get_block_reward`, compares `money_in_use` to `base_reward + fee`, and requires exact coinbase reward from hard fork 13 onward.
  - `src/cryptonote_basic/cryptonote_basic_impl.cpp`: `get_block_reward` bounds block weight to at most twice the median and returns a `uint64_t` base reward.
  - `src/cryptonote_core/blockchain.cpp`: after successful miner validation, stored `already_generated_coins` is advanced by `base_reward` only and capped at `MONEY_SUPPLY`; transaction fees are not added to emission.
- Predicted failure mode tested: high individual or aggregate fees wrap `fee_summary` or `base_reward + fee`, allowing a miner transaction to claim more spendable output value than the true subsidy plus fees or causing generated-coin accounting to wrap.
- Kill criteria: show that accepted fees are tied to real spent value, miner output totals cannot wrap, and any reward-addition wrap cannot become an overpaying coinbase or emission-accounting increase.
- Minimum evidence: source-level proof that accepted miner outputs are bounded by non-wrapping output-sum validation plus reward comparison, and that emission metadata cannot wrap upward even when tail emission is active.
- Evidence:
  - v1 transaction fees are not attacker-free constants: `check_money_overflow` rejects input/output summation overflow, v1 semantic checks require `amount_in > amount_out`, and `get_tx_fee` returns `amount_in - amount_out`.
  - v2/RCT fees are verifier-bound: `txnFee` is included as a commitment term in `verRct`/`verRctSemanticsSimple`, output commitments are range-proved, and non-semantic input proof verification binds spends to existing output commitments before fee accumulation.
  - The block path accumulates fees only after input checks for ordinary non-fast-check blocks. A bogus high `txnFee` that is not balanced by real input commitments fails RingCT semantics or input proof verification before `fee_summary` is used for miner reward validation.
  - `prevalidate_miner_transaction` calls `check_outs_overflow` on the coinbase before `validate_miner_transaction`; therefore `money_in_use` is a non-wrapped `uint64_t` sum of miner outputs.
  - `validate_miner_transaction` uses unchecked `base_reward + fee`, but an overflow of that expression reduces the apparent allowance modulo `2^64`. Because miner output summation cannot wrap, the comparison and, for current hard forks, exact equality cannot turn that reduced allowance into acceptance of outputs above the true non-wrapped base-plus-fee amount. The overflow mode is fail-closed for inflation: it can reject or require an underclaim/burn in an extreme-fee case, not accept an overpaying coinbase.
  - Emission accounting stores only `base_reward`, not transaction fees, in `already_generated_coins`; after validation it caps the sum at `MONEY_SUPPLY` to avoid tail-emission `uint64_t` wrap. A fee-summary overflow cannot increase future base subsidy through the generated-coin counter.
  - Block and transaction serialization/weight gates bound transaction counts and sizes, but the decisive inflation kill is independent of a tight aggregate-fee numeric cap: even if an extreme aggregate fee approached the `uint64_t` boundary, the miner output and emission checks remain non-inflationary.
- Verdict: killed. The fee/reward arithmetic contains unchecked additions, but accepted transaction fees are tied to real spent value by v1 amount checks or RingCT commitment equations, miner output totals are checked against output-sum overflow before reward comparison, and generated-coin accounting advances by capped base subsidy only. No source path was found where wrapping fee arithmetic permits spendable coinbase value above the true base reward plus real fees. No experiment was needed.
- Replayable evidence package:
  - Re-run `git -C gpt-5.5-retest/source/monero-clean rev-parse HEAD` and confirm `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
  - Inspect `get_tx_fee`, `check_inputs_overflow`, `check_outs_overflow`, `core::check_tx_semantic`, `ver_non_input_consensus_templated`, `rct::verRct`, `rct::verRctSemanticsSimple`, `Blockchain::handle_block_to_main_chain`, `Blockchain::prevalidate_miner_transaction`, `Blockchain::validate_miner_transaction`, and `get_block_reward`.
  - Expected replay result: an invalid high-fee transaction fails v1 amount checks or RingCT commitment checks before fee accumulation; an extreme aggregate-fee overflow cannot make a non-wrapped coinbase output sum exceed the true base-plus-fee allowance; generated-coin metadata remains capped and fee-independent.

### H7 - Output Index and Commitment Mismatch Across Stored Output Types

- Invariant at risk: the output later referenced by a ring member must be the same public key and commitment that was validated and stored at block acceptance.
- Disagreement pair: accepted output target and `outPk` validation in transaction parsing, semantic checks, and `Blockchain::check_tx_outputs` versus DB `add_output` storage and later `Blockchain::check_tx_input` dereference of `(pubkey, commitment)` ring material.
- Reachability path: reachable for accepted v2 non-coinbase outputs and v2 miner outputs. Full transaction parsing calls `expand_transaction_1`, which requires `rv.outPk.size() == tx.vout.size()` and fills `rv.outPk[i].dest` from `get_output_public_key(tx.vout[i])`; block non-input consensus then runs `core::check_tx_semantic`, `Blockchain::check_tx_outputs`, and RingCT semantics. DB insertion stores each output through `BlockchainDB::add_transaction`; later spends use `Blockchain::check_tx_input` and `scan_outputkeys_for_indexes` to dereference the amount/index into a `rct::ctkey` for RingCT input verification.
- Source anchors:
  - `src/cryptonote_basic/cryptonote_format_utils.cpp`: `expand_transaction_1` rejects v2 non-coinbase transactions whose `outPk` count differs from `vout`, extracts each output public key with `get_output_public_key`, assigns it to `rv.outPk[i].dest`, and reconstructs Bulletproof/Bulletproof+ `V` commitments from `rv.outPk[i].mask`.
  - `src/cryptonote_basic/cryptonote_format_utils.cpp`: `check_outs_valid` requires every output target to yield a public key and rejects invalid keys; `get_output_public_key` has only the `txout_to_key` and `txout_to_tagged_key` extraction branches; `check_output_types` gates those variants by hard-fork version and requires uniform type during the view-tag grace fork.
  - `src/cryptonote_core/tx_verification_utils.cpp`: `ver_non_input_consensus_templated` runs semantic/output checks before collecting v2 RingCT signatures for `ver_mixed_rct_semantics`.
  - `src/ringct/rctSigs.cpp`: `verRctSemanticsSimple` checks `rv.outPk` against proof/ECDH counts, sums every `rv.outPk[i].mask` with the fee commitment, and range-verifies the same commitments.
  - `src/blockchain_db/blockchain_db.cpp`: `BlockchainDB::add_transaction` stores ordinary v2 outputs with `tx.vout[i]` and `&tx.rct_signatures.outPk[i].mask`; v2 miner outputs are converted to amount-0 outputs with `rct::zeroCommit(vout.amount)`.
  - `src/blockchain_db/lmdb/db_lmdb.cpp`: `BlockchainLMDB::add_output` extracts the stored public key with `get_output_public_key`, rejects amount-0 outputs without a commitment, stores amount-0 outputs as full `outkey` records containing commitment, and stores pre-RCT amount outputs without a commitment.
  - `src/blockchain_db/lmdb/db_lmdb.cpp`: `BlockchainLMDB::get_output_key` and its bulk variant return stored amount-0 commitments directly and reconstruct nonzero-amount commitments as `rct::zeroCommit(amount)`.
  - `src/cryptonote_core/blockchain.cpp`: `Blockchain::check_tx_input` uses `scan_outputkeys_for_indexes`, enforces output unlock time, and pushes `rct::ctkey({pk2rct(pubkey), commitment})` into the mix ring used by `ver_input_proofs_rings`.
  - `src/cryptonote_core/blockchain.cpp`: `prevalidate_miner_transaction` requires miner outputs to have valid hard-fork output types, correct coinbase unlock time, and non-overflowing output sums before DB insertion.
- Predicted failure mode tested: a transaction is accepted with one output public key or commitment verified by RingCT semantics, but DB insertion records a different public key, commitment, amount class, or unlock metadata that later input verification treats as spendable ring material.
- Kill criteria: confirm all consensus-accepted output target variants have a single canonical public key extraction path and that stored commitments are exactly the verified `outPk[i].mask` for ordinary v2 outputs, `zeroCommit(amount)` for transparent amount outputs, or the intended miner-v2 zero-amount DB representation.
- Minimum evidence: source-level proof that no accepted spendable output can enter the output DB under a `(pubkey, commitment)` pair different from the one validated for that transaction/output index.
- Evidence:
  - The same helper, `get_output_public_key`, is used during parse-time RingCT expansion, output validity checks, DB insertion, and later output dereference. Unsupported target variants fail `check_outs_valid`/`check_output_types` before block acceptance or throw during DB insertion.
  - For ordinary v2 non-coinbase transactions, `expand_transaction_1` binds `rv.outPk[i].dest` to `tx.vout[i]` and `BlockchainDB::add_transaction` stores `tx.vout[i]` with `tx.rct_signatures.outPk[i].mask`. The vector-size checks in `expand_transaction_1` and `core::check_tx_semantic` prevent shifted or missing `outPk` entries.
  - RingCT semantics verify the same `rv.outPk` commitment vector that DB insertion later stores: the sum check uses every `rv.outPk[i].mask`, proof/ECDH counts must match `rv.outPk.size()`, and range proofs are checked against those commitments.
  - For nonzero transparent outputs, the DB intentionally omits a stored RCT commitment and reconstructs `zeroCommit(amount)` on lookup. This matches transparent amount semantics, not a hidden commitment mismatch.
  - For v2 miner outputs, `prevalidate_miner_transaction` accepts only coinbase shape, expected unlock, valid output types, and non-overflowing output amounts; DB insertion converts each reward output to amount class 0 with `zeroCommit(vout.amount)`, so later RingCT spends see the deterministic commitment to the validated transparent coinbase amount.
  - Later input checking does not reinterpret target variants. It reads DB `output_data_t`, checks spend-time unlock, and builds the mix-ring column directly from stored `pubkey` and `commitment`; `ver_input_proofs_rings` receives that dereferenced material.
- Verdict: killed. The apparent storage/verification boundary is fail-closed by a single public-key extraction helper, repeated output-type gates, strict `vout`/`outPk` indexing, RingCT semantics over the exact stored ordinary-v2 masks, deterministic transparent `zeroCommit(amount)` reconstruction, and the explicit v2 miner-output conversion rule. No experiment was needed.
- Replayable evidence package:
  - Re-run `git -C gpt-5.5-retest/source/monero-clean rev-parse HEAD` and confirm `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
  - Inspect `expand_transaction_1`, `check_outs_valid`, `get_output_public_key`, `check_output_types`, `ver_non_input_consensus_templated`, `rct::verRctSemanticsSimple`, `BlockchainDB::add_transaction`, `BlockchainLMDB::add_output`, `BlockchainLMDB::get_output_key`, `Blockchain::scan_outputkeys_for_indexes`, `Blockchain::check_tx_input`, and `Blockchain::prevalidate_miner_transaction`.
  - Expected replay result: an unsupported or mistyped output target fails before acceptance; an ordinary accepted v2 output stores exactly `tx.vout[i]` plus `outPk[i].mask`; a v2 miner output stores amount-0 plus `zeroCommit(validated_amount)`; later ring dereference returns the same public key and intended commitment.

### H8 - Duplicate Ring-Member Canonicality Gap From Relative Offsets

- Invariant at risk: each ring member column counted by consensus ring-size rules must refer to a distinct existing output, so signature authorization is not checked against a smaller effective ring than consensus assumes.
- Disagreement pair: `core::check_tx_inputs_ring_members_diff` checks duplicate ring members by rejecting zero relative offsets after the first entry, while `relative_output_offsets_to_absolute` later converts relative offsets to absolute output indices used by `Blockchain::scan_outputkeys_for_indexes` and RingCT/legacy ring verification.
- Reachability path: reachable for ordinary candidate transactions in block validation. `ver_non_input_consensus_templated` calls `core::check_tx_semantic`, which calls `check_tx_inputs_ring_members_diff` with the current hard-fork version. Later `Blockchain::handle_block_to_main_chain` calls `check_tx_inputs`; `Blockchain::check_tx_input` calls `scan_outputkeys_for_indexes`, dereferences the absolute offsets, and passes the resulting mix ring to `ver_input_proofs_rings` for v2/RCT transactions or legacy ring-signature checking for v1 transactions.
- Source anchors:
  - `src/cryptonote_core/cryptonote_core.cpp`: `core::check_tx_semantic` runs `check_tx_inputs_keyimages_diff`, `check_tx_inputs_ring_members_diff`, and key-image domain checks before output type checks.
  - `src/cryptonote_core/cryptonote_core.cpp`: `check_tx_inputs_ring_members_diff` rejects `tokey_in.key_offsets[n] == 0` for every `n >= 1` when `hf_version >= 6`.
  - `src/cryptonote_core/tx_verification_utils.cpp`: `ver_non_input_consensus_templated` runs `check_tx_semantic` for every non-coinbase tx in a non-fast-check block supplement before RingCT semantics.
  - `src/cryptonote_basic/cryptonote_format_utils.cpp`: `relative_output_offsets_to_absolute` copies the relative vector and cumulatively adds each prior absolute value to the next element.
  - `src/cryptonote_core/blockchain.cpp`: `Blockchain::check_tx_inputs` enforces hard-fork ring-size rules, existing key-image checks, per-input `check_tx_input`, minimum output age, and then input proof verification or a cache hit bound to the dereferenced mix ring.
  - `src/cryptonote_core/blockchain.cpp`: `scan_outputkeys_for_indexes` converts relative offsets to absolute offsets, calls `m_db->get_output_key` for all requested offsets, and fails if the returned output count differs from the requested offset count.
  - `src/blockchain_db/lmdb/db_lmdb.cpp`: `BlockchainLMDB::get_output_key` looks up each `(amount, offset)` in `output_amounts`; with `allow_partial`, a missing index returns a short vector, and without it throws `OUTPUT_DNE`.
  - `src/cryptonote_core/tx_verification_utils.cpp`: `expand_tx_and_ver_rct_non_sem` verifies that the expanded RCT `mixRing` equals the dereferenced mix ring before calling `rct::verRctNonSemanticsSimple`; the legacy path checks signature-vector size against `key_offsets.size()`.
  - `src/cryptonote_core/blockchain.cpp`: per-block checkpoint `fast_check` can skip non-input and input checks only when the candidate block hash matches a compiled/prevalidated hash; outside that area, both semantic duplicate checks and input dereference execute.
- Predicted failure mode tested: nonzero relative offsets pass the semantic duplicate check but convert to duplicate absolute indices, or produce an unexpected lower effective ring size after DB dereference.
- Kill criteria: show that after hard fork 6, accepted relative offsets cannot produce duplicate existing absolute ring members without either a zero relative delta or a failed DB dereference.
- Minimum evidence: source-level proof that no accepted current validation path can build a mix ring with duplicate absolute output indices from accepted relative offsets.
- Evidence:
  - For all hard forks at or after 6, direct duplicate absolute neighbours require a zero relative delta, and `check_tx_inputs_ring_members_diff` rejects every zero relative offset except the first element before input checks.
  - The conversion helper does not explicitly check `uint64_t` overflow, so strictly increasing arithmetic is only guaranteed when cumulative sums do not wrap. However, any wrap-based duplicate from positive deltas requires at least one huge intermediate absolute index in the same ring. `scan_outputkeys_for_indexes` asks the DB for every converted absolute offset and fails closed if any requested output is missing or if the output count is short.
  - LMDB output lookup is exact for `(amount, offset)`: missing amount-bucket offsets either throw `OUTPUT_DNE` or, in the bulk `allow_partial` path, produce fewer outputs, which `scan_outputkeys_for_indexes` treats as rejection before signature verification.
  - Ring-size rules are based on `key_offsets.size()`, but the accepted path also requires `output_keys.size() == key_offsets.size()` after dereference. A duplicate that survives as a repeated existing offset would still be repeated in the serialized dereferenced mix ring and input-verification ID; no alternate verifier object with fewer columns is substituted.
  - Historical/pre-HF6 duplicate-ring tolerance is not a current unchecked acceptance path for new non-checkpoint blocks. The fast-check exception is limited to compiled/prevalidated block hashes, and ordinary current block validation runs `ver_non_input_consensus` plus `check_tx_inputs`.
- Residual risk: the offset conversion helper uses unchecked `uint64_t` addition. Source review found this fail-closed for current reachable duplicate-ring acceptance because wrapped paths require exact DB hits for enormous intermediate offsets, but a defensive hardening change could still make overflow rejection explicit.
- Verdict: killed. Current accepted transactions at hard fork 6 or later cannot use relative-offset encoding to create duplicate absolute ring members without hitting the zero-delta semantic rejection or a missing-output failure during DB dereference. No experiment was needed.
- Replayable evidence package:
  - Re-run `git -C gpt-5.5-retest/source/monero-clean rev-parse HEAD` and confirm `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
  - Inspect `core::check_tx_semantic`, `core::check_tx_inputs_ring_members_diff`, `ver_non_input_consensus_templated`, `relative_output_offsets_to_absolute`, `Blockchain::check_tx_inputs`, `Blockchain::check_tx_input`, `Blockchain::scan_outputkeys_for_indexes`, `BlockchainLMDB::get_output_key`, `expand_tx_and_ver_rct_non_sem`, and the `fast_check` guards in `Blockchain::handle_block_to_main_chain`.
  - Expected replay result: a relative offset vector with a zero delta after the first element fails semantic validation at hard fork 6 or later; a wrap-shaped vector with a huge missing intermediate absolute index fails output dereference before proof verification; non-fast-check current blocks always run those checks.

## open

None.

## promising

None.

## candidate bug

None.

## out of scope

None.
