---
component: simplewallet
path: src/simplewallet/
owned_paths: ["src/simplewallet/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "simplewallet.cpp::simple_wallet::init"
  - "simplewallet.cpp::simple_wallet::transfer_main"
  - "simplewallet.cpp::simple_wallet::sweep_main"
  - "simplewallet.cpp::simple_wallet::handle_command_line"
  - "simplewallet.cpp::simple_wallet::open_wallet"
  - "simplewallet.cpp::simple_wallet::commit_or_save"
  - "simplewallet.cpp::simple_wallet::set_daemon"
  - "simplewallet.cpp::simple_wallet::accept_loaded_tx"
  - "simplewallet.cpp::simple_wallet::import_multisig_main"
  - "simplewallet.h::simple_wallet"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: med,  like: poss, conf: med}
  privacy_leak:        {sev: med,  like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: low,  like: rare, conf: med}
---

## 1. Purpose

`simplewallet` (binary: `monero-wallet-cli`) is the interactive command-line wallet
front-end.  It owns the read-eval-print loop, CLI argument parsing, and user-facing
confirmation prompts.  All cryptographic and blockchain operations are delegated to
`wallet2` (in `src/wallet/`), which simplewallet holds as `m_wallet`
(`simplewallet.h:431`).  The component also implements the `i_wallet2_callback`
interface so that wallet2 can surface events (money received/spent, new block) to the
user via console output (`simplewallet.h:340–349`,
`simplewallet.cpp:5558–5670`).

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| `simplewallet.h` | `simple_wallet` | Top-level class; owns `m_wallet` (`wallet2`), console binder, idle thread | `simplewallet.h:67` |
| `simplewallet.cpp` | `simple_wallet::init` | Parses `--wallet-file` / `--generate-*` flags, opens or creates wallet, wires callback | `simplewallet.cpp:4021` |
| `simplewallet.cpp` | `simple_wallet::handle_command_line` | Reads all CLI flags into member variables | `simplewallet.cpp:4651` |
| `simplewallet.cpp` | `simple_wallet::open_wallet` | Calls `wallet2::make_from_file` + `wallet2::load`; handles deprecated-format upgrade | `simplewallet.cpp:5042` |
| `simplewallet.cpp` | `simple_wallet::transfer_main` | Parses `transfer` command args, calls `m_wallet->create_transactions_2`, then `commit_or_save` | `simplewallet.cpp:6435` |
| `simplewallet.cpp` | `simple_wallet::sweep_main` | Parses `sweep_*` variants, calls `m_wallet->create_transactions_all` | `simplewallet.cpp:6969` |
| `simplewallet.cpp` | `simple_wallet::commit_or_save` | Either calls `m_wallet->commit_tx` or serialises to `raw_monero_tx` file | `simplewallet.cpp:10396` |
| `simplewallet.cpp` | `simple_wallet::set_daemon` | Parses URL, validates trust level, calls `m_wallet->init(daemon_url)` | `simplewallet.cpp:5437` |
| `simplewallet.cpp` | `simple_wallet::accept_loaded_tx` | User confirmation UI for unsigned / signed / multisig tx sets | `simplewallet.cpp:7597` |
| `simplewallet.cpp` | `simple_wallet::import_multisig_main` | Reads multisig info blobs from files, calls `m_wallet->import_multisig` | `simplewallet.cpp:1381` |
| `simplewallet.cpp` | `simple_wallet::print_seed` | Unlocks wallet, optionally prompts for seed-offset passphrase, calls `m_wallet->get_seed` | `simplewallet.cpp:874` |
| `simplewallet.cpp` | `oa_prompter` (anonymous ns) | OpenAlias / DNS address resolver callback; prompts user with DNSSEC status warning | `simplewallet.cpp:504` |
| `simplewallet.cpp` | `SCOPED_WALLET_UNLOCK` macro | Invokes `get_and_verify_password` then `wallet_keys_unlocker` for all sensitive commands | `simplewallet.cpp:119–125` |
| `simplewallet.cpp` | `simple_wallet::check_for_inactivity_lock` | Idle-thread callback; sets `m_locked` and cancels stdin when timeout expires | `simplewallet.cpp:6339` |
| `CMakeLists.txt` | `target_link_libraries(simplewallet …)` | Declares link deps: `wallet`, `rpc_base`, `cryptonote_core`, `cncrypto`, `common`, `mnemonics`, etc. | `CMakeLists.txt:42–61` |

## 3. Public surface / entry points

- **`main()`** (`simplewallet.cpp:10425`): single entry point; calls
  `wallet_args::main` for Boost `program_options` parsing, then
  `simple_wallet::init` → `run`.
- **CLI options** registered at `simplewallet.cpp:10437–10460`:
  `--wallet-file`, `--generate-new-wallet`, `--generate-from-view-key`,
  `--generate-from-spend-key`, `--generate-from-keys`,
  `--generate-from-multisig-keys`, `--generate-from-json`,
  `--generate-from-device`, `--restore-deterministic-wallet`,
  `--restore-from-seed`, `--restore-multisig-wallet`,
  `--electrum-seed`, `--restore-height`, `--restore-date`,
  `--do-not-relay`, `--subaddress-lookahead`, `--non-deterministic`.
- **Interactive commands** registered in the `simple_wallet` constructor
  (`simplewallet.cpp:3190–3700+`): `transfer`, `sweep_all`, `sweep_account`,
  `sweep_below`, `sweep_single`, `sweep_unmixable`, `donate`, `sign_transfer`,
  `submit_transfer`, `seed`, `encrypted_seed`, `spendkey`, `viewkey`,
  `import_key_images`, `import_outputs`, `import_multisig_info`,
  `sign_multisig`, `submit_multisig`, `set_ring`, `unset_ring`,
  `blackball`, `set_daemon`, `mms`, and ~60 others.
- **`i_wallet2_callback` virtual methods** implemented here and called back
  from `wallet2`: `on_new_block`, `on_money_received`,
  `on_unconfirmed_money_received`, `on_money_spent`, `on_skip_transaction`,
  `on_get_password`, `on_device_button_request`, `on_device_pin_request`,
  `on_device_passphrase_request` (`simplewallet.h:340–349`).

## 4. Inbound relations

This component is a leaf executable; nothing in the Monero source tree links
against it.  `wallet_args` (in `src/wallet/wallet_args.h`) is included and
called for argument-parsing bootstrap (`simplewallet.cpp:74`,
`simplewallet.cpp:10467`).

## 5. Outbound relations

**CMake `target_link_libraries`** (`CMakeLists.txt:42–61`):

| Library | Purpose |
|---|---|
| `wallet` | `wallet2`, `wallet_args`, `message_store`, `fee_priority` — all crypto/tx logic |
| `rpc_base` | HTTP RPC types used to talk to `monerod` |
| `cryptonote_core` | `cryptonote_format_utils`, address parsing |
| `cncrypto` | Low-level crypto (secret-key types) |
| `common` | `dns_utils`, `base58`, `command_line`, `util`, `i18n`, `password` |
| `mnemonics` | `electrum-words` for seed display/entry |
| `qrcodegen` | QR code rendering for `show_qr_code` |
| `version` | Version string |
| Boost (`chrono`, `program_options`, `filesystem`, `locale`, `thread`, `regex`) | CLI parsing, threading, filesystem |

**Key `#include`s** (`simplewallet.cpp:39–79`):
`wallet/wallet2.h`, `common/dns_utils.h`, `mnemonics/electrum-words.h`,
`ringct/rctSigs.h`, `multisig/multisig.h`, `wallet/message_store.h`,
`common/password.h`, `rpc/core_rpc_server_commands_defs.h`.

## 6. Key data structures

| Type | Origin | Usage in simplewallet |
|---|---|---|
| `tools::wallet2` (via `std::unique_ptr<tools::wallet2> m_wallet`) | `wallet/wallet2.h` | Sole handle to all wallet state; every crypto, db, and RPC operation routes through it |
| `tools::wallet2::pending_tx` | `wallet/wallet2.h` | Holds a completed-but-unsubmitted transaction; passed to `commit_or_save` |
| `tools::wallet2::unsigned_tx_set` / `signed_tx_set` / `multisig_tx_set` | `wallet/wallet2.h` | Cold-signing / multisig workflow data; displayed to user in `accept_loaded_tx` |
| `tools::wallet2::tx_construction_data` | `wallet/wallet2.h` | Per-tx sources, destinations, ring members shown at confirmation (`simplewallet.cpp:7608`) |
| `epee::wipeable_string` | `wipeable_string.h` | Used for passwords, seeds, and electrum seed command-line arg; memory-wiped on destruction (`simplewallet.h:418`) |
| `crypto::secret_key m_recovery_key` | `simplewallet.h:420` | Holds CLI-supplied recovery key during wallet generation; private member |
| `epee::wipeable_string m_electrum_seed` | `simplewallet.h:418` | Holds `--electrum-seed` CLI value |
| `simple_wallet::transfer_view` | `simplewallet.h:284–299` | Display-only struct for `show_transfers` output; fields: type, block, direction, amount, hash, fee, etc. |
| `epee::console_handlers_binder m_cmd_binder` | `simplewallet.h:429` | Maps command names to handler functions; drives the REPL |

## 7. Consensus reachability

**Not consensus-reachable.**

simplewallet never participates in block or transaction validation.  It is a
user-facing CLI that builds and submits transactions through `wallet2`, which
in turn forwards raw transaction blobs to `monerod` via HTTP RPC
(`commit_or_save` → `m_wallet->commit_tx`, `simplewallet.cpp:10416`).  The
daemon's `cryptonote_core` component performs all accept-or-reject decisions;
simplewallet has no code path that touches `blockchain`, `tx_pool`, consensus
rules, or ring-signature verification.

Reachability cap applies: `inflation`, `double_spend`, and `chain_split` are
capped at `none` per taxonomy rules.

## 8. Trust boundaries & untrusted inputs

| Input surface | Where bytes enter | Notes |
|---|---|---|
| CLI arguments (`argc/argv`) | `main()` → `wallet_args::main` → Boost `program_options`, `simplewallet.cpp:10425` | Attacker must control the process launch; local threat model only |
| `--electrum-seed` arg | `handle_command_line` reads into `m_electrum_seed`, `simplewallet.cpp:4662` | Seed value comes from OS command line; visible in process table |
| Wallet file on disk | `open_wallet` → `wallet2::load(m_wallet_file, password)`, `simplewallet.cpp:5072` | Maliciously crafted wallet file could trigger wallet2 parsing bugs |
| Multisig info blobs (files) | `import_multisig_main` reads filenames from args, calls `m_wallet->load_from_file`, `simplewallet.cpp:1418` | File content from another multisig cosigner; potentially attacker-controlled |
| Signed/unsigned tx files | `sign_transfer` / `submit_transfer` read from filesystem, `simplewallet.cpp:7807`, `7855` | Cold-wallet workflow; file could be tampered between sign and submit |
| Daemon RPC responses | `m_wallet->invoke_http_*` indirectly via wallet2; daemon URL set via `set_daemon` or `--daemon-address` | Untrusted daemon can lie about balances, ring outputs, blockchain height |
| OpenAlias / DNS TXT records | `oa_prompter` callback triggered during address resolution, `simplewallet.cpp:504` | DNSSEC validation status shown to user; bypass requires MitM on DNS |
| Interactive user input (`stdin`) | `input_line`, `input_secure_line`, `password_container::prompt`; `simplewallet.cpp:292–343` | Local attacker on same terminal; not a remote surface |

## 9. Per-bug-class risk

### inflation
**Label: none**
`non_reachability:` simplewallet does not validate, create, or verify transaction
ring signatures or commitment sums; all supply-affecting logic lives in
`wallet2` (transaction construction) and `cryptonote_core` (consensus
validation).  This component only passes completed blobs to the daemon.

### double_spend
**Label: none**
`non_reachability:` Key-image generation and spent-output tracking are entirely
within `wallet2`.  simplewallet does not manipulate key images directly; it
only displays them (`show_incoming_transfers`) and passes them to wallet2 for
`freeze`/`thaw`/`set_ring` operations, which do not affect consensus.

### chain_split
**Label: none**
`non_reachability:` simplewallet makes no block validation decisions.
It calls `get_daemon_blockchain_height` for display purposes only
(`simplewallet.cpp:6202`); it never accepts or rejects blocks.

### consensus_dos
**Label: none**
`non_reachability:` simplewallet is a client process with no P2P or validation
role.  It cannot wedge network validation or cause node disagreement.

### theft_keycompromise
**Label: med**

- `attacker_input:` The `--electrum-seed` CLI flag places the raw mnemonic seed
  into `m_electrum_seed` (type `epee::wipeable_string`), which is sourced from
  `argv` at process launch (`handle_command_line`, `simplewallet.cpp:4662`,
  `simplewallet.cpp:181`).  The OS command line is visible to other processes
  and may be logged by shell history, audit daemons, or process-list snoopers.
  A secondary surface: the `seed` / `spendkey` / `viewkey` commands write key
  material to stdout via `printf` (`simplewallet.cpp:843`, `865`), which may
  appear in terminal scrollback, screen-sharing sessions, or log captures.

- `effect:` Disclosure of the spend key or mnemonic seed gives an attacker full
  control of all wallet funds — equivalent to private-key theft
  (`simplewallet.cpp:866`: `print_secret_key(m_wallet->get_account().get_keys().m_spend_secret_key)`).

- `enforcing_check:` `SCOPED_WALLET_UNLOCK` macro is used before `spendkey` /
  `seed` / `viewkey` (`simplewallet.cpp:841`, `864`, `901`): it calls
  `get_and_verify_password` → `wallet_keys_unlocker`, requiring the wallet
  password before decrypting in-memory keys.  The inactivity lock
  (`check_inactivity`, `simplewallet.cpp:9135`) re-locks the wallet after
  configurable timeout.  However, for `--electrum-seed` the seed is present on
  the command line before any password check is applied.

- `boundary_condition:` Applies to all network types (mainnet/testnet/stagenet)
  whenever the user invokes `seed`, `spendkey`, or launches with
  `--electrum-seed`.  The wallet password gate is `n/a` for the CLI-arg
  surface; it is active for the interactive `seed`/`spendkey` commands.

### privacy_leak
**Label: med**

- `attacker_input:` An adversary who controls the daemon endpoint (set via
  `set_daemon` or `--daemon-address`) can observe all wallet RPC requests:
  `refresh` queries (`m_wallet->refresh` called with `m_wallet->is_trusted_daemon()`,
  `simplewallet.cpp:5767`), `get_outs.bin` ring-member lookups
  (`simplewallet.cpp:6249`), and pool queries.  Additionally, OpenAlias address
  resolution via DNS exposes the resolved address to the DNS resolver
  (`oa_prompter`, `simplewallet.cpp:504`, using `dns_utils.h`).  The daemon URL
  itself is supplied by the user or defaults to localhost.

- `effect:` A malicious or monitoring daemon can correlate transaction
  submission timing, queried ring-member offsets, and wallet refresh patterns
  to deanonymize the sender or link outputs.  DNS-based address resolution
  without DNSSEC can result in sending funds to an attacker-supplied address,
  with privacy and fund-loss consequences.

- `enforcing_check:` simplewallet warns on untrusted daemon use
  (`simplewallet.cpp:4609–4617`) and shows a DNSSEC validity indicator in
  `oa_prompter` (`simplewallet.cpp:511–517`).  The `set_daemon` command rejects
  non-local, non-Tor/I2P addresses unless `trusted` or
  `this-is-probably-a-spy-node` is explicitly provided
  (`simplewallet.cpp:5490–5497`).  These are advisory checks, not
  cryptographic enforcement.

- `boundary_condition:` All network types; no HF gate.  Severity is
  constrained because the user must explicitly accept an untrusted daemon or
  dismiss the DNS warning prompt.

### rpc_wallet_rce_dos
**Label: low**

- `attacker_input:` The `set_daemon` command accepts a user-supplied URL string
  (`args[0]`), parsed by `boost::regex_match` then `epee::net_utils::parse_url`
  (`simplewallet.cpp:5447–5467`).  The `import_multisig_main` function reads
  raw file content supplied by (potentially adversarial) multisig cosigners and
  passes blobs to `m_wallet->import_multisig` (`simplewallet.cpp:1418–1435`).
  Signed/unsigned tx files accepted by `sign_transfer` / `submit_transfer`
  similarly pass file bytes into wallet2 deserialization
  (`simplewallet.cpp:7807`, `7855`).

- `effect:` If wallet2 or epee URL-parsing contains a memory-safety bug
  triggered by malformed input, a malicious multisig peer or a crafted file
  could cause a crash (DoS) or memory corruption in the wallet process.  This
  would not affect the network but could result in loss of in-memory state or,
  in a worst case, local code execution.

- `enforcing_check:` simplewallet validates the URL against a `boost::regex`
  pattern (`simplewallet.cpp:5447`) and checks `parse_url` return value
  (`simplewallet.cpp:5467–5471`).  For file inputs, error handling is via
  `load_from_file` return value and `std::exception` catch blocks
  (`simplewallet.cpp:1418–1443`).  The actual deserialization safety depends on
  wallet2 / epee internals outside this component.

- `boundary_condition:` Multisig must be enabled
  (`CHECK_MULTISIG_ENABLED()` macro, `simplewallet.cpp:1383`) and the wallet
  must be a finalised multisig wallet for the import_multisig path.  URL
  parsing applies to all configurations.

## 10. Open questions / unverified

1. **`--electrum-seed` on command line:** It is observable in `/proc/<pid>/cmdline`
   on Linux while the process runs.  Whether `wipeable_string::~wipeable_string`
   actually wipes the `argv`-derived copy depends on when Boost `program_options`
   copies the string.  The wipe guarantee vs. the OS-level cmdline exposure is
   not fully traceable from simplewallet source alone; wallet_args.h / common/
   password handling would need inspection.

2. **`oa_prompter` user bypass:** A user who answers "yes" without reading the
   DNSSEC warning could send funds to an attacker-substituted address.  Whether
   non-interactive / piped invocations (e.g., `echo Y | monero-wallet-cli
   transfer …`) suppress the prompt or auto-accept is not confirmed from this
   read.

3. **`import_multisig_main` blob parsing depth:** The blobs are passed directly
   to `m_wallet->import_multisig`; the parsing safety of multisig info blobs is
   entirely in wallet2 / multisig components and cannot be assessed here.

4. **Background sync password handling:** `setup_background_sync`
   (`simplewallet.cpp:2860`) may cache an encrypted wallet background-cache
   password; the security of that cache encryption path lives in wallet2.

5. **MMS (Monero Messaging System) network input:** The `check_for_messages`
   path (`simplewallet.cpp:9176`) receives content from an external messaging
   service.  Whether that content is safely deserialized is delegated to
   `message_store` (in `wallet/message_store.h`), outside this component.

## 11. Provenance

- **Model:** Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Pass:** 1 (single blind pass — shallow page)
- **Files read:**
  - `$STAGING/inputs/page-template.md`
  - `$STAGING/inputs/risk-taxonomy.md`
  - `$STAGING/inputs/deny-read.md`
  - `$STAGING/inputs/DISCLOSURE-excerpt.md`
  - `$STAGING/monero/src/simplewallet/CMakeLists.txt`
  - `$STAGING/monero/src/simplewallet/simplewallet.h`
  - `$STAGING/monero/src/simplewallet/simplewallet.cpp` (multiple ranges read via offset/limit and targeted grep)
- **Attestation:** did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
- **Disclosure check:** No credible inflation or double-spend candidate was
  identified during this read; simplewallet contains no consensus logic and
  delegates all cryptographic operations to wallet2.
