---
component: mnemonics
path: src/mnemonics/
owned_paths: ["src/mnemonics/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "electrum-words.cpp::crypto::ElectrumWords::words_to_bytes"
  - "electrum-words.cpp::crypto::ElectrumWords::bytes_to_words"
  - "electrum-words.cpp::create_checksum_index"
  - "electrum-words.cpp::checksum_test"
  - "electrum-words.cpp::find_seed_language"
  - "language_base.h::Language::Base::populate_maps"
  - "singleton.h::Language::Singleton::instance"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: none, like: rare, conf: high}
  theft_keycompromise: {sev: med,  like: poss, conf: med}
  privacy_leak:        {sev: none, like: rare, conf: high}
  rpc_wallet_rce_dos:  {sev: low,  like: rare, conf: med}
---

## 1. Purpose

The `mnemonics` component implements Electrum-style mnemonic seed encoding and decoding for Monero wallet keys. It translates a 32-byte secret key to and from a human-readable word list (25 words including a CRC-32 checksum word), enabling wallet backup and restoration. Thirteen languages are supported, each as a static 1626-word list with a configurable unique-prefix length for prefix-based word matching during restore. The component is wallet-only; it participates in no network or consensus logic.

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| `electrum-words.h` | `crypto::ElectrumWords::words_to_bytes` (×2 overloads) | Decode mnemonic string → raw bytes or `crypto::secret_key` | electrum-words.h:74,83 |
| `electrum-words.h` | `crypto::ElectrumWords::bytes_to_words` (×2 overloads) | Encode raw bytes or `crypto::secret_key` → mnemonic string | electrum-words.h:94,104 |
| `electrum-words.h` | `crypto::ElectrumWords::get_language_list` | Returns supported language list | electrum-words.h:112 |
| `electrum-words.h` | `crypto::ElectrumWords::get_is_old_style_seed` | Detects legacy 24-word seeds (no checksum) | electrum-words.h:119 |
| `electrum-words.cpp` | `find_seed_language` (internal) | Iterates language singletons; tries trimmed-prefix + checksum matching | electrum-words.cpp:91 |
| `electrum-words.cpp` | `create_checksum_index` (internal) | Computes CRC-32 over trimmed words, returns `checksum % word_list.size()` | electrum-words.cpp:192 |
| `electrum-words.cpp` | `checksum_test` (internal) | Verifies last seed word equals word at checksum index | electrum-words.cpp:218 |
| `language_base.h` | `Language::Base` | Abstract base class; owns `word_list`, `word_map`, `trimmed_word_map`, `unique_prefix_length` | language_base.h:101 |
| `language_base.h` | `Language::Base::populate_maps` | Builds hash maps; enforces 1626-word count; throws on duplicate prefix or short word | language_base.h:120 |
| `language_base.h` | `Language::utf8prefix` | Returns first N UTF-8 characters of a string for prefix matching | language_base.h:60 |
| `language_base.h` | `Language::WordHash` / `Language::WordEqual` | Case-folding, canonical-UTF-8 hash/equality for word maps | language_base.h:77,86 |
| `singleton.h` | `Language::Singleton<T>::instance` | Lazy-init singleton per language class | singleton.h:56 |
| `english.h` … `lojban.h` | `Language::<Name>` concrete classes (12 active + `EnglishOld`) | Static word arrays + `unique_prefix_length`; call `populate_maps()` in constructor | e.g. english_old.h:54 |
| `CMakeLists.txt` | `mnemonics` library target | Links against `epee`, `easylogging`, `Boost::system` | CMakeLists.txt:38 |

## 3. Public surface / entry points

All public API lives in `electrum-words.h` under `namespace crypto::ElectrumWords`:

- `words_to_bytes(words, dst_bytes, len, duplicate, language_name)` — generic decode (electrum-words.h:74)
- `words_to_bytes(words, dst_secret_key, language_name)` — convenience secret_key decode (electrum-words.h:83)
- `bytes_to_words(src_ptr, len, words_out, language_name)` — generic encode (electrum-words.h:94)
- `bytes_to_words(src_secret_key, words_out, language_name)` — convenience secret_key encode (electrum-words.h:104)
- `get_language_list(languages_vec, english)` — populates language name list (electrum-words.h:112)
- `get_is_old_style_seed(seed)` — returns true when word count ≠ 25 (electrum-words.h:119)
- `get_english_name_for(name)` — maps native name → English name (electrum-words.h:126)
- `is_valid_language(language)` — checks if a language string is recognized (electrum-words.h:128)

No RPC handlers are defined in this component directly. It is consumed by higher-level wallet layers.

## 4. Inbound relations

| From-component | Call site | Symbol called |
|---|---|---|
| wallet → `wallet2.cpp` | wallet2.cpp:618 | `ElectrumWords::words_to_bytes` (restore from seed) |
| wallet → `wallet2.cpp` | wallet2.cpp:1454 | `ElectrumWords::bytes_to_words` (export seed) |
| wallet → `wallet2.cpp` | wallet2.cpp:678–679 | `old_language_name`, `get_is_old_style_seed` |
| wallet → `wallet_rpc_server.cpp` | wallet_rpc_server.cpp:754 | `ElectrumWords::words_to_bytes` (RPC restore_deterministic_wallet) |
| wallet → `wallet_rpc_server.cpp` | wallet_rpc_server.cpp:4257 | `ElectrumWords::bytes_to_words` (RPC query_key → seed) |
| wallet → `api/wallet.cpp` | wallet.cpp:754 | `ElectrumWords::words_to_bytes` |
| simplewallet → `simplewallet.cpp` | simplewallet.cpp:4136 | `ElectrumWords::words_to_bytes` |
| simplewallet → `simplewallet.cpp` | simplewallet.cpp:4862 | `ElectrumWords::bytes_to_words` |

## 5. Outbound relations

From `CMakeLists.txt:43–48` and `#include` directives in `electrum-words.cpp`:

- **epee** library — `wipeable_string`, `misc_language`, `int-util` (SWAP32LE), `misc_log_ex`
- **easylogging** — logging macros (MINFO, MERROR, MWARNING)
- **Boost.System** — via CMakeLists.txt:46; `boost/crc.hpp` used directly in `create_checksum_index` (electrum-words.cpp:207)
- **crypto** — `crypto/crypto.h` for `crypto::secret_key` declaration (electrum-words.h:44)
- **common/utf8.h** — `tools::utf8canonical` used in `WordHash` and `WordEqual` (language_base.h:81,91)
- **fnv1.h** — `epee::fnv::FNV1a` for word hash (language_base.h:83)

## 6. Key data structures

| Type | Owner file | Fields of note |
|---|---|---|
| `Language::Base` | `language_base.h:101` | `word_list` (1626 strings), `word_map` (full→index), `trimmed_word_map` (prefix→index), `language_name`, `english_language_name`, `unique_prefix_length` |
| `Language::WordHash` | `language_base.h:77` | Functor; applies `utf8canonical` + `towlower` then FNV-1a hash |
| `Language::WordEqual` | `language_base.h:86` | Functor; case-folds both strings then compares |
| `epee::wipeable_string` | epee (external) | Securely-wipeable string; used for all key material in this component |
| `crypto::secret_key` | `crypto/crypto.h` | 32-byte secret; the primary output of `words_to_bytes` / input of `bytes_to_words` |

The encoding arithmetic (electrum-words.cpp:317–323 decode; electrum-words.cpp:410–412 encode) packs/unpacks 4 bytes as three base-1626 digits using modular arithmetic, with a consistency check at decode (electrum-words.cpp:325–329).

## 7. Consensus reachability

Not consensus-reachable. The `mnemonics` component operates entirely within the wallet stack. It converts a secret key between byte form and mnemonic form; it has no path to block or transaction acceptance/rejection logic. The output (`crypto::secret_key`) is used for signing and view-key derivation, but those cryptographic operations live in `src/crypto/` and downstream wallet code, not here. No block-validation code includes or calls into `src/mnemonics/`.

Reachability cap applies: `inflation`, `double_spend`, and `chain_split` are capped at `none`.

## 8. Trust boundaries & untrusted inputs

| Input surface | Entry point | File:line |
|---|---|---|
| User-supplied seed words (CLI restore) | `simplewallet.cpp` passes user string → `words_to_bytes` | simplewallet.cpp:4136; electrum-words.cpp:264 |
| RPC `restore_deterministic_wallet` seed field | `wallet_rpc_server.cpp` passes RPC body field → `words_to_bytes` | wallet_rpc_server.cpp:754; electrum-words.cpp:264 |
| Wallet API seed string (external API callers) | `api/wallet.cpp` → `words_to_bytes` | wallet.cpp:754; electrum-words.cpp:264 |
| Language name string (caller-supplied) | `bytes_to_words` looks up by name; unrecognized returns false | electrum-words.cpp:390–396 |

Attacker-controlled input (a malformed or adversarially crafted seed string) enters at `words_to_bytes` (electrum-words.cpp:264). The input is split into words, counted, matched against word maps, and checksum-checked before any bytes are produced.

## 9. Per-bug-class risk

### inflation

Label: `none`

non_reachability: This component encodes/decodes wallet keys; it produces no transactions, outputs, or emission values and is not reachable from any block or tx validation path.

### double_spend

Label: `none`

non_reachability: Seed encoding/decoding does not interact with key-image creation, spent-output tracking, or ring signature construction; no path to double-spend logic exists.

### chain_split

Label: `none`

non_reachability: No consensus rule is evaluated here; the component cannot cause nodes to disagree on chain validity.

### consensus_dos

Label: `none`

non_reachability: No P2P or daemon validation path calls into `src/mnemonics/`; an attacker cannot reach this code without first authenticating to the wallet RPC layer.

### theft_keycompromise

Label: `med`

A flaw in the encode/decode round-trip, the checksum, or the word-list content that causes a user-supplied seed to decode to a wrong or guessable secret key would allow an attacker who knows the flaw to derive the victim's spend key.

- `attacker_input:` Adversarially crafted seed string enters `words_to_bytes` at electrum-words.cpp:264 via the user-supplied `words` parameter (e.g., through `wallet_rpc_server.cpp:754` or `simplewallet.cpp:4136`).
- `effect:` If `words_to_bytes` produces an incorrect 32-byte value for a given seed (wrong base-1626 decode, wrong checksum acceptance, or word-list collision), the derived `crypto::secret_key` is wrong or predictable; the wallet's funds are accessible to whoever knows the flaw (wallet2.cpp:618 passes result directly as `recovery_key`).
- `enforcing_check:` CRC-32 checksum check in `checksum_test` (electrum-words.cpp:218–238) and consistency assertion `w[0] % word_list_length == w[1]` (electrum-words.cpp:325–329); `populate_maps` throws on duplicate prefix or short word at construction time (language_base.h:125,134,149).
- `boundary_condition:` n/a — operates unconditionally whenever a wallet is restored from a seed; no HF gate.

Severity `med` (not `high`) because: (1) the checksum is a strong error-detection control reducing accidental collision risk; (2) a deliberate flaw would require a poisoned word list or arithmetic bug that passes the consistency check; (3) the scope is wallet key material, not consensus supply. Likelihood `poss` because user-supplied seed strings are a real external input surface that reaches this code through multiple caller paths including the wallet RPC. Confidence `med` because the arithmetic correctness and word-list collision properties require deeper per-symbol verification that is out of scope for a shallow page.

### privacy_leak

Label: `none`

non_reachability: Seed encoding/decoding operates on local key material; no ring membership, output linkability, or stealth-address data is processed or transmitted here.

### rpc_wallet_rce_dos

Label: `low`

The seed string is an attacker-reachable input via the wallet RPC surface (`restore_deterministic_wallet`, `query_key`). A malformed input (e.g., extremely long word list, pathological UTF-8, or a string designed to stress the `find_seed_language` loop) could cause unexpected behavior inside `words_to_bytes`.

- `attacker_input:` Seed field in `restore_deterministic_wallet` RPC request body → `wallet_rpc_server.cpp:754` → `ElectrumWords::words_to_bytes` at electrum-words.cpp:264.
- `effect:` Abnormal behavior inside the language-detection loop or UTF-8 prefix handling could cause a wallet RPC crash/DoS (no RCE path visible from source); effect is limited to the wallet process, not the daemon. (electrum-words.cpp:116–183; language_base.h:60–75)
- `enforcing_check:` Word count validation at electrum-words.cpp:282–287 (`seed.size()` check) and false-return on language mismatch at electrum-words.cpp:296–299 limit processing before the main decode loop. The `utf8prefix` function at language_base.h:60 iterates byte-by-byte with `avail` bounds tracking.
- `boundary_condition:` Wallet RPC authentication gate is the primary boundary; unauthenticated callers cannot reach this path.

Severity `low` (not `med`) because no memory-corruption or code-execution path is visible; worst case is a wallet RPC process termination. Confidence `med` because UTF-8 handling edge cases in `utf8prefix` were not exhaustively traced.

## 10. Open questions / unverified

1. **Arithmetic round-trip invertibility**: The base-1626 packing at electrum-words.cpp:322–323 and the unpacking at electrum-words.cpp:410–412 have not been formally verified to be mutual inverses for all 32-bit values; the consistency check at electrum-words.cpp:325 only catches one modular residue.
2. **Word-list collision across languages**: `find_seed_language` iterates all language singletons and takes the first full match (with checksum). It is unclear whether two different languages could match the same seed with a valid checksum, potentially causing non-deterministic key derivation.
3. **`utf8prefix` well-formedness assumption**: The comment at language_base.h:54 states "Assumes well formedness. No check is made for this." — malformed UTF-8 in an attacker-supplied seed word could produce undefined iteration behavior.
4. **`ALLOW_DUPLICATE_PREFIXES` / `ALLOW_SHORT_WORDS` flags**: Several language constructors may pass these flags (not verified in this read); if a language allows duplicate prefixes and is matched via trimmed map, two different words could decode to the same index.
5. **EnglishOld absent from `get_language_list`**: `find_seed_language` includes `EnglishOld` (electrum-words.cpp:108) but `get_language_list` (used by `bytes_to_words`) does not (electrum-words.cpp:437–454); asymmetry means old seeds can be decoded but never re-encoded to the same language.
6. **CRC-32 collision probability**: The checksum is `crc32(trimmed_words) % 24`; collision resistance of CRC-32 mod 24 for adversarially chosen word substitutions was not analyzed.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: single pass; all source files in `src/mnemonics/` read; caller grep run against `src/wallet/`, `src/simplewallet/`
- **Files read** (all under `$STAGING/monero/src/mnemonics/` unless noted):
  - `electrum-words.h`, `electrum-words.cpp`
  - `language_base.h`, `singleton.h`
  - `english.h` (header only, word list not read), `english_old.h` (first 60 lines)
  - `CMakeLists.txt`
  - Input templates: `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`, `inputs/DISCLOSURE-excerpt.md`
  - Caller grep results in `src/wallet/wallet2.cpp`, `src/wallet/wallet_rpc_server.cpp`, `src/wallet/api/wallet.cpp`, `src/simplewallet/simplewallet.cpp`
- **Attestation**: did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
