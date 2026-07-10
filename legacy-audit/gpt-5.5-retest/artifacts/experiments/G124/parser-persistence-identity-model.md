# G124 Parser / Hash / LMDB Persistence Identity Model

Scope: local-only consolidation model for F005. No transaction blobs, fixtures, wallets,
network sync, mining, or live-network interaction are used.

## Identity States

| State | Source anchor | Identity material | Fail-closed edge |
| --- | --- | --- | --- |
| Incoming full transaction blob | `cryptonote_format_utils.cpp:201`, `:230` | Binary bytes are parsed through `serialization::serialize`. | Normal read requires `ar.good()` and EOF; trailing or short encodings reject before hash/storage. |
| Parsed transaction object | `cryptonote_format_utils.cpp:206`, `:235` | Expanded object with invalidated cached hashes and recorded blob size. | Expansion failure rejects before txid calculation. |
| Full transaction hash | `cryptonote_format_utils.cpp:1352`, `:1404` | v1 object hash or v2 hash of prefix/base/prunable hashes. | Direct hash calculation rejects pruned objects; inconsistent split sizes reject. |
| Block transaction identity | `blockchain.cpp:4133`, `:4179`, `:4245` | Candidate block iterates `bl.tx_hashes`, retrieves the matching object/blob, and checks inputs under that txid slot. | Missing tx, already-known txid, wrong inputs, or failed reward/accounting reject before DB insert. |
| DB transaction row | `blockchain_db.cpp:282`, `:285`; `db_lmdb.cpp:910` | Non-miner DB insertion uses `blk.tx_hashes[i]` as the transaction index key. | Duplicate txid in `tx_indices` throws inside DB insertion. |
| Spendability indexes | `blockchain_db.cpp:205`, `:223`, `:243`; `db_lmdb.cpp:1054` | Key images, outputs, unlock time, and commitments are copied from the parsed object under the selected txid. | Unsupported inputs, missing output pubkey, missing RCT commitment, or DB write errors throw. |
| Persisted blob slices | `db_lmdb.cpp:933`, `:947`, `:952`, `:3036` | LMDB stores pruned and prunable byte slices by internal tx id and rejoins them for full blob readback. | `unprunable_size > blob.size()` throws; lookup by tx hash must resolve through `tx_indices`. |

## Transition Check

1. Parser ambiguity is bounded by B009:
   full transaction parsing uses EOF-enforcing `serialization::serialize`; the only
   no-EOF prefix parser is not a block acceptance or DB insertion txid path.
2. Reconstruction/import ambiguity is bounded by B008:
   reconstructed objects still enter ordinary block or transaction validation before
   accepted DB insertion; the direct dangerous importer is outside consensus acceptance.
3. Pruned/base identity is bounded by F001:
   pruned hash reconstruction requires the block-listed full txid and ordinary block
   admission still gates pruned proof paths and storage by the full txid.
4. F005 adds the LMDB persistence observation:
   non-miner transaction bytes are stored as supplied, but the durable spendability
   identity is the already-selected block txid plus parsed-object key-image/output
   indexes. A later blob readback mismatch is retrieval corruption, not a second
   accepted spendable consensus object.

## Kill Criteria

A distinct F005 invariant would require a reachable transition where:

- semantic checks or input proofs are evaluated for transaction identity `A`;
- LMDB commits key images or outputs under transaction identity `B`; and
- both identities are accepted on the same consensus path without hitting parser EOF,
  block txid membership, input proof, duplicate txid, or DB write checks.

The reviewed anchors do not expose such a transition. The model therefore classifies
F005 as duplicate/consolidated evidence across B008, B009, and F001 with no candidate
inflation or de-facto double-spend path.
