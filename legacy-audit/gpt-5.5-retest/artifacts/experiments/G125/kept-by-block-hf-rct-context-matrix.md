# G125 Kept-By-Block, Hard-Fork, And RCT Context Matrix

- Batch: `G125`
- Source commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Model type: local deterministic source matrix; no transaction, block, proof, wallet, mining, network, or sync artifacts constructed.

## Matrix

| Surface | Context carrier | Local source anchor | Consensus consequence | Prior coverage | G125 verdict |
| --- | --- | --- | --- | --- | --- |
| Txpool kept-by-block admission | `relay_method::block` sets `kept_by_block`; policy gates for fee threshold, tx-extra size, nonzero unlock time, and pool-local spent-key checks are relaxed. | `src/cryptonote_core/tx_pool.cpp:140-238` | Retention only. Non-input consensus still runs unless the supplied NIC marker exactly matches the caller hard-fork version, and failed current input checks are retained as potentially valid after reorg rather than accepted into a block. | D004/F006 | Subsumed by D004 kept-by-block retention evidence. |
| Txpool NIC marker | `version == nic_verified_hf_version` can skip repeated non-input consensus. | `src/cryptonote_core/tx_pool.cpp:160`; `src/cryptonote_core/tx_verification_utils.cpp:467-491` | Version-scoped cache only. Revalidation after a fork clears the marker by re-adding pool txs with `nic_verified_hf_version = 0`. | D002/E005/F006 | Subsumed by D002 hard-fork-scoped NIC evidence. |
| Main-chain block admission | Candidate block uses current hard-fork version before insertion; block version, miner prevalidation, supplement NIC, transaction lookup, input checks, fee summary, and reward validation all run before DB insertion can advance hard-fork state. | `src/cryptonote_core/blockchain.cpp:3928-4284` | A kept-by-block txpool entry can supply a transaction body and verID, but final inclusion still runs current-chain input validation before fees/reward/DB insertion. | D004/E005/E006/F006 | Subsumed by D004 plus E005/E006. |
| Input-verification ID | Stored verID is recomputed from full transaction hash plus current dereferenced mix ring. | `src/cryptonote_core/blockchain.cpp:3329-3562`; `src/cryptonote_core/tx_verification_utils.cpp:327-390` | Proof work is skipped only after current hard-fork ring/version rules, sorted-input checks, spent-key checks, output lookup/unlock, and output-age checks. Current DB or fork disagreement fails before or misses the verID shortcut. | D003/D004/F006 | No distinct kept-by-block hard-fork invariant. |
| RCT routing and hard-fork gates | Non-input consensus caps tx version, runs semantic checks, output/RCT type gates, and RingCT semantics under the supplied hard-fork version. | `src/cryptonote_core/tx_verification_utils.cpp:245-305`; `src/cryptonote_core/blockchain.cpp:3063-3205` | HF16 rejects old ordinary RCT families for new txs; grandfathered legacy hashes are fixed and do not skip semantic/input verification. | E001/E006/R7/F006 | Subsumed by E001/E006/R7. |
| Hard-fork transition | `HardFork::add()` records the accepted height's pre-add version and advances `current_fork_index` only for the next height; block code revalidates the txpool if the current version changes. | `src/cryptonote_basic/hardfork.cpp:134-166`; `src/cryptonote_core/blockchain.cpp:4367-4377`; `src/cryptonote_core/tx_pool.cpp:1798-1814` | A transaction admitted before activation cannot keep stale non-input trust as mineable after activation; pool revalidation forces current-version NIC and block admission still reruns input gates. | D002/E005/E006/F006 | Subsumed by D002/E005/E006. |

## Deterministic Conclusion

F006 adds the composed observation that these surfaces can meet in one local flow: a block-sourced or reorg-returned transaction can be kept in the pool with relaxed policy, a same-version NIC marker, and a verID. That composition does not add a distinct consensus invariant beyond D002/D004/E001/E005/E006/R7 because each trust carrier is either hard-fork-version scoped, retention-only, or recomputed from current-chain state before final block acceptance.

No credible consensus inflation or de-facto double-spend candidate appeared.
