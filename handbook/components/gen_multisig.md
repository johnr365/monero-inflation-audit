---
component: gen_multisig
path: src/gen_multisig/
owned_paths: ["src/gen_multisig/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "gen_multisig.cpp::generate_multisig"
  - "gen_multisig.cpp::main"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: med, like: poss, conf: med}
  privacy_leak:        {sev: low, like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: none, like: rare, conf: high}
---

## 1. Purpose

`gen_multisig` is a standalone offline CLI tool (`monero-gen-trusted-multisig`) that generates a coordinated set of M-of-N multisig wallets in a single local session. It is explicitly described in its own help text as suitable "only if all the participants trust each other" (`gen_multisig.cpp:170`), meaning all key-exchange rounds happen in-process without network transport between participants. The tool creates wallet files on disk; it has no daemon, no RPC server, and no P2P surface.

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| `gen_multisig.cpp` | `generate_multisig` | Core function: creates N wallets, runs all KEX rounds, writes wallet files | `gen_multisig.cpp:78` |
| `gen_multisig.cpp` | `main` | CLI entry point: parses args (scheme, threshold, participants, basename, nettype) | `gen_multisig.cpp:152` |
| `gen_multisig.cpp` | `arg_filename_base` | CLI arg: output file basename | `gen_multisig.cpp:69` |
| `gen_multisig.cpp` | `arg_scheme` | CLI arg: M/N scheme string | `gen_multisig.cpp:70` |
| `gen_multisig.cpp` | `arg_threshold` | CLI arg: signing threshold M | `gen_multisig.cpp:72` |
| `gen_multisig.cpp` | `arg_participants` | CLI arg: total participants N | `gen_multisig.cpp:71` |
| `CMakeLists.txt` | `monero_add_executable` | Builds binary as `monero-gen-trusted-multisig` | `CMakeLists.txt:32–52` |

## 3. Public surface / entry points

The only public surface is the CLI invocation:

```
monero-gen-trusted-multisig [(--testnet|--stagenet)] --filename-base=<name> (--scheme=M/N | --threshold=M --participants=N) [--create-address-file]
```

Defined at `gen_multisig.cpp:169`. There are no RPC handlers, no network listeners, and no exported library symbols. All inputs arrive via `argc`/`argv` processed by `wallet_args::main` and `boost::program_options` (`gen_multisig.cpp:165–178`).

## 4. Inbound relations

No other component in `src/` calls into `gen_multisig`. It is a standalone executable (`CMakeLists.txt:32`). The `wallet_args` library provides shared argument-parsing infrastructure (`gen_multisig.cpp:47`), but calls flow from `gen_multisig` into `wallet_args`, not the reverse.

## 5. Outbound relations

From `CMakeLists.txt:34–47` (`target_link_libraries`):

| Library | Usage |
|---|---|
| `wallet` | `tools::wallet2` for wallet creation, KEX, and file I/O |
| `cryptonote_core` | `network_type`, `cryptonote` namespace |
| `cncrypto` | `crypto::secret_key`; `rct::skGen`, `rct::rct2sk` (RNG) |
| `common` | `command_line`, `util`, `i18n`, `scoped_message_writer` |
| `epee` | logging, console I/O |
| Boost | `program_options`, `filesystem`, `thread` |

Key `#include` lines in `gen_multisig.cpp`: `crypto/crypto.h` (line 42), `wallet/wallet2.h` (line 48), `common/command_line.h` (line 44).

## 6. Key data structures

- `std::vector<boost::shared_ptr<tools::wallet2>> wallets` — vector of N wallet instances held in memory during setup (`gen_multisig.cpp:90`). Each wallet holds a `crypto::secret_key` seed generated via `rct::rct2sk(rct::skGen())` (`gen_multisig.cpp:96`).
- `std::vector<std::string> first_round_msgs` — serialised first-round KEX messages gathered from all wallets (`gen_multisig.cpp:100–108`).
- `std::vector<std::string> kex_msgs_intermediate` — rotating buffer of KEX messages exchanged across rounds until `multisig_account_status::is_ready` (`gen_multisig.cpp:112–138`).
- `multisig::multisig_account_status ms_status` — loop termination guard, sourced from `wallets[0]->get_multisig_status()` (`gen_multisig.cpp:124`).
- `tools::password_container` — wraps passphrase used to encrypt/decrypt key material on disk (`gen_multisig.cpp:82`).

No consensus-relevant types (block headers, transaction structures, key images) cross this component's boundary.

## 7. Consensus reachability

Not consensus-reachable. `gen_multisig` is a standalone key-provisioning tool that writes wallet files. It does not connect to a node, does not submit transactions, and contains no logic that evaluates block or transaction validity. There is no path from this component to any block-accept or tx-accept decision. The reachability cap therefore suppresses `inflation`, `double_spend`, `chain_split`, and `consensus_dos` to `none`.

## 8. Trust boundaries & untrusted inputs

| Input surface | Source | Entry point |
|---|---|---|
| CLI arguments (`--scheme`, `--threshold`, `--participants`, `--filename-base`, `--testnet`/`--stagenet`) | Local shell invocation by the operator | `gen_multisig.cpp:165–178` via `wallet_args::main` / `boost::program_options` |
| Passphrase | Interactive terminal prompt | `gen_multisig.cpp:82` via `tools::password_container::prompt` |

No network bytes, no RPC, no P2P messages, no wallet file is read as input. All inputs arrive from a locally trusted operator. There is no remote attacker surface.

## 9. Per-bug-class risk

### inflation — none

non_reachability: Tool generates wallet credentials offline and never submits transactions or evaluates emission rules; no path to any supply-side consensus decision exists (`gen_multisig.cpp:78–150`, `CMakeLists.txt:32`).

### double_spend — none

non_reachability: No key-image tracking or UTXO selection occurs in this component; it only generates key material and writes wallet files, with no connection to a node (`gen_multisig.cpp:78–150`).

### chain_split — none

non_reachability: Component performs no block or transaction validation and has no network connection; it cannot contribute to consensus divergence (`gen_multisig.cpp:78–150`).

### consensus_dos — none

non_reachability: No RPC surface, no daemon connection, no block/tx parsing; there is no mechanism by which input to this tool can affect node liveness (`gen_multisig.cpp:78–150`).

### theft_keycompromise — med / poss / med

The tool's threat profile is entirely key-material handling. All N secret keys are generated, exchanged, and held in-process simultaneously before being written to disk.

- `attacker_input:` An attacker with access to the executing process's memory (e.g., via a debugger, core dump, or memory-scraping malware on the operator's machine) can read all N raw secret keys from `wallets[n]` after `rct::rct2sk(rct::skGen())` and before `wallets[n]->encrypt_keys(pwd_container->password())` — `gen_multisig.cpp:96` (generation), `gen_multisig.cpp:108` (re-encryption).
- `effect:` An attacker who obtains any single wallet's spend key from that window, or who compromises the shared passphrase (used identically for all N wallets, `gen_multisig.cpp:82`), can reconstruct spending capability because all wallets are created in a single trusted-party session. The tool's own help text acknowledges this: "use this simpler scheme only if all the participants trust each other" (`gen_multisig.cpp:170`).
- `enforcing_check:` Keys are re-encrypted with `encrypt_keys` after KEX message extraction (`gen_multisig.cpp:108`), but all N key operations share a single passphrase (`gen_multisig.cpp:82`). The strength of protection depends entirely on the passphrase and the security of the operator's host. No additional HSM or isolation boundary is enforced within this code.
- `boundary_condition:` `n/a` — no hardfork gate; this is a local tool whose risk is entirely determined by operator environment security.

Severity is capped at `med` (not `high`) because: (1) the attacker must already have local process access, which represents a significant prerequisite; (2) the tool is documented as a trusted-party shortcut, not a production multi-party setup; and (3) no remote path exists.

### privacy_leak — low / poss / med

- `attacker_input:` Same local-process attacker as above, or an attacker who observes the passphrase or the wallet files on disk. The shared passphrase for all N wallets (`gen_multisig.cpp:82`) is a single secret that, if leaked, exposes all wallet view keys.
- `effect:` A view key recovered from any wallet file allows passive transaction monitoring — linking stealth addresses and amounts received by this multisig address (`wallet2::generate` call at `gen_multisig.cpp:96` produces standard view-key material).
- `enforcing_check:` Wallet files are encrypted at rest. The strength of encryption depends on the passphrase passed to `wallets[n]->generate(name, pwd_container->password(), ...)` (`gen_multisig.cpp:96`). No separate view-key encryption is applied here.
- `boundary_condition:` `n/a` — no network or HF gate; risk is bounded to host security.

Severity is `low` because exploiting this requires pre-existing host access; the component itself does not leak keys to a network surface.

### rpc_wallet_rce_dos — none

non_reachability: No RPC server, no network listener, no daemon connection in this component. All inputs arrive from the local shell only (`gen_multisig.cpp:152–238`).

## 10. Open questions / unverified

1. **RNG quality**: `rct::skGen()` is called N times in sequence (`gen_multisig.cpp:96`). The quality of the underlying CSPRNG (libsodium `randombytes` or equivalent via `cncrypto`) is assumed sound but not verified within this component's code. The actual RNG implementation lives in `src/crypto/` and is outside this subdir.
2. **Passphrase KDF strength**: `wallet2::generate` accepts a raw `epee::wipeable_string` password (`gen_multisig.cpp:96`). The KDF used to derive the key-encryption key from this password is implemented in `wallet2` / `epee`; its work factor and algorithm are not visible from this file.
3. **KEX message serialisation safety**: `get_multisig_first_kex_msg` and `exchange_multisig_keys` (called at `gen_multisig.cpp:106`, `gen_multisig.cpp:131`) are implemented in `wallet2`. Whether they validate received KEX messages (malformed-message robustness) is not visible from this component.
4. **Total wallet count limit**: The loop at `gen_multisig.cpp:91` allocates `total` wallet objects with no upper bound check beyond `threshold > total` validation. An unusually large `--participants` value could exhaust memory, but the attacker would need local shell access.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: 1 (single-pass shallow page)
- **Files read**:
  - `$STAGING/inputs/page-template.md`
  - `$STAGING/inputs/risk-taxonomy.md`
  - `$STAGING/inputs/deny-read.md`
  - `$STAGING/inputs/DISCLOSURE-excerpt.md`
  - `$STAGING/monero/src/gen_multisig/gen_multisig.cpp`
  - `$STAGING/monero/src/gen_multisig/CMakeLists.txt`
- **Attestation**: did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
