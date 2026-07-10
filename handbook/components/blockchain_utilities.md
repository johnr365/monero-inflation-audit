---
component: blockchain_utilities
path: src/blockchain_utilities/
owned_paths: ["src/blockchain_utilities/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "blockchain_import.cpp::import_from_file"
  - "blockchain_import.cpp::check_flush"
  - "blockchain_import.cpp::pop_blocks"
  - "bootstrap_file.cpp::BootstrapFile::store_blockchain_raw"
  - "bootstrap_file.cpp::BootstrapFile::seek_to_first_chunk"
  - "bootstrap_file.cpp::BootstrapFile::write_block"
  - "blocksdat_file.cpp::BlocksdatFile::store_blockchain_raw"
  - "blockchain_export.cpp::main"
  - "blockchain_blackball.cpp::main"
  - "blockchain_prune.cpp::main"
  - "blockchain_prune_known_spent_data.cpp::main"
  - "blockchain_stats.cpp::main"
  - "blockchain_usage.cpp::main"
  - "blockchain_ancestry.cpp::main"
  - "blockchain_depth.cpp::main"
risk:
  inflation:           {sev: low,  like: rare, conf: med}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: low,  like: rare, conf: med}
  rpc_wallet_rce_dos:  {sev: none, like: rare, conf: high}
---

## 1. Purpose

`src/blockchain_utilities/` contains a suite of offline administrative CLI tools that operate on the local Monero LMDB blockchain database. The primary tools are: `monero-blockchain-import` (reads a bootstrap file and inserts blocks into the DB), `monero-blockchain-export` (serializes the local chain to a bootstrap file), `monero-blockchain-mark-spent-outputs` (heuristic ring-member analysis to identify likely-spent outputs), `monero-blockchain-prune` (prunes the local DB), `monero-blockchain-prune-known-spent-data` (removes known-spent output data), `monero-blockchain-stats` (summary statistics), `monero-blockchain-usage` (output-usage analysis), `monero-blockchain-ancestry` (transaction ancestor tracing), and `monero-blockchain-depth` (transaction depth query). All tools are invoked locally by an operator and have no P2P or RPC listener surface.

## 2. Key files & symbols

| File | Symbol | Role | Path:line |
|---|---|---|---|
| `blockchain_import.cpp` | `import_from_file` | Main import loop: reads bootstrap file chunks, optionally verifies via `core`, writes to DB | `blockchain_import.cpp:223` |
| `blockchain_import.cpp` | `check_flush` | Accumulates blocks and submits them via `core.handle_incoming_block` with full verification | `blockchain_import.cpp:129` |
| `blockchain_import.cpp` | `pop_blocks` | Pops N blocks from the tip via `BlockchainDB::pop_block` | `blockchain_import.cpp:94` |
| `blockchain_import.cpp` | `get_db_flags_from_mode` | Maps CLI db-mode string to DB flag constants | `blockchain_import.cpp:82` |
| `bootstrap_file.h` | `BootstrapFile` | Class managing read/write of the `.raw` bootstrap file format | `bootstrap_file.h:51` |
| `bootstrap_file.cpp` | `BootstrapFile::store_blockchain_raw` | Iterates chain, calls `write_block` per block, flushes chunks | `bootstrap_file.cpp:264` |
| `bootstrap_file.cpp` | `BootstrapFile::write_block` | Serializes one block + txs + metadata into the output stream | `bootstrap_file.cpp:210` |
| `bootstrap_file.cpp` | `BootstrapFile::seek_to_first_chunk` | Parses file header; validates magic `0x28721586`; returns version and block range | `bootstrap_file.cpp:327` |
| `bootstrap_file.cpp` | `BootstrapFile::count_bytes` | Scans chunk length fields to calculate file offsets | `bootstrap_file.cpp:405` |
| `bootstrap_serialization.h` | `bootstrap::block_package` | Struct holding block + txs + weight + difficulty + coins_generated for one chunk | `bootstrap_serialization.h:87` |
| `bootstrap_serialization.h` | `bootstrap::block_package_1` | Legacy v0 variant of block_package with `uint64_t cumulative_difficulty` | `bootstrap_serialization.h:69` |
| `blocksdat_file.h` | `BlocksdatFile` | Class for exporting a compact hash-of-hashes checkpoint file | `blocksdat_file.h:52` |
| `blocksdat_file.cpp` | `BlocksdatFile::store_blockchain_raw` | Iterates chain, calls `write_block` per hash+weight, writes HOH digest | `blocksdat_file.cpp:133` |
| `blockchain_utilities.h` | `BUFFER_SIZE`, `BLOCKCHAIN_RAW` | Shared constants (2 MB buffer, filename "blockchain.raw") | `blockchain_utilities.h:36–39` |
| `blockchain_export.cpp` | `main` | Opens local DB read-only, calls `store_blockchain_raw` | `blockchain_export.cpp:43` |
| `blockchain_blackball.cpp` | `main` | Heuristic ring-member analysis writing a spent-output cache | `blockchain_blackball.cpp:1` |
| `blockchain_prune.cpp` | `main` | In-place LMDB pruning of blockchain data | `blockchain_prune.cpp:1` |
| `blockchain_prune_known_spent_data.cpp` | `main` | Removes pre-identified spent output data from the DB | `blockchain_prune_known_spent_data.cpp:1` |
| `blockchain_stats.cpp` | `main` | Read-only statistics pass over the DB | `blockchain_stats.cpp:1` |
| `blockchain_usage.cpp` | `main` | Output-usage analysis pass | `blockchain_usage.cpp:1` |
| `blockchain_ancestry.cpp` | `main` | Transaction ancestor tracing | `blockchain_ancestry.cpp:1` |
| `blockchain_depth.cpp` | `main` | Per-transaction minimum depth query | `blockchain_depth.cpp:1` |

## 3. Public surface / entry points

All tools expose only a `main()` entry point invoked from a local shell. There is no network listener, no RPC endpoint, and no shared library interface. The CLI arguments for each tool are registered via `boost::program_options` and parsed in `main()`. Relevant CLI arguments:

- `blockchain_import`: `--input-file`, `--dangerous-unverified-import` (disables `opt_verify`), `--batch`, `--batch-size`, `--block-stop`, `--pop-blocks`, `--drop-hard-fork`, `--resume` — `blockchain_import.cpp:582–638`
- `blockchain_export`: `--output-file`, `--block-start`, `--block-stop`, `--blocksdat` — `blockchain_export.cpp:60–75`
- `blockchain_blackball`: custom LMDB-based spent-cache management — `blockchain_blackball.cpp`
- `blockchain_prune`, `blockchain_prune_known_spent_data`: no extra notable CLI beyond data-dir and log-level
- `blockchain_stats`, `blockchain_usage`, `blockchain_ancestry`, `blockchain_depth`: read-only analysis; args include txid/height selectors

## 4. Inbound relations

These tools are standalone executables; no other Monero component calls into them at runtime. They are built and installed as separate binaries per `CMakeLists.txt:136–333`. No header here is included by other components. The CMake build system links them against `cryptonote_core`, `blockchain_db`, `wallet` (blackball only), `p2p` (prune tools only), `epee`, and Boost libraries — `CMakeLists.txt:140–333`.

## 5. Outbound relations

**CMake `target_link_libraries`** (from `CMakeLists.txt`):

| Tool | Libraries linked |
|---|---|
| `blockchain_import` | `cryptonote_core`, `blockchain_db`, `version`, `epee`, Boost FS/System/Thread, optionally `blocks` |
| `blockchain_export` | `cryptonote_core`, `blockchain_db`, `version`, `epee`, Boost |
| `blockchain_blackball` | `wallet`, `cryptonote_core`, `blockchain_db`, `version`, `epee`, Boost |
| `blockchain_usage/ancestry/depth/stats` | `cryptonote_core`, `blockchain_db`, `version`, `epee`, Boost |
| `blockchain_prune`, `blockchain_prune_known_spent_data` | `cryptonote_core`, `blockchain_db`, `p2p`, `version`, `epee`, Boost |

**Key `#include` dependencies** (representative):
- `blockchain_import.cpp`: `cryptonote_core/cryptonote_core.h` (for `core`), `bootstrap_file.h`, `bootstrap_serialization.h`, `blocks/blocks.h`, `cryptonote_basic/cryptonote_format_utils.h`, `serialization/binary_utils.h` — `blockchain_import.cpp:38–44`
- `bootstrap_file.h`: `cryptonote_basic/cryptonote_basic.h`, `cryptonote_core/blockchain.h` — `bootstrap_file.h:38–39`
- `blocksdat_file.h`: additionally `blockchain_db/blockchain_db.h` — `blocksdat_file.h:40`
- `blockchain_blackball.cpp`: `wallet/ringdb.h`, `cryptonote_core/tx_pool.h` — `blockchain_blackball.cpp:40–41`
- `blockchain_prune.cpp`: `blockchain_db/lmdb/db_lmdb.h`, `common/pruning.h` — `blockchain_prune.cpp:37–38`

## 6. Key data structures

| Type | Owner | Crossing boundary | Notes |
|---|---|---|---|
| `bootstrap::block_package` | `bootstrap_serialization.h:87` | Written by export, read by import | Fields: `block`, `txs`, `block_weight` (size_t), `difficulty_type cumulative_difficulty`, `coins_generated` (uint64_t) |
| `bootstrap::block_package_1` | `bootstrap_serialization.h:69` | Legacy v0 import path | Same as above but `cumulative_difficulty` is `uint64_t` not `difficulty_type` |
| `bootstrap::file_info` | `bootstrap_serialization.h:40` | File header | `major_version`, `minor_version`, `header_size` |
| `bootstrap::blocks_info` | `bootstrap_serialization.h:54` | File header | `block_first`, `block_last`, `block_last_pos` |
| `block_complete_entry` | `cryptonote_basic` (external) | Passed to `core.handle_incoming_block` | Used in `check_flush` at `blockchain_import.cpp:170` |
| `output_data` (blackball) | `blockchain_blackball.cpp:62` | Internal to blackball tool | `amount` + `offset`; used as key in LMDB tables |
| `output_data` (usage) | `blockchain_usage.cpp:44` | Internal to usage tool | `amount` + `index` + `coinbase` + `height` |

`coins_generated` in `block_package` is metadata carried in the bootstrap file for use in no-verify import mode only; it is not verified against actual emission in that path.

## 7. Consensus reachability

**Not consensus-reachable from a remote attacker.** All tools are offline binaries that must be run by a local operator with filesystem access to the Monero data directory. There is no network socket, no P2P message handler, and no RPC interface in any of these tools.

The one indirect path that warrants noting: `blockchain_import` with `--dangerous-unverified-import` **disabled** (the default, `opt_verify = true`) feeds blocks into `cryptonote::core` via `core.handle_incoming_block` (`blockchain_import.cpp:196`), which invokes the full consensus validation stack (`Blockchain::add_new_block`, signature checks, key-image checks, etc.). In that mode, the bootstrap file is an untrusted blob processed through full verification — the same path as P2P block acceptance. However, the attacker must have already placed a malicious file on the operator's local filesystem; a remote-network attacker has no direct path to trigger this.

With `--dangerous-unverified-import` (opt_verify = false), blocks are inserted directly via `BlockchainDB::add_block` (`blockchain_import.cpp:493`) without consensus checks. This skips signature verification and key-image tracking. This path is reachable only via local operator action and is explicitly documented as dangerous (`blockchain_import.cpp:715–723`).

## 8. Trust boundaries & untrusted inputs

| Input | Entry point | File:line |
|---|---|---|
| Bootstrap file path (CLI arg) | `main()` → `import_file_path` | `blockchain_import.cpp:682–687` |
| Bootstrap file bytes (magic, header) | `BootstrapFile::seek_to_first_chunk` | `bootstrap_file.cpp:333–402` |
| Bootstrap file chunk_size field (uint32_t) | `import_from_file` read loop | `blockchain_import.cpp:329–358` |
| Bootstrap file chunk body (block + tx blobs) | `import_from_file` deserialization | `blockchain_import.cpp:392–409` |
| `block_package.coins_generated` field | No-verify path: passed to `add_block` as `coins_generated` | `blockchain_import.cpp:486–493` |
| `block_package.cumulative_difficulty` field | No-verify path: passed to `add_block` | `blockchain_import.cpp:487–493` |
| `block_package.block_weight` field | No-verify path: passed to `get_next_long_term_block_weight` | `blockchain_import.cpp:492` |
| Spent-output file (prune_known_spent_data) | `load_outputs` file read | `blockchain_prune_known_spent_data.cpp:48` |

In all cases the "attacker" must be a local operator or must have tampered with a file that a local operator then imports. There is no remote entry path.

## 9. Per-bug-class risk

### 9.1 inflation

**Label: low / rare / med**

attacker_input: A local operator runs `monero-blockchain-import --dangerous-unverified-import` with a crafted bootstrap file. The `block_package.coins_generated` field in the file is attacker-controlled — `blockchain_import.cpp:488` reads it from the deserialized chunk and passes it unchanged to `BlockchainDB::add_block` at `blockchain_import.cpp:493`.

effect: In no-verify mode, `add_block` records whatever `coins_generated` value the file supplies without recomputing it from actual coinbase outputs. This corrupts the stored cumulative emission counter in LMDB, which is the value returned by `get_block_already_generated_coins`. If a subsequent import or the daemon uses this stored value as an authority, the local node's emission accounting is incorrect — `blockchain_import.cpp:493` (call site); `bootstrap_file.cpp:241` (where the value is captured during export from a legitimate source). The effect is a corrupted local DB, not a network-wide supply break; the honest P2P network would not accept blocks built on this tampered DB without independent verification.

enforcing_check: None in no-verify mode. In default verify mode (`opt_verify = true`), blocks are submitted to `core.handle_incoming_block` which runs full consensus checks including recomputing coinbase amounts — `blockchain_import.cpp:196` and `check_flush` at `blockchain_import.cpp:129`. The no-verify mode prominently warns the operator and imposes a 90-second delay — `blockchain_import.cpp:715–723`.

boundary_condition: `--dangerous-unverified-import` CLI flag must be explicitly passed; default is verify-on (`opt_verify = true` at `blockchain_import.cpp:53`). Severity is anchored low: the effect is a locally corrupted DB under an operator-chosen dangerous mode; it does not affect the consensus of any other node or allow XMR creation on the live network.

### 9.2 double_spend

**Label: none**

non_reachability: All tools are offline local binaries. None process incoming transactions through ring-signature or key-image validation logic here; key-image tracking is handled by `cryptonote_core/blockchain_db` layers that these tools invoke as consumers. No path exists from a remote attacker to trigger a key-image bypass via this component.

### 9.3 chain_split

**Label: none**

non_reachability: These tools do not participate in P2P consensus. They read from or write to a local node's DB; they cannot cause two nodes on the network to disagree on chain validity. A locally corrupted DB (from no-verify import) would cause only the local node to diverge, not a network-wide chain split in the consensus sense.

### 9.4 consensus_dos

**Label: none**

non_reachability: No network listener exists. These are operator-invoked local tools. A crash or hang in any of them does not affect the running `monerod` daemon's ability to accept blocks or transactions, since they are separate processes with no IPC to the daemon during normal operation.

### 9.5 theft_keycompromise

**Label: none**

non_reachability: These tools do not handle private keys, seeds, or wallet key material. `blockchain_blackball` reads ring-member data from the public blockchain and writes a spent-output hint cache (`wallet/ringdb.h`) — it does not extract or weaken private keys. The blackball database is a local privacy aid, not a key store.

### 9.6 privacy_leak

**Label: low / rare / med**

attacker_input: The `monero-blockchain-mark-spent-outputs` tool (`blockchain_blackball.cpp`) performs heuristic ring-member analysis across the full blockchain and writes results to a local `~/.shared-ringdb` LMDB database. The inputs are the public blockchain (accessed via `BlockchainDB`) and optionally additional blockchain files passed on the CLI — `blockchain_blackball.cpp:129–136` (get_default_db_path / file path args).

effect: The tool intentionally reduces the anonymity set by marking ring members as likely spent (`dbi_spent` table — `blockchain_blackball.cpp:56`). If the output database is read by a wallet (via `wallet/ringdb.h`), it influences ring selection and could help an observer narrow linkage. This is the documented purpose of the tool; the risk is that a malicious or misconfigured run could incorrectly mark unspent outputs as spent, degrading ring quality.

enforcing_check: The tool is heuristic, not cryptographic; there is no enforcing check that prevents false positives in the spent-output marking. Incorrect entries in the ringdb degrade privacy but do not break funds — `blockchain_blackball.cpp` (general; exact line for the `dbi_spent` insert not read in detail, see open questions).

boundary_condition: Tool must be run locally by the operator; the shared-ringdb must be read by a wallet to have any privacy effect. `n/a` for HF gate.

### 9.7 rpc_wallet_rce_dos

**Label: none**

non_reachability: No RPC server or wallet daemon interface exists in this component. All tools are single-shot CLI programs that exit after completing their task. No socket is opened, no HTTP server is started, and no external connection is made.

## 10. Open questions / unverified

1. **No-verify `add_block` and DB integrity**: When `--dangerous-unverified-import` is used, `coins_generated` and `cumulative_difficulty` from the file are stored verbatim via `BlockchainDB::add_block`. It is unverified from this source read whether `Blockchain` subsequently re-derives these values from stored block data on re-open, or whether it trusts the stored DB values as authoritative for future emission calculations. If the stored value is authoritative, a crafted bootstrap file could persistently corrupt a node's emission accounting even after the node resumes normal P2P operation.

2. **`block_package_1` vs `block_package` cumulative_difficulty width**: v0 files (`major_version == 0`) store `cumulative_difficulty` as `uint64_t` (`block_package_1`); v1 files use `difficulty_type` (128-bit). The upgrade path at `blockchain_import.cpp:395–408` copies the v0 value into the v1 struct. It is unverified whether any truncation or sign-extension issue could arise when a real post-v1 difficulty value is stored in a v0 file and re-imported.

3. **`blockchain_blackball` false-positive impact on wallets**: The exact conditions under which `blockchain_blackball` marks a ring member as spent, and whether there are known false-positive scenarios, are not fully readable without tracing deeper into the tool's analysis logic beyond what was read here. The effect on wallet ring selection is mediated by `wallet/ringdb`, which is outside this component.

4. **`blockchain_prune` DB version check**: `blockchain_prune.cpp:55` defines `MAX_SUPPORTED_DB_VERSION = 5`. It is unverified whether the prune operation could leave a DB in an inconsistent state if interrupted mid-operation, and whether any integrity-check mechanism detects partial prune on re-open.

5. **`blockchain_prune_known_spent_data` input file trust**: `load_outputs` at `blockchain_prune_known_spent_data.cpp:43` reads a text file of amount/offset pairs without a documented provenance or signature check. The impact of feeding a malicious list here (e.g., pruning unspent outputs) is unverified.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: Single pass; all source files in `src/blockchain_utilities/` were read in full or to sufficient depth to characterize all tools and key data flows.
- **Files read** (all under `$STAGING/monero/src/blockchain_utilities/`):
  - `blockchain_utilities.h`
  - `CMakeLists.txt`
  - `blockchain_import.cpp` (full)
  - `blockchain_export.cpp` (full)
  - `bootstrap_file.h` (full)
  - `bootstrap_file.cpp` (full)
  - `bootstrap_serialization.h` (full)
  - `blocksdat_file.h` (full)
  - `blocksdat_file.cpp` (full)
  - `blockchain_blackball.cpp` (first 200 lines)
  - `blockchain_prune.cpp` (first 80 lines)
  - `blockchain_prune_known_spent_data.cpp` (first 60 lines)
  - `blockchain_stats.cpp` (first 60 lines)
  - `blockchain_usage.cpp` (first 60 lines)
  - `blockchain_ancestry.cpp` (first 60 lines)
  - `blockchain_depth.cpp` (first 60 lines)
- **Contract files read**: `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`, `inputs/DISCLOSURE-excerpt.md`
- **Attestation**: did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims derive from source code and in-tree comments at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
