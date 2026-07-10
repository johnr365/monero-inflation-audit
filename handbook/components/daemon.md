---
component: daemon
path: src/daemon/
owned_paths: ["src/daemon/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "main.cpp::main"
  - "daemon.cpp::t_daemon::run"
  - "command_server.cpp::t_command_server::t_command_server"
  - "command_parser_executor.cpp::t_command_parser_executor::start_mining"
  - "rpc_command_executor.h::t_rpc_command_executor"
  - "executor.cpp::t_executor::run_interactive"
  - "command_line_args.h::daemon_args"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: low,  like: rare, conf: med}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: none, like: rare, conf: high}
  rpc_wallet_rce_dos:  {sev: low,  like: poss, conf: med}
---

## 1. Purpose

`src/daemon/` is the entry-point and orchestration layer for the `monerod` binary. It parses command-line arguments and config files, instantiates and connects the core subsystems (`cryptonote::core`, `t_cryptonote_protocol_handler`, `nodetool::node_server`, `core_rpc_server`, ZMQ server), and runs the daemon event loop. It also provides the interactive operator CLI: a command server (`t_command_server`) that exposes ~35 named commands, each parsed by `t_command_parser_executor` and dispatched through `t_rpc_command_executor`, which either calls the RPC server in-process or over HTTP. This component contains no consensus logic itself; it is pure glue.

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| `main.cpp` | `main` | Binary entry point: arg parsing, config file loading, command dispatch or daemonize | `main.cpp:125` |
| `main.cpp` | `parse_public_rpc_port` | Validates public-node RPC port/address; throws if restricted RPC not enabled | `main.cpp:59` |
| `daemon.cpp` | `t_daemon::run` | Starts core, RPC, ZMQ, P2P; blocks on P2P event loop | `daemon.cpp:231` |
| `daemon.cpp` | `t_internals` (struct) | Owns `t_core`, `t_protocol`, `t_p2p`, `t_rpc` vector, ZMQ internals | `daemon.cpp:102` |
| `command_server.cpp` | `t_command_server::t_command_server` | Registers ~35 operator CLI commands to `epee::console_handlers_binder` | `command_server.cpp:42` |
| `command_server.cpp` | `t_command_server::process_command_vec` | Top-level entry for positional CLI commands from `main` | `command_server.cpp:341` |
| `command_parser_executor.cpp` | `t_command_parser_executor::start_mining` | Parses address/thread-count/flags; delegates to `t_rpc_command_executor::start_mining` | `command_parser_executor.cpp:369` |
| `command_parser_executor.cpp` | `t_command_parser_executor::ban` | Parses IP/subnet ban-list from file or single arg | `command_parser_executor.cpp:657` |
| `rpc_command_executor.h` | `t_rpc_command_executor` | Executes commands either via HTTP `tools::t_rpc_client` or direct `core_rpc_server*` call | `rpc_command_executor.h:53` |
| `executor.cpp` | `t_executor::run_interactive` | Creates `t_daemon` and calls `run(true)` to enable interactive shell | `executor.cpp:73` |
| `command_line_args.h` | `daemon_args` namespace | Declares all CLI argument descriptors (ZMQ, proxy, log, etc.) | `command_line_args.h:38` |
| `core.h` | `t_core` | RAII wrapper: constructs `cryptonote::core`, calls `core.init()`, provides `get()` | `core.h:43` |
| `rpc.h` | `t_rpc` | RAII wrapper: constructs `core_rpc_server`, calls `init()` and `run(2, false)` | `rpc.h:44` |
| `p2p.h` | `t_p2p` | RAII wrapper: constructs `nodetool::node_server`, calls `init()` and `run()` | `p2p.h:44` |
| `protocol.h` | `t_protocol` | RAII wrapper: constructs `t_cryptonote_protocol_handler`, wires `set_p2p_endpoint` | `protocol.h:43` |

## 3. Public surface / entry points

**Binary entry:**
- `main(int argc, char const * argv[])` — `main.cpp:125`. Parses boost `program_options`, loads config file, optionally dispatches a one-shot command via `t_command_server::process_command_vec`, otherwise calls `daemonizer::daemonize(…, t_executor{…}, vm)`.

**Operator CLI commands** (registered in `command_server.cpp:54–334`, dispatched via `epee::console_handlers_binder`):
- Query/display: `print_height`, `print_bc`, `print_block`, `print_tx`, `print_cn`, `print_pl`, `print_pl_stats`, `print_pool`, `print_pool_sh`, `print_pool_stats`, `status`, `diff`, `sync_info`, `alt_chain_info`, `bc_dyn_stats`, `print_coinbase_tx_sum`, `output_histogram`, `hard_fork_info`, `mining_status`, `print_net_stats`, `print_status`, `version`, `bans`, `banned`
- State-mutating: `start_mining`, `stop_mining`, `save`, `set_log`, `limit`, `limit_up`, `limit_down`, `out_peers`, `in_peers`, `ban`, `unban`, `flush_txpool`, `flush_cache`, `update`, `relay_tx`, `pop_blocks`, `prune_blockchain`, `check_blockchain_pruning`, `set_bootstrap_daemon`, `stop_daemon` / `exit`

**Interactive shell** (when `--non-interactive` is absent): `t_command_server::start_handling` — `command_server.cpp:351`.

**ZMQ RPC** — `zmq_internals::server` instantiated via `daemon.cpp:140`; wraps `rpc::DaemonHandler` pointing at the same `core`/`p2p` objects. Bind address gated by `verify_zmq_rpc_bind` (`daemon.cpp:64`).

## 4. Inbound relations

- `daemonizer/daemonizer` calls `t_executor::create_daemon` / `run_non_interactive` / `run_interactive` — `executor.cpp:57–77`.
- No external component `#include`s any `src/daemon/` header; this component is a leaf caller.

## 5. Outbound relations

**CMake `target_link_libraries`** (`CMakeLists.txt:49–70`): `rpc`, `blockchain_db`, `cryptonote_core`, `cncrypto`, `common`, `p2p`, `cryptonote_protocol`, `daemonizer`, `serialization`, `daemon_rpc_server`, `libzmq`, `boost_{filesystem,program_options,regex,system}`.

**Key `#include` chains:**
- `main.cpp` → `cryptonote_core/cryptonote_core.h`, `rpc/core_rpc_server.h`, `daemon/command_server.h`, `daemon/executor.h`, `p2p/net_node.h`, `daemonizer/daemonizer.h` (`main.cpp:31–47`)
- `daemon.cpp` → `rpc/daemon_handler.h`, `rpc/zmq_server.h`, `daemon/{core,p2p,protocol,rpc}.h` (`daemon.cpp:37–49`)
- `rpc_command_executor.h` → `common/rpc_client.h`, `rpc/core_rpc_server.h`, `cryptonote_basic/cryptonote_basic.h` (`rpc_command_executor.h:43–46`)
- `command_parser_executor.h` → `daemon/rpc_command_executor.h`, `rpc/core_rpc_server.h` (`command_parser_executor.h:41–44`)

## 6. Key data structures

This component owns no novel data structures; it wires existing types:

- `boost::program_options::variables_map vm` — holds all parsed CLI/config-file args; passed by const-ref throughout init chain (`main.cpp:180`, `daemon.cpp:111`).
- `daemonize::t_internals` — plain struct owning `t_core`, `t_protocol`, `t_p2p`, `vector<unique_ptr<t_rpc>>`, `unique_ptr<zmq_internals>` (`daemon.cpp:102–188`). Lifetime = process lifetime.
- `daemon_args` namespace — `command_line::arg_descriptor<T>` instances for each CLI flag (ZMQ bind address/port, proxy, log level/file, public-node, etc.) (`command_line_args.h:38–153`).
- `epee::console_handlers_binder m_command_lookup` — maps string command names to `std::function<bool(vector<string>)>` callbacks (`command_server.h:52`).

No consensus-critical fields (e.g. key images, commitment accumulators, emission values) originate or are stored in this component.

## 7. Consensus reachability

**Not consensus-reachable.** The daemon layer does not participate in any block or transaction accept-or-reject decision. All paths from operator commands or CLI arguments terminate in `core_rpc_server` or `cryptonote::core` methods that belong to other components; this component only constructs and wires those components and forwards operator instructions to them. There is no direct path from `src/daemon/` code to a block/tx validation outcome. Reachability cap applies: `inflation`, `double_spend`, and `chain_split` are bounded at `none`.

## 8. Trust boundaries & untrusted inputs

| Input | Entry point | file:line |
|---|---|---|
| CLI arguments `argv[]` | `main(int argc, char const * argv[])` | `main.cpp:125` |
| Config file contents | `po::parse_config_file(config_path…)` | `main.cpp:215` |
| Operator interactive shell tokens | `epee::console_handlers_binder::process_command_str` (via `t_command_server`) | `command_server.cpp:337` |
| Ban-list file contents (IP/subnet strings) | `t_command_parser_executor::ban` — reads file line by line | `command_parser_executor.cpp:696` |
| DNS TXT record for mining address | `tools::dns_utils::get_account_address_as_str_from_url` inside `start_mining` | `command_parser_executor.cpp:386` |

All CLI and interactive inputs are parsed locally and either rejected with error messages or passed as typed values (integers, `crypto::hash`, `crypto::key_image`, `account_public_address`) to lower-level components. The ZMQ and HTTP RPC surfaces belong to `rpc/` (`daemon_rpc_server`), not this component.

## 9. Per-bug-class risk

### inflation
Label: `none`
`non_reachability:` This component contains no emission calculation, no coinbase amount computation, and no proof/signature verification. All inflation-relevant logic lives in `cryptonote_core` and `ringct`. There is no path from any code in `src/daemon/` to a supply change. Reachability cap enforces `none`.

### double_spend
Label: `none`
`non_reachability:` Key-image tracking and spent-output checking are performed inside `cryptonote_core/blockchain.cpp`. The daemon layer never reads or writes the key-image set; it only forwards operator queries (`is_key_image_spent` → RPC query for display only, `command_parser_executor.cpp:319`). No path to a double-spend decision exists here.

### chain_split
Label: `none`
`non_reachability:` Block acceptance and chain-selection logic resides in `cryptonote_core/blockchain.cpp`. The `pop_blocks` command can roll back the local chain but requires operator access and only modifies the local node's view; it cannot cause a network-wide consensus divergence. No consensus-critical validation code exists in `src/daemon/`.

### consensus_dos
Label: `{sev: low, like: rare, conf: med}`

- `attacker_input:` An operator-controlled argument to `set_bootstrap_daemon` (address + optional proxy) accepted by `t_command_parser_executor::set_bootstrap_daemon` at `command_parser_executor.cpp:989`, forwarded as raw strings to `t_rpc_command_executor::set_bootstrap_daemon` at `rpc_command_executor.h:166`.
- `effect:` If the bootstrap-daemon address is set to a malicious node, subsequent wallet clients connecting through the daemon may receive incorrect chain data; the local daemon itself is not halted but could propagate stale height information. Indirect liveness impact only. (`command_server.cpp:322–327`)
- `enforcing_check:` No format validation of the bootstrap address string is performed inside `src/daemon/`; validation (if any) is deferred to the HTTP client layer in `rpc/`.
- `boundary_condition:` Requires operator-level access to the interactive shell or the ability to supply CLI arguments at startup; not reachable from an unauthenticated network path. (`main.cpp:323–357`)

Severity is capped at `low` because (a) this requires local operator access, (b) the daemon itself is not crashed or wedged, and (c) the actual propagation effect depends on `rpc/` client behaviour outside this component.

### theft_keycompromise
Label: `none`
`non_reachability:` No private key material is handled in `src/daemon/`. Wallet keys live in `wallet/`; the RPC login credential (`tools::login`) parsed at `main.cpp:329` is used only for HTTP-digest authentication to the RPC server, not for spending authority. Mining reward address is validated for format only (`command_parser_executor.cpp:379–416`) and passed to the mining subsystem without being stored.

### privacy_leak
Label: `none`
`non_reachability:` No ring-signature members, stealth addresses, or output commitments are processed in this component. Operator commands that display transaction or block data (`print_tx`, `print_block`) relay information already stored in the public blockchain; they do not expose wallet-level linking data. Output histogram queries (`command_parser_executor.cpp:780`) operate on public chain statistics.

### rpc_wallet_rce_dos
Label: `{sev: low, like: poss, conf: med}`

- `attacker_input:` CLI arguments or interactive-shell tokens supplied to `t_command_parser_executor::ban` when reading a ban-list file: the file path is taken from `args[0]` (prefixed `@`) at `command_parser_executor.cpp:681–729`; file contents (IP/subnet strings, comment lines) are read without a line-length or total-size cap.
- `effect:` A very large ban-list file could exhaust memory or cause a long blocking read on the operator's terminal, effectively hanging the interactive shell. This is a local DoS of the operator session, not a remote code-execution path. (`command_parser_executor.cpp:696–729`)
- `enforcing_check:` No file-size check or line-count limit is present in `src/daemon/command_parser_executor.cpp`; the only per-line guard is whitespace trimming and `#`-comment stripping.
- `boundary_condition:` Requires operator access to the running daemon's interactive shell or ability to pass CLI arguments; not reachable from unauthenticated network. (`main.cpp:346`)

Severity is `low` because this is limited to a local operator session DoS and requires local privilege to trigger.

## 10. Open questions / unverified

1. **`t_rpc_command_executor` in-process vs. HTTP mode**: When `is_rpc == false` and a live `core_rpc_server*` is passed (interactive daemon mode, `daemon.cpp:263`), calls bypass HTTP entirely. Whether the in-process `core_rpc_server` method dispatch applies the same authentication/restriction logic as the HTTP path was not confirmed from `src/daemon/` alone; this depends on `rpc/core_rpc_server.cpp` internals.
2. **ZMQ `restricted` flag semantics**: `daemon_args::arg_restricted_zmq_rpc` is read and passed as `bool restricted` to `zmq_internals` (`daemon.cpp:139`), but what methods are filtered is defined in `rpc/daemon_handler.*`, outside this component.
3. **DNS lookup in `start_mining`**: `dns_utils::get_account_address_as_str_from_url` at `command_parser_executor.cpp:386` makes an external DNS/TXT query without DNSSEC enforcement visible here; the `dnssec_valid` result is captured but the lambda passed always picks `addresses[0]` regardless of its value. Whether DNSSEC validation failure is surfaced to the user depends on `common/dns_utils` implementation.
4. **Ban-list file DoS**: No line or byte limit on ban-list file reads was found; the practical impact and whether the file descriptor is closed on error paths were not confirmed from code alone.
5. **`public_rpc_port` advertisement**: Port is set via `p2p.get().set_rpc_port(public_rpc_port)` at `daemon.cpp:275`; whether the advertised port matches the actually bound port when multiple RPC servers exist (main + restricted) was not traced into `p2p/`.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: 1 (single read-and-write pass)
- **Files read** (all from `src/daemon/` at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`):
  - `CMakeLists.txt`, `main.cpp`, `daemon.h`, `daemon.cpp`, `executor.h`, `executor.cpp`
  - `command_server.h`, `command_server.cpp`
  - `command_parser_executor.h`, `command_parser_executor.cpp`
  - `rpc_command_executor.h`, `rpc_command_executor.cpp` (first 100 lines)
  - `command_line_args.h`, `core.h`, `rpc.h`, `p2p.h`, `protocol.h`
  - Template/schema inputs: `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`, `inputs/DISCLOSURE-excerpt.md`

**Attestation**: This page was derived from source code and in-tree comments only. The author did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). No credible inflation or double-spend candidate was found in this component; the component is not consensus-reachable and contains no cryptographic validation logic.
