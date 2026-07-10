# Source Map

Use this file to record neutral source entry points discovered during the blind phase.

Do not record prior Opus/Sonnet verdicts, A-numbers, hypothesis statuses, or conclusions here before the blind seal.

## Entries

### Bootstrap Neutral Consensus Entry Points

- `source/monero-clean/src/cryptonote_core/blockchain.cpp`
  - `Blockchain::handle_block_to_main_chain` (`2903`, `3901`): main block connection path; checks previous block, hard-fork version, timestamp, PoW/checkpoints, miner transaction, non-input transaction consensus rules, input proofs, fees, block reward, and DB insertion.
  - `Blockchain::prevalidate_miner_transaction` (`1345`): coinbase input type/height/unlock, RCT-in-coinbase rejection, output overflow, and output type checks.
  - `Blockchain::validate_miner_transaction` (`1379`): block reward, fee sum, claimed coinbase amount, partial reward handling, and emission accounting input.
  - `Blockchain::check_tx_outputs` (`3063`): hard-fork-gated output and RingCT type acceptance, zero public amounts for v2 txes, Bulletproof/Bulletproof+/CLSAG routing gates, and output type checks.
  - `Blockchain::check_tx_inputs` (`3027`, `3329`): transaction input validation, mixin/ring-size gates, tx version gates, input ordering, key-image spent checks, output dereference, RingCT expansion, input proof verification, and valid-input-verification-id cache.
  - `Blockchain::check_tx_input` (`3728`): dereferences ring members through DB output indexes, checks referenced output unlock time, and prepares `ctkey` ring material.
  - `Blockchain::have_tx_keyimges_as_spent` (`3214`, `3226`) and `Blockchain::check_for_double_spend` (`2927`): key-image spent query paths used around consensus/double-spend detection.
  - `Blockchain::check_fee` (`3588`) and dynamic fee helpers (`3566`, `3623`): fee minimum calculation and transaction weight interaction.
  - DB insertion catch path in `handle_block_to_main_chain` (`4308`): `m_db->add_block` failure, especially `KEY_IMAGE_EXISTS`, converts persistence duplicate detection into block verification failure.

- `source/monero-clean/src/cryptonote_core/cryptonote_core.cpp`
  - `core::handle_incoming_tx` (`781`): mempool transaction ingress; parses blob, computes weight, and delegates to `add_new_tx`.
  - `core::check_tx_semantic` (`832`): non-contextual semantic checks: input/output existence/type, vout/outPk count, overflow, v1 amount conservation, duplicate key images, duplicate ring members by relative offset, key-image subgroup/domain, and output type.
  - `core::check_tx_inputs_keyimages_diff` (`1038`), `check_tx_inputs_ring_members_diff` (`1050`), `check_tx_inputs_keyimages_domain` (`1065`): focused semantic guards for duplicate spends inside a tx, duplicate ring members, and invalid key-image points.
  - `core::add_new_tx` (`1093`): mempool insertion and current hard-fork version handoff to tx pool validation.

- `source/monero-clean/src/cryptonote_core/tx_verification_utils.cpp`
  - `expand_tx_and_ver_rct_non_sem` (`46`) and `expand_tx_and_ver_full_rct_non_sem` (`92`): RingCT expansion before non-semantics signature verification; checks reconstructed mix ring, signature/input sizes, and key-image copying.
  - `ver_non_input_consensus` rule sequence (`260`): block supplement non-input validation sequence covering blob size, tx version, weight, semantic checks, output checks, and batched RingCT semantic verification.
  - `ver_input_proofs_rings` (`327`): RingCT/simple/full input proof verification dispatcher.

- `source/monero-clean/src/cryptonote_basic/cryptonote_format_utils.cpp`
  - `parse_and_validate_tx_from_blob` (`201`, `230`, `243`) and `parse_and_validate_tx_base_from_blob` (`212`): transaction blob decoding, expansion stage 1, hash invalidation/blob sizing, and pruned/base parsing boundary.
  - `get_transaction_weight` (`422`) and `get_pruned_transaction_weight` (`438`): transaction weight and Bulletproof clawback/pruned deterministic weight calculations used by fee and block weight rules.

- `source/monero-clean/src/ringct/rctSigs.cpp`
  - `verBulletproof` (`137`, `144`) and `verBulletproofPlus` (`163`, `170`): range-proof verification wrappers, including batched aggregate verification paths.
  - `verRct` (`1281`): full RingCT semantic and non-semantic verification path.
  - `verRctSemanticsSimple` (`1344`): simple/Bulletproof/CLSAG/Bulletproof+ semantic checks, pseudo-output versus output-plus-fee balance, range-proof batching, and shape checks.
  - `verRctNonSemanticsSimple` (`1484`): simple RingCT non-semantic signature proof checks after mix ring expansion.
  - `verRctCLSAGSimple` (`875`): CLSAG input signature verification, scalar/key-image/domain checks, and commitment offset binding.
  - `get_pre_mlsag_hash` area (`620`): pre-signature hash material for range proofs/Bulletproofs/Bulletproof+.

- `source/monero-clean/src/ringct/rctTypes.h`
  - RCT type enum (`299`) and `rctSigBase::serialize_rctsig_base` (`333`): serialized RingCT type, fee, ecdhInfo, and base field shape constraints.
  - `rctSigPrunable::serialize_rctsig_prunable` (`424`): prunable proof/signature serialization shape, Bulletproof/Bulletproof+ output-capacity checks, CLSAG/MG vector sizing, and pseudo-output location by RCT type.
  - `rctSig::get_pseudo_outs` (`617`): pseudo-output storage selection for Bulletproof/CLSAG/Bulletproof+ versus older simple types.

- `source/monero-clean/src/blockchain_db/blockchain_db.cpp`
  - `BlockchainDB::add_transaction` (`182`): persists transactions and adds spent key images before output index data.
  - `BlockchainDB::remove_transaction` (`336`): removes spent key images on detach/pop.
  - `BlockchainDB::get_tx`, `get_pruned_tx` (`372`, `383`): DB blob-to-transaction parse boundaries.
  - `BlockchainDB::has_key_images` (`410`): default batch spent-key lookup.
  - `BlockchainDB::fixup` (`453`): in-tree historical DB consistency guard for missing key images; recorded here only as a neutral source anchor, not as prior-work evidence.

- `source/monero-clean/src/blockchain_db/lmdb/db_lmdb.cpp`
  - `BlockchainLMDB::add_spent_key` (`1259`): LMDB duplicate key-image insertion guard, throws `KEY_IMAGE_EXISTS`.
  - `BlockchainLMDB::remove_spent_key` (`1276`): LMDB spent-key removal.
  - `BlockchainLMDB::has_key_image` (`3548`) and `has_key_images` (`3565`): concrete spent-key lookup implementation.
