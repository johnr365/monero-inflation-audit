---
component: checkpoints
path: src/checkpoints/
owned_paths: ["src/checkpoints/**"]
depth: deep
consensus_critical: true
key_symbols:
  - "checkpoints.cpp::cryptonote::checkpoints::add_checkpoint"
  - "checkpoints.cpp::cryptonote::checkpoints::check_block"
  - "checkpoints.cpp::cryptonote::checkpoints::is_in_checkpoint_zone"
  - "checkpoints.cpp::cryptonote::checkpoints::is_alternative_block_allowed"
  - "checkpoints.cpp::cryptonote::checkpoints::init_default_checkpoints"
  - "checkpoints.cpp::cryptonote::checkpoints::load_checkpoints_from_dns"
  - "checkpoints.cpp::cryptonote::checkpoints::load_checkpoints_from_json"
  - "checkpoints.cpp::cryptonote::checkpoints::check_for_conflicts"
  - "checkpoints.cpp::cryptonote::checkpoints::get_max_height"
risk:
  inflation:           {sev: none, like: rare, conf: med}
  double_spend:        {sev: none, like: rare, conf: med}
  chain_split:         {sev: med,  like: rare, conf: med}
  consensus_dos:       {sev: med,  like: rare, conf: med}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: low,  like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: none, like: rare, conf: med}
---

## 1. Purpose

A `checkpoints` instance is a container of `(height -> block hash)` pairs (plus optional
cumulative-difficulty pairs) that pre-define the canonical block at certain heights
(`checkpoints.h:45-52`). Some checkpoints are compiled in; others are loaded at runtime from a JSON
file or via DNS from a checkpoint-hosting server (`checkpoints.h:48-50`). The container provides
hash-agreement checks (`check_block`), a "are we below the highest checkpoint" predicate
(`is_in_checkpoint_zone`), and a reorg-depth constraint (`is_alternative_block_allowed`). It is a
trust input to the `cryptonote_core` Blockchain validator, not a validator itself: it stores and
answers queries about pre-trusted hashes; the Blockchain decides what to do with the answers.

## 2. Key files & symbols

| file | symbol | role | path:line |
|---|---|---|---|
| checkpoints.cpp | `checkpoints::add_checkpoint` | parse+insert a `(height,hash[,difficulty])`; reject conflicting re-add | checkpoints.cpp:77 |
| checkpoints.cpp | `checkpoints::check_block` (3-arg) | does stored hash at `height` equal `h`? returns true if no checkpoint there | checkpoints.cpp:114 |
| checkpoints.cpp | `checkpoints::check_block` (2-arg) | overload discarding `is_a_checkpoint` | checkpoints.cpp:132 |
| checkpoints.cpp | `checkpoints::is_in_checkpoint_zone` | is `height` <= highest checkpoint height? | checkpoints.cpp:109 |
| checkpoints.cpp | `checkpoints::is_alternative_block_allowed` | may an alt block at `block_height` be kept given chain height? | checkpoints.cpp:139 |
| checkpoints.cpp | `checkpoints::init_default_checkpoints` | hard-codes per-nettype compiled-in checkpoints | checkpoints.cpp:196 |
| checkpoints.cpp | `checkpoints::load_checkpoints_from_json` | parse `checkpoints.json`, add heights above current max | checkpoints.cpp:277 |
| checkpoints.cpp | `checkpoints::load_checkpoints_from_dns` | fetch TXT records from MoneroPulse domains, add them | checkpoints.cpp:313 |
| checkpoints.cpp | `checkpoints::load_new_checkpoints` | json then (optional) dns | checkpoints.cpp:369 |
| checkpoints.cpp | `checkpoints::check_for_conflicts` | true unless two sets disagree on a shared height | checkpoints.cpp:184 |
| checkpoints.cpp | `checkpoints::get_max_height` | highest checkpoint height (0 if empty) | checkpoints.cpp:154 |
| checkpoints.cpp | `checkpoints::get_nearest_checkpoint_height` | highest checkpoint <= given height | checkpoints.cpp:161 |
| checkpoints.h | `t_hashline` / `t_hash_json` (in .cpp) | KV-serialized JSON schema for checkpoint file | checkpoints.cpp:52-70 |
| checkpoints.h | `ADD_CHECKPOINT` / `ADD_CHECKPOINT2` macros | assert-wrapped add helpers | checkpoints.h:38-39 |

## 3. Public surface / entry points

All entry points are C++ member functions on `cryptonote::checkpoints` (header `checkpoints.h`);
there is no RPC handler, CLI command, or P2P message owned by this component. Externally callable:

- `add_checkpoint(height, hash_str, difficulty_str="")` — `checkpoints.h:72`.
- `is_in_checkpoint_zone(height)` — `checkpoints.h:85`.
- `check_block(height, h, is_a_checkpoint&)` and `check_block(height, h)` — `checkpoints.h:102,107`.
- `is_alternative_block_allowed(blockchain_height, block_height)` — `checkpoints.h:123`.
- `get_max_height()`, `get_nearest_checkpoint_height(block_height)` — `checkpoints.h:130,138`.
- `get_points()`, `get_difficulty_points()` — `checkpoints.h:145,152`.
- `check_for_conflicts(other)` — `checkpoints.h:164`.
- `init_default_checkpoints(nettype)` — `checkpoints.h:172`.
- `load_new_checkpoints(path, nettype, dns)`, `load_checkpoints_from_json(path)`,
  `load_checkpoints_from_dns(nettype)` — `checkpoints.h:186,195,204`.

Untrusted bytes reach this surface only indirectly: the JSON file content (`load_checkpoints_from_json`,
checkpoints.cpp:277) and DNS TXT records (`load_checkpoints_from_dns`, checkpoints.cpp:313). See §8.

## 4. Inbound relations

The component is consumed almost entirely by `cryptonote_core` (Blockchain + core):

- `cryptonote_core → m_checkpoints.is_alternative_block_allowed(...)` — alt-block admission,
  `cryptonote_core/blockchain.cpp:1934`.
- `cryptonote_core → m_checkpoints.check_block(bei.height, id, is_a_checkpoint)` — alt-block hash
  check; a matching checkpoint on an alt chain triggers a forced reorg to it,
  `cryptonote_core/blockchain.cpp:1982` and the reorg at `blockchain.cpp:2140-2145`.
- `cryptonote_core → m_checkpoints.is_in_checkpoint_zone(blockchain_height)` then `check_block(...)`
  — main-chain block accept path, `cryptonote_core/blockchain.cpp:4030-4037`.
- `cryptonote_core → m_checkpoints.get_difficulty_points()` — `check_difficulty_checkpoints()`,
  `cryptonote_core/blockchain.cpp:986`.
- `cryptonote_core → points.check_block(...)` + rollback — `check_against_checkpoints()`,
  `cryptonote_core/blockchain.cpp:4577-4584`.
- `cryptonote_core → m_checkpoints.load_checkpoints_from_json/_from_dns/check_for_conflicts` —
  `Blockchain::update_checkpoints()`, `cryptonote_core/blockchain.cpp:4601-4629`.
- `cryptonote_core → checkpoints::init_default_checkpoints(nettype)` and `set_checkpoints(...)` —
  `cryptonote_core/cryptonote_core.cpp:367-372`; periodic refresh `core::update_checkpoints`,
  `cryptonote_core/cryptonote_core.cpp:267-294`.
- `rpc → m_core.get_checkpoints().get_max_height()` — bootstrap-daemon height gate,
  `rpc/core_rpc_server.cpp:2358`.
- `blockchain_utilities → core.disable_dns_checkpoints(true)` for import,
  `blockchain_utilities/blockchain_import.cpp:731`.

## 5. Outbound relations

CMake (`CMakeLists.txt:42-53`) links `checkpoints` against `common`, `cncrypto`, and Boost
(`date_time`, `program_options`, `serialization`, `filesystem`, `system`, `thread`).

`#include` (checkpoints.cpp:31-40, checkpoints.h:32-36):
- `crypto/hash.h` — `crypto::hash`, `crypto::null_hash` (checkpoints.h:34).
- `cryptonote_config.h` — `network_type`, MAINNET/TESTNET/STAGENET (checkpoints.h:35).
- `cryptonote_basic/difficulty.h` — `difficulty_type` (checkpoints.h:36).
- `common/dns_utils.h` — `tools::dns_utils::load_txt_records_from_dns` (checkpoints.cpp:33,336).
- `string_tools.h` — `epee::string_tools::hex_to_pod` for hash parsing (checkpoints.cpp:34,80,358).
- `storages/portable_storage_template_helper.h` + `serialization/keyvalue_serialization.h` — epee
  JSON load (`load_t_from_json_file`) for the checkpoints file (checkpoints.cpp:35-36,291).
- `boost/filesystem` — file-exists probe (checkpoints.cpp:38,280).
- `misc_log_ex.h` + `CHECK_AND_ASSERT*` macros — logging/assert (checkpoints.h:33).

## 6. Key data structures

- `std::map<uint64_t, crypto::hash> m_points` (checkpoints.h:207) — the canonical
  `height -> block-hash` table. Ordered map; `--m_points.end()` / `rbegin()` give the highest
  checkpoint (checkpoints.cpp:111,158).
- `std::map<uint64_t, difficulty_type> m_difficulty_points` (checkpoints.h:208) — optional
  `height -> cumulative difficulty` used by `Blockchain::check_difficulty_checkpoints`.
- `t_hashline { uint64_t height; std::string hash; }` (checkpoints.cpp:52-60) and
  `t_hash_json { vector<t_hashline> hashlines; }` (checkpoints.cpp:65-70) — KV-serialized schema of
  the on-disk/DNS checkpoint records; `hash` is a hex string parsed by `hex_to_pod`.

Consensus-relevant field: each `m_points[height]` is the hash that a block at `height` MUST equal to
be accepted inside the checkpoint zone (checkpoints.cpp:121-128, enforced at blockchain.cpp:4032).

## 7. Consensus reachability

Reachable, but as a constraint that can only REJECT, not accept arbitrary blocks. Shortest path to a
block accept-or-reject decision:

1. `Blockchain::handle_block_to_main_chain` computes `blockchain_height` and PoW, then at
   `blockchain.cpp:4030` calls `m_checkpoints.is_in_checkpoint_zone(blockchain_height)`
   (checkpoints.cpp:109-112).
2. If in zone, `m_checkpoints.check_block(blockchain_height, id)` (checkpoints.cpp:132→114). If the
   stored hash exists and does not equal `id`, it returns false → `bvc.m_verifivation_failed = true;
   goto leave;` (blockchain.cpp:4032-4036) → block rejected.
3. For alt blocks: `is_alternative_block_allowed` (blockchain.cpp:1934, checkpoints.cpp:139-152)
   rejects alt blocks at or below the last checkpoint before chain tip; and a checkpoint that
   matches on an alt chain forces a reorg onto it (blockchain.cpp:1982,2140-2145).

Note the explicit comment (blockchain.cpp:3976-3981): PoW validation was deliberately moved OUT of
the checkpoint-zone shortcut, so PoW is checked even below checkpoints. The separate
`PER_BLOCK_CHECKPOINT` fast-sync hash table (blockchain.cpp:3987-4006,5454+) is a different mechanism
(compiled-in block hashes via `GetCheckpointsCallback`), not owned by this component.

Because `check_block` returns `true` when there is NO checkpoint at a height (checkpoints.cpp:116-119),
this component never causes acceptance of a block that other rules would reject — it can only add a
rejection. That caps inflation/double_spend at `none` here (no path to make value appear; §9).

## 8. Trust boundaries & untrusted inputs

The checkpoint hashes themselves are a trust input. Three provenance classes:

- **Compiled-in** (`init_default_checkpoints`, checkpoints.cpp:196-275): hard-coded constants in the
  binary; not attacker-controlled at runtime (trusted as part of the release).
- **JSON file** (`load_checkpoints_from_json`, checkpoints.cpp:277-311): reads
  `checkpoints.json` from the data dir (`JSON_HASH_FILE_NAME`, checkpoints.h:40; path set in
  cryptonote_core.cpp:374-377). Local-filesystem trust boundary — an attacker who can write that
  file is already local. Only heights ABOVE the current hard-coded max are honored
  (checkpoints.cpp:300-301), so the file cannot rewrite a compiled-in checkpoint.
- **DNS TXT records** (`load_checkpoints_from_dns`, checkpoints.cpp:313-367): the genuinely remote,
  network-attacker-adjacent input. Records come from four MoneroPulse domains
  (checkpoints.cpp:318-334) via `tools::dns_utils::load_txt_records_from_dns`
  (checkpoints.cpp:336). Each record is `"<height>:<hex-hash>"` parsed at checkpoints.cpp:341-363.
  The DNSSEC + quorum gate lives in the dependency, not here: `load_txt_records_from_dns` discards
  records whose DNSSEC is unavailable or invalid (`common/dns_utils.cpp:506-515`), requires >=2 valid
  responders (dns_utils.cpp:534-538), and requires a `> N/2` majority of byte-identical record sets
  (dns_utils.cpp:556-560). So a single spoofed resolver cannot inject a checkpoint without breaking
  DNSSEC for a majority of the MoneroPulse domains.

In-component robustness: a DNS/JSON record that conflicts with an already-stored hash at the same
height is REJECTED by `add_checkpoint` (checkpoints.cpp:84-87) — DNS cannot overwrite a compiled-in
or earlier checkpoint, only add new heights.

## 9. Per-bug-class risk

### inflation — none
`non_reachability:` This component only stores trusted hashes and answers equality queries; on the
accept path it can only force a REJECT (blockchain.cpp:4032-4036) and returns `true` where no
checkpoint exists (checkpoints.cpp:116-119). It never authorizes outputs, amounts, or emission, so
no path makes XMR appear. Emission/supply checks live in cryptonote_core, not here.

### double_spend — none
`non_reachability:` No key-image, ring, or output-spent state is read or written here (no such
fields exist in `m_points`/`m_difficulty_points`, checkpoints.h:207-208). Key-image tracking is
enforced in blockchain_db/cryptonote_core; a checkpoint can only reject a block, never permit
re-spending an output.

### chain_split — med (like: rare, conf: med)
- `attacker_input:` DNS TXT records `"<height>:<hash>"` from the MoneroPulse domains, parsed and
  added at `checkpoints.cpp:339-363` via `load_txt_records_from_dns` (checkpoints.cpp:336).
- `effect:` A checkpoint hash that nodes accept fixes the canonical block at a height; a *bogus*
  hash accepted by some nodes but not others would make those nodes reject the honest chain there
  (`check_block` false → reject, blockchain.cpp:4032-4036) or force a reorg to an alt chain
  (blockchain.cpp:2140-2145) — i.e. consensus divergence between updated/non-updated nodes.
- `enforcing_check:` DNSSEC validity + 2-responder minimum + `>N/2` majority quorum
  (`common/dns_utils.cpp:506-515,534-538,556-560`); plus `check_for_conflicts`/`add_checkpoint`
  conflict rejection so a new record cannot overwrite an existing height
  (checkpoints.cpp:84-87,184-193); plus the fact that by default DNS checkpoints are NOT enforced
  (`enforce-dns-checkpointing` defaults to `false`, cryptonote_core.cpp:143-147), so in the default
  path DNS conflicts only log a warning via `check_against_checkpoints(..., false)`
  (blockchain.cpp:4615-4626,4586-4589) rather than roll back.
- `boundary_condition:` MAINNET only and `!m_disable_dns_checkpoints` for the periodic refresh
  (cryptonote_core.cpp:269); DNS rollback only when the operator opts in with
  `--enforce-dns-checkpointing` (cryptonote_core.cpp:143-147, blockchain.cpp:4608-4614,4580-4584).
  Severity capped at `med` (not high) by the counterfactual: even with DNSSEC absent, the quorum and
  conflict gates remain, the compiled-in checkpoints are immutable from this surface, and the default
  config never rolls back on a DNS hash; this is a partial-trust input under a multi-control gate,
  not an unguarded one.

### consensus_dos — med (like: rare, conf: med)
- `attacker_input:` DNS TXT records as above (checkpoints.cpp:339-363).
- `effect:` If an enforcing node (operator ran `--enforce-dns-checkpointing`) accepts a DNS
  checkpoint that disagrees with its synced chain, `check_against_checkpoints(..., enforce=true)`
  rolls the chain back to `pt.first - 2` (blockchain.cpp:4580-4584); `core::update_checkpoints`
  calls `graceful_exit()` if loading "anything fishy" returns false (cryptonote_core.cpp:288-292) —
  liveness impact (rollback / node shutdown) without a supply break.
- `enforcing_check:` Same DNSSEC + quorum + conflict gates as above
  (dns_utils.cpp:506-560, checkpoints.cpp:84-87); the rollback path is reachable only past those
  gates. `add_checkpoint` also rejects unparseable/duplicate-conflicting entries
  (checkpoints.cpp:80-87), bounding malformed-input DoS.
- `boundary_condition:` Opt-in `--enforce-dns-checkpointing` (default false, cryptonote_core.cpp:146)
  and MAINNET/non-disabled DNS (cryptonote_core.cpp:269). Severity `med` because the high-impact
  rollback/exit is gated behind a non-default operator flag AND the DNSSEC quorum.

### theft_keycompromise — none
`non_reachability:` No private keys, signatures, seeds, or wallet material are handled in this
component (only block-hash constants; checkpoints.h:207-208). No code path reads or derives key
material.

### privacy_leak — low (like: poss, conf: med)
- `attacker_input:` n/a as an injected payload; the exposure is outbound — at startup/refresh the
  node issues DNS TXT queries to the MoneroPulse domains (checkpoints.cpp:318-336) and may read a
  local `checkpoints.json`.
- `effect:` A network observer of the (DNSSEC-signed but not necessarily encrypted) DNS lookups can
  infer that the host runs a Monero daemon and roughly when it syncs/refreshes (3600s/600s cadence,
  cryptonote_core.cpp:274-283). This is metadata, not deanonymization of transactions/outputs.
- `enforcing_check:` none found in this component (queries are plaintext DNS by design); the
  operator can disable via `--disable-dns-checkpoints` (cryptonote_core.cpp:120-122,383).
- `boundary_condition:` MAINNET and `!m_disable_dns_checkpoints` (cryptonote_core.cpp:269). Severity
  `low`: it leaks daemon-presence metadata, not ring/stealth/amount privacy.

### rpc_wallet_rce_dos — none
`non_reachability:` This component exposes no RPC handler and no wallet input surface (§3); the only
RPC touchpoint is a read of `get_max_height()` (rpc/core_rpc_server.cpp:2358), which returns a
`uint64_t` and cannot be driven to RCE/DoS. JSON parsing uses epee `load_t_from_json_file` on a
local trusted file (checkpoints.cpp:291), not on remote RPC bodies.

## 10. Open questions / unverified

- The DNSSEC/quorum strength is entirely delegated to `common/dns_utils.cpp:478-566`; whether a
  state-level adversary controlling DNS infrastructure for a majority of MoneroPulse zones can pass
  the `>N/2` byte-identical quorum (dns_utils.cpp:556-560) is outside this component and depends on
  the trust model of those four zones — cross-walk to the `common`/dns component.
- `is_alternative_block_allowed` is annotated `//FIXME: is this the desired behavior?`
  (checkpoints.cpp:138) and the reorg-on-alt-checkpoint path is annotated `//FIXME: is it even
  possible for a checkpoint to show up not on the main chain?` (blockchain.cpp:2139). The exact
  reachability of a *matching* alt-chain checkpoint (which would force a reorg) was not fully traced
  from this component alone; needs the blockchain alt-chain walk cross-walk.
- `load_checkpoints_from_dns` returns `true` even when `load_txt_records_from_dns` fails
  (checkpoints.cpp:336-337, with an in-tree `// why true ?` comment) — confirm in cryptonote_core
  whether a silent DNS-fetch failure is correctly treated as "no new checkpoints" vs. masking an
  error (cryptonote_core.cpp:288-292 graceful_exit only fires on `res == false`).
- The compiled-in checkpoint constants (checkpoints.cpp:196-274) are trusted by construction; their
  correctness vs. the real mainnet history is not verifiable from source alone.

## 11. Provenance

- Model: Claude Opus 4.8 (1M context). Single blind page-build pass.
- Files read (source, pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`): `src/checkpoints/checkpoints.h`,
  `src/checkpoints/checkpoints.cpp`, `src/checkpoints/CMakeLists.txt`;
  for relations only: `src/cryptonote_core/blockchain.cpp` (checkpoint call sites, lines ~983-1006,
  1925-2145, 3965-4064, 4561-4636, 5454+), `src/cryptonote_core/cryptonote_core.cpp` (lines
  ~120-148, 229-294, 320-383, 451-723), `src/common/dns_utils.cpp` (lines ~298-566),
  `src/rpc/core_rpc_server.cpp:2358`, and grep across `src/` for caller enumeration.
- Inputs read: `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`,
  `inputs/DISCLOSURE-excerpt.md`.
- Attestation: I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/
  TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims derive from source code and
  in-tree comments at the pin.
