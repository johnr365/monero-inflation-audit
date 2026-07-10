---
component: daemonizer
path: src/daemonizer/
owned_paths: ["src/daemonizer/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "daemonizer.h::daemonizer::daemonize"
  - "posix_fork.cpp::posix::fork"
  - "windows_service_runner.h::windows::t_service_runner::run"
  - "windows_service.cpp::windows::install_service"
  - "posix_daemonizer.inl::daemonizer::init_options"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: none, like: rare, conf: high}
  rpc_wallet_rce_dos:  {sev: none, like: rare, conf: high}
---

## 1. Purpose

The `daemonizer` component provides OS-level process-management glue that detaches the Monero
daemon (and wallet RPC server) from the controlling terminal and optionally installs it as a
persistent background service. On POSIX systems it performs a classic double-fork with `setsid`
to create a session-leader-free daemon process and writes an optional PID file. On Windows
(MinGW builds) it wraps the Windows Service Control Manager API to install, start, stop, and
uninstall the daemon as a Win32 service. The component is entirely startup-time infrastructure;
once the child process is running it hands off to the executor supplied by the caller and plays
no further role.

## 2. Key files & symbols

| file | symbol | role | path:line |
|---|---|---|---|
| `daemonizer.h` | `daemonizer::daemonize<T_executor>` | Top-level template; dispatches to POSIX or Windows inline | `daemonizer.h:57` |
| `daemonizer.h` | `daemonizer::init_options` | Registers platform CLI flags into boost::program_options | `daemonizer.h:39` |
| `daemonizer.h` | `daemonizer::get_default_data_dir` | Returns platform-appropriate default data directory | `daemonizer.h:44` |
| `daemonizer.h` | `daemonizer::arg_non_interactive` | CLI flag `--non-interactive` | `daemonizer.h:63` |
| `posix_fork.h` | `posix::fork` | Declaration of double-fork/setsid routine | `posix_fork.h:36` |
| `posix_fork.cpp` | `posix::fork` | Double-fork, setsid, PID file write, stdio redirect | `posix_fork.cpp:36` |
| `posix_daemonizer.inl` | `daemonizer::daemonize<T_executor>` (POSIX impl) | Calls `posix::fork`, then `executor.create_daemon(vm).run()` | `posix_daemonizer.inl:76` |
| `posix_daemonizer.inl` | `arg_detach` / `arg_pidfile` | POSIX-only `--detach` and `--pidfile` CLI flags | `posix_daemonizer.inl:44-51` |
| `windows_daemonizer.inl` | `daemonizer::daemonize<T_executor>` (Windows impl) | Dispatches service install/start/stop/uninstall or interactive | `windows_daemonizer.inl:130` |
| `windows_service.h` | `windows::install_service` / `start_service` / `stop_service` / `uninstall_service` | Win32 SCM wrappers — declarations | `windows_service.h:47-60` |
| `windows_service.cpp` | `windows::install_service` | Creates a `SERVICE_WIN32_OWN_PROCESS` / `SERVICE_AUTO_START` entry | `windows_service.cpp:166` |
| `windows_service.cpp` | `windows::check_admin` / `ensure_admin` | Token membership check; relaunches via `ShellExecuteEx` "runas" | `windows_service.cpp:108-164` |
| `windows_service_runner.h` | `windows::t_service_runner<T_handler>` | Template class; registers service main with SCM, calls handler.run()/stop() | `windows_service_runner.h:54` |

## 3. Public surface / entry points

All public surface is through the single header `daemonizer/daemonizer.h`, which includes the
appropriate platform-specific `.inl` at the bottom.

- `daemonizer::init_options(hidden_options, normal_options)` — called at option-parse time to add
  platform flags (`--detach`, `--pidfile` on POSIX; `--install-service`, `--start-service`, etc.
  on Windows). `daemonizer.h:39`.
- `daemonizer::get_default_data_dir()` — returns `boost::filesystem::path`. `daemonizer.h:44`.
- `daemonizer::get_relative_path_base(vm)` — returns base for relative path resolution.
  `daemonizer.h:47`.
- `daemonizer::daemonize<T_executor>(argc, argv, executor, vm)` — the main entry point;
  branches on CLI flags, forks or registers service, invokes executor. `daemonizer.h:57`.
- `daemonizer::arg_non_interactive` — exported `arg_descriptor<bool>` for use by callers.
  `daemonizer.h:63`.

No RPC handlers. No network-facing surface. No P2P message handlers.

## 4. Inbound relations

| from component | symbol used | caller file:line |
|---|---|---|
| `daemon` (monerod main) | `daemonizer::init_options`, `daemonizer::daemonize`, `daemonizer::get_default_data_dir`, `daemonizer::arg_non_interactive` | `src/daemon/main.cpp:40,163,165,362` |
| `daemon` (CLI arg defs) | `daemonizer::get_default_data_dir` | `src/daemon/command_line_args.h:34,44,48,51,59,63,66` |
| `wallet/wallet_rpc_server` | `daemonizer::init_options`, `daemonizer::daemonize`, `daemonizer::arg_non_interactive` | `src/wallet/wallet_rpc_server.cpp:58,5144,5146,5170` |

No other components in `src/` include or call into `daemonizer/`.

## 5. Outbound relations

From `CMakeLists.txt` (lines 67-73), the `daemonizer` library links:

- `common` — uses `tools::get_default_data_dir()`, `tools::success_msg_writer()`,
  `tools::fail_msg_writer()` (`posix_daemonizer.inl:65`, `windows_service.cpp:90,124,214`).
- `${Boost_FILESYSTEM_LIBRARY}` — `boost::filesystem::path`, `boost::filesystem::absolute`.
- `${Boost_PROGRAM_OPTIONS_LIBRARY}` — `boost::program_options::variables_map`,
  `command_line::has_arg`, `command_line::get_arg`.

`#include` dependencies (non-stdlib):
- `common/command_line.h` (`daemonizer.h:35`)
- `common/scoped_message_writer.h` (`posix_daemonizer.inl:32`, `windows_service.cpp:32`)
- `common/util.h` (`posix_daemonizer.inl:33`, `windows_daemonizer.inl:31`)
- `daemonizer/posix_fork.h` (`posix_daemonizer.inl:35`)
- `daemonizer/windows_service.h` (`windows_daemonizer.inl:32`, `windows_service_runner.h:36`)
- `daemonizer/windows_service_runner.h` (`windows_daemonizer.inl:33`)
- `cryptonote_core/cryptonote_core.h` (Windows only, for `cryptonote::arg_data_dir`)
  (`windows_daemonizer.inl:34`)
- `epee/misc_language.h`, `epee/misc_log_ex.h`, `epee/string_tools.h`
  (`posix_fork.cpp:8-9`, `windows_service.cpp:34`)

The component does NOT include or call any consensus, cryptography, blockchain, P2P network,
or RPC routing code.

## 6. Key data structures

This component owns no persistent domain data structures. The types that cross its boundary are:

- `boost::program_options::variables_map` — read-only at call time; daemonizer only queries flags.
- `boost::filesystem::path` — returned by `get_default_data_dir()` and `get_relative_path_base()`.
- `T_executor` (template parameter) — an opaque executor type supplied by the caller; daemonizer
  calls `executor.create_daemon(vm)`, `executor.run_non_interactive(vm)`,
  `executor.run_interactive(vm)`, `executor.name()` — these are not defined here.
- `windows::t_service_runner<T_handler>` — a template class in `windows_service_runner.h` holding
  a `SERVICE_STATUS_HANDLE`, `SERVICE_STATUS`, a `boost::mutex`, and the handler. Lifetime is
  entirely within a single `run()` call. `windows_service_runner.h:54-179`.

No blockchain types, no cryptographic key material, no transaction or block structures cross this
component's boundary.

## 7. Consensus reachability

**Not consensus-reachable.**

`daemonizer` executes entirely before the daemon's event loop starts. Its sole job is to fork the
process (POSIX) or register with the Windows SCM (Windows) and then call into the executor
supplied by the caller. The executor is an opaque template parameter — this component has no
knowledge of what the executor does and plays no role in it after the call. There is no code path
from any symbol in `src/daemonizer/` that touches block or transaction validation, the mempool,
the blockchain database, ring-signature verification, key-image tracking, or any consensus
decision point.

## 8. Trust boundaries & untrusted inputs

The only inputs consumed by this component are:

- **Local CLI arguments** — `argc`/`argv` are passed in by `main()` and parsed via
  `boost::program_options`. The flags read are `--detach`, `--pidfile`, `--non-interactive` (POSIX)
  and `--install-service`, `--uninstall-service`, `--start-service`, `--stop-service`,
  `--run-as-service` (Windows). These are local operator arguments, not remote attacker input.
  `posix_daemonizer.inl:82-103`, `windows_daemonizer.inl:138-185`.
- **`--pidfile` path value** — a local filesystem path supplied by the operator. It is opened with
  `O_CREAT | O_EXCL | O_NOFOLLOW` flags and the code explicitly rejects symlinks via `lstat`.
  `posix_fork.cpp:55-102`.
- **`TMPDIR` environment variable** — used only in `DEBUG_TMPDIR_LOG` builds to choose a log file
  path. `posix_fork.cpp:170-179`.
- **Windows SCM** — service control messages arrive via `on_state_change_request` callback
  (`windows_service_runner.h:151`), but these are delivered only by the OS service control
  infrastructure, not by remote network peers.

No network wire bytes, no P2P messages, no RPC request bodies, no wallet files, and no seed
phrases enter this component.

## 9. Per-bug-class risk

### inflation
Label: `none`
non_reachability: This component performs OS process-management only (fork/setsid/PID-file on
POSIX; SCM registration on Windows) before the daemon event loop starts; it neither reads nor
writes any supply-affecting state, has no path to emission logic or transaction validation, and
accepts no attacker-controlled network input.

### double_spend
Label: `none`
non_reachability: No key-image or spent-output tracking exists here; this component executes
entirely before the P2P/consensus layer is initialized and accepts no remote bytes.

### chain_split
Label: `none`
non_reachability: No block or transaction acceptance decision is made here; the component cannot
cause consensus divergence because it exits (in the parent process) or hands off to the executor
before any block processing occurs.

### consensus_dos
Label: `none`
non_reachability: The component accepts only local operator CLI flags; it cannot be reached by a
remote adversary and contains no parsing of network-originated data that could wedge or halt
validation.

### theft_keycompromise
Label: `none`
non_reachability: No cryptographic key material is generated, stored, or transmitted here; the
component handles only process lifecycle and has no access to wallet keys or node secrets.

### privacy_leak
Label: `none`
non_reachability: No transaction metadata, ring members, stealth addresses, or output amounts are
handled; the component routes no data to network peers or external processes.

### rpc_wallet_rce_dos
Label: `none`
non_reachability: This component contains no RPC server, no wallet logic, and no network socket;
it is invoked once at startup from `main()` with local CLI args and never again.

## 10. Open questions / unverified

1. **`TMPDIR`-based log path in debug builds** (`posix_fork.cpp:170-179`): in `DEBUG_TMPDIR_LOG`
   builds, standard output is redirected to `$TMPDIR/bitmonero.daemon.stdout.stderr`. If `TMPDIR`
   is attacker-influenced in a constrained execution environment, this could redirect daemon output
   to an unexpected path. Impact is limited to log availability; no consensus effect. Not verified
   whether any Monero deployment scenario exposes `TMPDIR` to untrusted input.

2. **`--pidfile` symlink TOCTOU**: the code does `lstat` then `unlink` then `O_CREAT|O_EXCL|O_NOFOLLOW`
   (`posix_fork.cpp:57-102`). The `O_NOFOLLOW` on open mitigates symlink substitution between
   the `unlink` and `open` calls, but only on systems where `O_NOFOLLOW` is defined. On systems
   without it (`#else` branch at `posix_fork.cpp:95-96`), a symlink race is theoretically possible
   between the `unlink` and `O_CREAT|O_EXCL` open. Impact is local filesystem only (no consensus).

3. **Windows `--run-as-service` hidden flag** (`windows_daemonizer.inl:60-62`): this flag is
   injected into the service command line by `install_service` (`windows_daemonizer.inl:151`). If
   the SCM entry is tampered with post-install, an adversarial argument string could be passed.
   This is a local privilege issue, not a remote consensus issue; it is noted here for completeness.

4. **Template executor interface** — the `T_executor` concept is not formally documented in this
   component; the expected interface (methods `create_daemon`, `run_non_interactive`,
   `run_interactive`, `name`) is inferred from call sites. Could not verify all implementations
   from daemonizer source alone.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: 1 (single-pass blind read)
- **Files read** (all under `src/daemonizer/` at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`):
  - `CMakeLists.txt`
  - `daemonizer.h`
  - `posix_fork.h`
  - `posix_fork.cpp`
  - `posix_daemonizer.inl`
  - `windows_daemonizer.inl`
  - `windows_service.h`
  - `windows_service.cpp`
  - `windows_service_runner.h`
- **Caller-site grep results** from:
  - `src/daemon/main.cpp`
  - `src/daemon/command_line_args.h`
  - `src/wallet/wallet_rpc_server.cpp`
- **Attestation**: This page was authored from source code and in-tree comments only. The author
  did NOT read research artifacts: FINDINGS.md, audit/, ideas/, LOG.md, STATE.md, BLOCKERS.md,
  PLAN.md, TRIAGE-*, experiments/, repro/, gpt-5.5-retest/, research papers, or any *.tmp.md or
  gpt-* plan files.
