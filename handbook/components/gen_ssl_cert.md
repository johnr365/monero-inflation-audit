---
component: gen_ssl_cert
path: src/gen_ssl_cert/
owned_paths: ["src/gen_ssl_cert/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "gen_ssl_cert.cpp::main"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: med,  like: poss, conf: med}
  privacy_leak:        {sev: none, like: rare, conf: high}
  rpc_wallet_rce_dos:  {sev: none, like: rare, conf: high}
---

## 1. Purpose

`gen_ssl_cert` is a standalone offline CLI utility that generates a self-signed RSA X.509 certificate and its associated private key for use with Monero's SSL/TLS connections (e.g., securing the RPC daemon). It delegates key generation and certificate signing to `epee::net_utils::create_rsa_ssl_certificate` and writes the resulting PEM-encoded certificate and private key to user-specified output files. The private key may optionally be encrypted with a passphrase supplied via flag, file, or interactive prompt. The tool is entirely offline — it has no network surface, no P2P connection, and no consensus code path.

## 2. Key files & symbols

| file | symbol | role | path:line |
|---|---|---|---|
| `gen_ssl_cert.cpp` | `main` | Entry point: parses CLI args, resolves passphrase, calls cert-gen, writes output files | `gen_ssl_cert.cpp:68` |
| `gen_ssl_cert.cpp` | `arg_certificate_filename` | CLI arg descriptor for output cert path | `gen_ssl_cert.cpp:61` |
| `gen_ssl_cert.cpp` | `arg_private_key_filename` | CLI arg descriptor for output private-key path | `gen_ssl_cert.cpp:62` |
| `gen_ssl_cert.cpp` | `arg_passphrase` | CLI arg descriptor for inline passphrase | `gen_ssl_cert.cpp:63` |
| `gen_ssl_cert.cpp` | `arg_passphrase_file` | CLI arg descriptor for passphrase-from-file | `gen_ssl_cert.cpp:64` |
| `gen_ssl_cert.cpp` | `arg_prompt_for_passphrase` | CLI arg descriptor for interactive passphrase prompt | `gen_ssl_cert.cpp:65` |

## 3. Public surface / entry points

The component exposes a single CLI binary (`monero-gen-ssl-cert`, set by `CMakeLists.txt:48`). Its command-line interface accepts:

- `--certificate-filename` (required) — path to write the X.509 PEM certificate (`gen_ssl_cert.cpp:61`)
- `--private-key-filename` (required) — path to write the PKCS#8 PEM private key (`gen_ssl_cert.cpp:62`)
- `--passphrase` — inline passphrase string to encrypt the private key (`gen_ssl_cert.cpp:63`)
- `--passphrase-file` — file from which to read the passphrase (`gen_ssl_cert.cpp:64`)
- `--prompt-for-passphrase` — interactive prompt (`gen_ssl_cert.cpp:65`)
- `--help`, `--version` — standard informational flags (`gen_ssl_cert.cpp:83–84`)

There are no RPC endpoints, no network listeners, and no daemon IPC paths.

## 4. Inbound relations

No other Monero component calls or includes this tool. It is a leaf executable. The CMake build system installs it as a standalone binary (`CMakeLists.txt:49`); no other `target_link_libraries` in-tree references `gen_ssl_cert` as a dependency.

## 5. Outbound relations

CMake `target_link_libraries` (`CMakeLists.txt:34–43`):

- `common` — provides `tools::set_strict_default_file_permissions`, `tools::password_container`, `tools::on_startup`, message writers (`gen_ssl_cert.cpp:210, 127, 72`)
- `epee` — provides `epee::net_utils::create_rsa_ssl_certificate`, `epee::net_utils::get_hr_ssl_fingerprint`, `epee::file_io_utils::save_string_to_file`, `epee::file_io_utils::load_file_to_string` (`gen_ssl_cert.cpp:162, 226, 211, 141`)
- `version` — `MONERO_RELEASE_NAME`, `MONERO_VERSION_FULL` (`gen_ssl_cert.cpp:101, 107`)
- `${Boost_PROGRAM_OPTIONS_LIBRARY}` — CLI parsing (`gen_ssl_cert.cpp:29, 92`)
- `${Boost_FILESYSTEM_LIBRARY}`, `${CMAKE_THREAD_LIBS_INIT}`, `${EPEE_READLINE}`, `${EXTRA_LIBRARIES}` — standard build deps (`CMakeLists.txt:38–43`)

Header includes:
- `net/net_ssl.h` — declares `create_rsa_ssl_certificate`, `get_hr_ssl_fingerprint` (`gen_ssl_cert.cpp:36`)
- `crypto/crypto.h` — included but not directly invoked; transitively used by epee SSL layer (`gen_ssl_cert.cpp:37`)
- `common/util.h` — `set_strict_default_file_permissions` (`gen_ssl_cert.cpp:38`)
- `common/password.h` — `tools::password_container::prompt` (`gen_ssl_cert.cpp:42`)
- `common/command_line.h` — `command_line::add_arg`, `get_arg` etc. (`gen_ssl_cert.cpp:41`)
- `<openssl/ssl.h>`, `<openssl/pem.h>` — OpenSSL BIO / PEM write routines (`gen_ssl_cert.cpp:32–33`)

## 6. Key data structures

| type | origin | usage in this component |
|---|---|---|
| `EVP_PKEY *` | OpenSSL | Holds the generated RSA private key; passed to `PEM_write_bio_PKCS8PrivateKey` (`gen_ssl_cert.cpp:160, 191`) |
| `X509 *` | OpenSSL | Holds the generated certificate; passed to `PEM_write_bio_X509` (`gen_ssl_cert.cpp:161, 171`) |
| `epee::wipeable_string` | epee | Holds the passphrase in memory; automatically wiped on destruction (`gen_ssl_cert.cpp:124`) |
| `BIO *` | OpenSSL | In-memory buffer used to serialize PEM output before writing to file (`gen_ssl_cert.cpp:170, 190`) |
| `BUF_MEM *` | OpenSSL | Points into BIO's internal buffer to construct `std::string` for file write (`gen_ssl_cert.cpp:178, 198`) |

No consensus-critical data structures are defined or crossed here.

## 7. Consensus reachability

Not consensus-reachable. This component generates SSL certificates for securing transport connections. It has no path to any block or transaction accept-or-reject decision. It does not call `cryptonote_core`, `blockchain`, ring-signature verification, key-image tracking, or any emission-schedule logic. The reachability cap therefore applies: `inflation`, `double_spend`, and `chain_split` are capped at `none`.

## 8. Trust boundaries & untrusted inputs

All inputs arrive from the local user who invoked the binary:

- `--passphrase` CLI flag value — user-supplied string, read by `command_line::get_arg` (`gen_ssl_cert.cpp:155`)
- `--passphrase-file` file contents — read from a file path the user names, loaded via `epee::file_io_utils::load_file_to_string` (`gen_ssl_cert.cpp:141`); line-ending-stripped at `gen_ssl_cert.cpp:148`
- Interactive passphrase — read from the terminal via `tools::password_container::prompt` (`gen_ssl_cert.cpp:127`)
- Output file paths (`--certificate-filename`, `--private-key-filename`) — user-supplied paths written by `epee::file_io_utils::save_string_to_file` (`gen_ssl_cert.cpp:211, 217`)

There are no remote/network inputs, no P2P message parsing, no wallet-file parsing, and no RPC body parsing. The attack surface is limited to the local operator who runs the tool.

## 9. Per-bug-class risk

### inflation
`non_reachability:` Offline cert-gen tool with no consensus code path; cannot affect XMR supply.

### double_spend
`non_reachability:` No key-image or output-tracking logic; no path to block/tx validation.

### chain_split
`non_reachability:` Not included or called by any node consensus component; generates TLS certs only.

### consensus_dos
`non_reachability:` Standalone offline binary; no daemon input surface; cannot affect node liveness.

### theft_keycompromise

Label: `{sev: med, like: poss, conf: med}`

`attacker_input:` An adversary with file-system read access can read the private key file written to disk. The output path is user-specified via `--private-key-filename` (`gen_ssl_cert.cpp:117`). The key is serialized to a `std::string` in memory before writing (`gen_ssl_cert.cpp:206`) and written via `epee::file_io_utils::save_string_to_file` (`gen_ssl_cert.cpp:217`).

`effect:` If the private key file is world-readable, any local user can impersonate the Monero RPC daemon's TLS endpoint, enabling man-in-the-middle attacks against RPC clients that use certificate-pinning or accept self-signed certs. This does not directly steal XMR but can expose RPC credentials or enable proxy attacks against a wallet. (`gen_ssl_cert.cpp:217, 226–227`)

`enforcing_check:` `tools::set_strict_default_file_permissions(true)` is called at `gen_ssl_cert.cpp:210`, which sets `umask(077)` on POSIX systems (`common/util.cpp:558`), restricting new files to owner-only permissions before both output files are written. On MinGW/Windows this call is a no-op (`common/util.cpp:555–556`).

`boundary_condition:` Protection is active on POSIX only; `n/a` for Windows builds where the permission gate is absent (`common/util.cpp:555`). Additionally, if the passphrase is empty (whether intentionally or by user error), the private key is written unencrypted, and the binary emits only a yellow-text warning rather than an error (`gen_ssl_cert.cpp:157–158`). An attacker who can read the file system gets the raw key with no further barrier.

### privacy_leak
`non_reachability:` No ring-signature, stealth-address, or amount-commitment data is processed; generates transport TLS certs only.

### rpc_wallet_rce_dos
`non_reachability:` Standalone offline CLI binary with no RPC listener, no daemon socket, and no inbound network surface; it writes files but does not serve any interface.

## 10. Open questions / unverified

1. **Windows file permissions**: `set_strict_default_file_permissions` is explicitly a no-op on MinGW (`common/util.cpp:555–556`). It is unverified whether the Windows build sets any ACL-level restriction on the written key file by another code path, or leaves it world-readable.
2. **In-memory key lifetime**: The RSA private key is held in an OpenSSL `EVP_PKEY` and then serialized into a `std::string private_key` (`gen_ssl_cert.cpp:206`). It is unclear from this component alone whether OpenSSL clears the key material when `EVP_PKEY_free` is eventually called, or whether the `std::string` is zeroed before deallocation. The `epee::wipeable_string` is used only for the passphrase (`gen_ssl_cert.cpp:124`), not for the serialized key string.
3. **Passphrase cipher choice**: The private key is encrypted with `EVP_aes_128_cfb()` when a passphrase is given (`gen_ssl_cert.cpp:191`). Whether AES-128-CFB is the appropriate choice for PKCS#8 key encryption (vs. AES-256-CBC or a KDF with higher iteration count) is a cryptographic-quality question outside the scope of this map.
4. **`epee::file_io_utils::save_string_to_file` atomicity**: Whether the file write is atomic or can leave a partial key on disk under power loss is not traced in this component.

## 11. Provenance

- **Model**: claude-sonnet-4-6 (Claude Code blind page-build agent)
- **Passes**: 1 (single-pass read + write)
- **Files read**:
  - `$STAGING/inputs/page-template.md`
  - `$STAGING/inputs/risk-taxonomy.md`
  - `$STAGING/inputs/deny-read.md`
  - `$STAGING/inputs/DISCLOSURE-excerpt.md`
  - `$STAGING/monero/src/gen_ssl_cert/gen_ssl_cert.cpp`
  - `$STAGING/monero/src/gen_ssl_cert/CMakeLists.txt`
  - `$STAGING/monero/src/common/util.cpp` (lines 550–561, `set_strict_default_file_permissions`)
  - `$STAGING/monero/contrib/epee/src/net_ssl.cpp` (lines 151–188, `create_rsa_ssl_certificate`)
  - `$STAGING/monero/contrib/epee/include/net/net_ssl.h` (grep excerpts for declarations)
- **Pin**: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- **Attestation**: This page was authored from source code and in-tree comments only. I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
