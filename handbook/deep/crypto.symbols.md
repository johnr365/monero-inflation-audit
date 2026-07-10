# crypto — deep symbol annex (call-chains + per-symbol risk rows)

Component: `crypto` (`src/crypto/`, incl. `crypto/wallet/`). Pin
`101e607139dd26e1b58006ac1d4b9c86b8c7c418`. SECOND, cross-checking pass over the breadth page
`out/components/crypto.md`. This annex is a **coverage map derived from source + in-tree comments
only** — not a correctness proof. Paths below are relative to `src/` unless absolute.

**Standing caveat (true for every row).** This component is a *primitive provider*. It supplies
ed25519 field/group arithmetic, the CryptoNote key/derivation/signature/key-image primitives, the
hash family, and a process RNG. It performs **local algebraic checks** (canonical-encoding gate,
scalar-range gate, challenge-sum equality, cofactor clearing) but holds **no chain state** and makes
**no standalone block/tx accept-or-reject decision**. Every accept/reject decision that consumes
these primitives lives in a *caller* — `cryptonote_core`, `ringct`, `cryptonote_basic` — outside
`src/crypto/`. Severities here are anchored to the counterfactual "impact if *this primitive's* local
check were absent", not to residual unease about checks that live in another component.

---

## 1. Call-chain table — how each primitive is reached from a consensus verify path

Two consensus verify families reach this component: the **legacy (pre-RingCT, tx.version == 1)**
CryptoNote ring-signature path, and the **RingCT (CLSAG/MLSAG + range proof)** path. The accept/reject
decision is always taken by the caller; the rightmost in-`crypto` column is where the *local* check
returns its bit/result to that caller.

| # | Consensus caller (decision owner), file:line | → crypto entry (file:line) | → primitive(s) inside crypto (file:line) | local result returned |
|---|---|---|---|---|
| L0 | `cryptonote_core/cryptonote_core.cpp:912` rejects key image "not in the valid domain"; the curve-order torsion gate `l·I == identity` is at `cryptonote_core/cryptonote_core.cpp:1073` (`rct::scalarmultKey(ki, curveOrder()) == identity`) | — (torsion gate computed in `ringct`, not `crypto`) | the `ge_*`/`sc_*` primitives backing `scalarmultKey` live in this component | n/a — torsion decision owned by core/ringct |
| L1 | `cryptonote_core/tx_verification_utils.cpp:198` `crypto::check_ring_signature(tx_prefix_hash, k_image, mix_ring, sig)` (gated `tx.version==1`, `tx_verification_utils.cpp:167-168`) | `crypto.cpp:711` `check_ring_signature` | per-member `sc_check(sig.c)`,`sc_check(sig.r)` `crypto.cpp:735`; `ge_frombytes_vartime(image)` `crypto.cpp:726`; `ge_frombytes_vartime(pubs[i])` `crypto.cpp:738`; `hash_to_ec(pubs[i])` `crypto.cpp:743`; challenge sum `sc_sub`/`sc_isnonzero` `crypto.cpp:749-750` | `bool` (`crypto.cpp:750`) → caller's accept/reject |
| L1a | (inside L1) `hash_to_ec` `crypto.cpp:611` | `crypto.cpp:615-618` | `cn_fast_hash` `crypto.cpp:615`; `ge_fromfe_frombytes_vartime` `crypto.cpp:616`; `ge_mul8` (cofactor) `crypto.cpp:617` | `ge_p3 res` (point on prime-order subgroup) |
| L1b | (inside L1) scalar range gate `crypto.cpp:735` | `crypto-ops.c:3822` `sc_check` | constant-time `< l` test `crypto-ops.c:3831-3840` | `int` (0 = canonical) |
| L1c | (inside L1) point decode gate `crypto.cpp:726,738` | `crypto-ops.c:1333` `ge_frombytes_vartime` | canonical-encoding reject `crypto-ops.c:1362-1367`; on-curve solve + sign `crypto-ops.c:1400-1419` | `int` (0 = decoded valid) |
| R1 | `cryptonote_core/blockchain.cpp:3236` `expand_transaction_2` → `ringct/rctSigs.cpp` `verRct*`/`verRctCLSAG*` (RingCT semantics) | `ringct` calls *this* component's `ge_frombytes_vartime`, `ge_scalarmult*`, `sc_check`, `sc_reduce32`, `cn_fast_hash` | e.g. `ge_frombytes_vartime` `crypto-ops.c:1333`; `sc_check` `crypto-ops.c:3822`; `ge_scalarmult` `crypto-ops.c:2037`; `ge_scalarmult_base` `crypto-ops.c:1638` | per-call `int`/point → consumed by ringct's accept/reject |
| R1a | `ringct/rctOps.cpp:428` `isInMainSubgroup` → `toPointCheckOrder` (RingCT key-image / aux-image subgroup test; bad-image rejects e.g. `ringct/rctSigs.cpp:489,887,898`) | `crypto-ops.c:1333` `ge_frombytes_vartime` then order check | decode `crypto-ops.c:1333`; the `l·A` order multiply is in `ringct`, using crypto's `ge_*` | `bool` owned by ringct |
| P1 | PoW: `cryptonote_core/blockchain.cpp` block-validity → `cn_slow_hash`/`rx_slow_hash` (`hash.h:80,107`) | `slow-hash.c` / `rx-slow-hash.c` | Keccak permutation `keccak.c:119`; `tree_hash` merkle root `tree-hash.c` | 32-byte hash → caller's difficulty check |

Notes on the table:
- L0/R1a are the **torsion-freeness** decisions for key images. They are reached *through* this
  component's `ge_frombytes_vartime`, but the actual `l·I == identity` / `lA` multiply-and-compare
  is performed in `cryptonote_core`/`ringct`, **not** in `src/crypto/`. See §2 torsion row.
- `check_ring_signature` (L1) is the only consensus *decision-shaped* function this component
  exports (it returns the verify bit directly); everything else returns a value the caller decides on.

---

## 2. Per-symbol risk rows

Each row states, **in my own words**, the property the symbol enforces or assumes, where attacker
bytes reach it, and the in-component check (or its explicit absence). Cited `file:line` for every row.

### `generate_key_image` — `crypto.cpp:621`
- **Property it computes/assumes.** Produces the key image `I = sec · Hp(pub)` where
  `Hp = hash_to_ec` (`crypto.cpp:625-627`). The no-double-spend invariant assumes `I` is a
  *deterministic, collision-resistant, torsion-free* function of the spent output's secret, so that
  one output maps to exactly one key image. Determinism/torsion-freeness rest on `hash_to_ec`'s
  cofactor clearing (`ge_mul8`, `crypto.cpp:617`) landing `Hp(pub)` in the prime-order subgroup.
- **Attacker input.** `pub` is an output public key from the chain; `sec` is the spender's own
  secret. In the *honest sign* direction the secret is not attacker-supplied, so the image is well
  formed by construction. The attacker-facing risk is on the **verify** side (next row), where a
  crafted `I` byte string arrives independently of any honest `generate_key_image` call.
- **Local check here / absence.** Only a debug `assert(sc_check(&sec)==0)` (`crypto.cpp:624`) — a
  `NDEBUG`-stripped sanity assert, not a runtime gate. `generate_key_image` performs **no**
  subgroup/torsion check on its output; correctness of the produced image is structural.
- **Risk class.** double_spend (the image it computes is the object the consensus key-image-uniqueness
  rule keys on). Severity is bounded because the *acceptance* of a malformed image is decided by
  `check_ring_signature` + the core torsion gate, not here.

### `check_ring_signature` — `crypto.cpp:711`
- **Property it enforces.** Verifies a legacy CryptoNote ring signature: that the signer knows the
  secret for one ring member and that the supplied key image `I` is consistently bound to that ring.
  The binding is the challenge-sum identity recomputed at `crypto.cpp:732-748` and tested
  `sc_isnonzero(h - Σc_i) == 0` at `crypto.cpp:749-750`. This is the only function in the component
  that returns a consensus accept/reject bit directly.
- **Attacker input.** `prefix_hash`, `image`, `pubs[]`, `sig[]` all arrive from a P2P/RPC tx blob
  via `cryptonote_core/tx_verification_utils.cpp:198` (the `tx.version==1` path).
- **Local checks here.** (a) per-member scalar canonicality `sc_check(sig.c)`, `sc_check(sig.r)`
  (`crypto.cpp:735`, rejects on non-canonical); (b) canonical point decode of the image
  (`ge_frombytes_vartime`, `crypto.cpp:726`) and each ring pubkey (`crypto.cpp:738`); (c) the
  challenge-sum equality (`crypto.cpp:749-750`).
- **Absence — torsion gate.** It does **NOT** multiply the image by the curve order `l` and does
  **NOT** reject small-subgroup/torsion components on `image`. There is `none found` in this function
  for a prime-order key-image check. That gate is in callers: `cryptonote_core/cryptonote_core.cpp:1073`
  (`l·I == identity`) and `ringct/rctOps.cpp:428` `isInMainSubgroup`. This is a
  boundary-of-responsibility note, not a demonstrated bypass — I could not trace, from `src/crypto/`
  alone, a concrete accept of a torsioned image to a doubled spend (the rejecting check exists, just
  in another component). Flagged for the cross-walk; matches breadth §9/§10.
- **DoS note.** `malloc(rs_comm_size(pubs_count))` (`crypto.cpp:718`) sized by attacker `pubs_count`;
  on failure returns `false` (`crypto.cpp:719-720`) rather than aborting. Count is bounded upstream by
  relay/weight limits in `cryptonote_core` (`none found` here).
- **Risk class.** double_spend / chain_split (the accept/reject bit).

### `ge_frombytes_vartime` — `crypto-ops.c:1333` (canonical-encoding gate)
- **Property it enforces.** Decompresses a 32-byte little-endian `y || sign` encoding into a curve
  point, **and** rejects non-canonical field encodings (a `y` coordinate `>= q`). The explicit
  canonical reject is `crypto-ops.c:1362-1367` (returns `-1` for the unique high-bit pattern that
  would be `y >= q`); on-curve solving and sign disambiguation are `crypto-ops.c:1400-1419`. This is
  the single shared decoder used by *every* in-tree consensus point input.
- **Attacker input.** Every point that crosses a verify boundary: ring image/pubkeys
  (`crypto.cpp:726,738`), Schnorr pubkey (`crypto.cpp:327`), tx-proof points (`crypto.cpp:514-517`),
  derivation pubkey (`crypto.cpp:195`), address check (`crypto.cpp:177`), and all `ringct` point
  decodes (e.g. `ringct/rctOps.cpp:438-439`).
- **Local check / absence.** Enforces **canonical encoding + on-curve**; it does **NOT** enforce
  **prime-order / torsion-freeness** — a valid-but-low-order or torsioned point decodes successfully
  (returns 0). Torsion enforcement, where required, is the caller's `l·P`/`isInMainSubgroup`
  responsibility (`cryptonote_core.cpp:1073`, `rctOps.cpp:428`). Because a *single* C implementation
  is shared by all consensus callers, intra-codebase encode/decode divergence is not expected; a
  cross-implementation conformance test is `none found` inside this component (chain_split surface).
- **Risk class.** chain_split (canonical-reject determinism), double_spend (it is the image's
  encoding gate but not its torsion gate).

### `sc_check` / `sc_reduce` / `sc_reduce32` — `crypto-ops.c:3822`, `:1727`, `:2432` (scalar canonicalization)
- **Property they enforce.** `sc_check` (`crypto-ops.c:3822`) is a **constant-time test that a
  32-byte scalar is the canonical reduced value `< l`** (returns 0 iff canonical), via the
  signed-limb comparison at `crypto-ops.c:3831-3840`. `sc_reduce32` (`crypto-ops.c:2432`) **forces**
  a 32-byte value into `[0,l)` by reducing mod `l` (used to canonicalize hash output and freshly
  generated secrets, e.g. `hash_to_scalar` `crypto.cpp:145`, `generate_keys` `crypto.cpp:167`).
  `sc_reduce` (`crypto-ops.c:1727`) reduces a 64-byte value mod `l`. `sc_isnonzero`
  (`crypto-ops.c:3843`) is the `≠ 0` test used for nonce/challenge non-degeneracy.
- **Attacker input.** Signature scalars `sig.c`,`sig.r` from a tx blob reach `sc_check` in the verify
  paths: ring (`crypto.cpp:735`), Schnorr (`crypto.cpp:330`), tx-proof (`crypto.cpp:518`); RingCT
  scalars reach `sc_check`/`sc_reduce*` from `ringct` (cross-check: breadth §4 cites
  `ringct/rctSigs.cpp:479`).
- **Distinction that matters.** `sc_check` is a *gate that rejects* a non-canonical scalar; the
  `sc_reduce*` family *silently transforms* a value into canonical form. On a verify path the code
  uses the **gate** (`sc_check`) so a non-canonical attacker scalar is *rejected*, not silently
  folded — important for signature malleability / chain-split: two implementations must agree to
  reject the same non-canonical scalars. Whether *every* consensus scalar field is `sc_check`-gated
  before use (vs. some only `sc_reduce`'d) is a `ringct`/`cryptonote_core` cross-walk question
  (`none found` resolvable inside this component) — matches breadth §10.
- **Risk class.** chain_split / double_spend (scalar malleability on verify), consensus correctness.

### `hash_to_ec` + `ge_mul8` — `crypto.cpp:611`, `crypto-ops.c:2300` (cofactor clearing)
- **Property it enforces.** `hash_to_ec` maps an output pubkey to the key-image base point
  `Hp(P) = 8 · fromfe(keccak(P))`: `cn_fast_hash` (`crypto.cpp:615`) → `ge_fromfe_frombytes_vartime`
  Elligator-style map (`crypto.cpp:616`) → `ge_mul8` cofactor multiply (`crypto.cpp:617`). The
  `ge_mul8` step (`crypto-ops.c:2300-2307`, three doublings) **clears the cofactor 8**, so the
  resulting `Hp(P)` lands in the prime-order subgroup *by construction*. This is what makes the key
  image `I = sec·Hp(P)` torsion-free on the *honest* side, and it is the same construction the
  generator self-check uses (`reproduce_generator_H`, `generators.cpp:101,114`).
- **Attacker input.** `P` (`pubs[i]`) is an attacker-influenceable ring member during ring-sig
  verify (`crypto.cpp:743`, `crypto.cpp:686,698` on the generate side). Note: `hash_to_ec` operates
  on the *pubkey base*, not on the supplied image — so even an attacker-crafted ring uses an
  honestly-cofactor-cleared base point.
- **Local check / absence.** Cofactor clearing is *enforced* (`ge_mul8`, `crypto.cpp:617`). What is
  **not** provable from byte-level C alone in blind scope: whether every attacker-chosen `P` yields a
  *unique* `Hp(P)` (surjectivity / collision-freeness of `ge_fromfe_frombytes_vartime`,
  `crypto-ops.c:2309`). That is a cryptographic claim (deny-read on research papers) — `none found`
  here is "not analyzable", not "absent". Matches breadth §10.
- **Risk class.** double_spend (key-image determinism), privacy (derivation also uses `ge_mul8`,
  `crypto.cpp:199`).

### Subgroup / torsion question — where it IS and is NOT enforced
- **IS enforced (cofactor clearing on bases / shared secrets), inside crypto:** `ge_mul8` clears the
  cofactor on the key-image base (`crypto.cpp:617`), on the ECDH shared secret
  `8·(b·A)` (`generate_key_derivation`, `crypto.cpp:199`), and in the generator self-check
  (`generators.cpp:114`). After these multiplies the points are in the prime-order subgroup by
  construction.
- **NOT enforced on attacker-supplied points, inside crypto:** `ge_frombytes_vartime`
  (`crypto-ops.c:1333`) checks canonical encoding + on-curve but **not** prime order. Neither
  `check_ring_signature` (`crypto.cpp:711`) nor `generate_key_image` (`crypto.cpp:621`) multiplies
  the *supplied* key image by `l` or rejects torsion components. So a torsioned/low-order point that
  is canonically encoded **decodes successfully here**.
- **Where the torsion decision actually lives (callers, cross-checked):**
  `ringct/rctOps.cpp:428` `isInMainSubgroup` (RingCT key-image / aux-image validity, invoked at e.g.
  `ringct/rctSigs.cpp:489,887,898`), and the legacy/global consensus gate
  `cryptonote_core/cryptonote_core.cpp:1073` (`rct::scalarmultKey(ki, curveOrder()) == identity`,
  i.e. `l·I == identity`), reached after `cryptonote_core.cpp:912` ("key image not in the valid
  domain"). **These are outside `src/crypto/`.** The cross-walk must confirm that BOTH the legacy
  ring-sig input path and the RingCT path route every consensus key image through one of these gates,
  since this component does not. This is a coverage-boundary observation, not a code-grounded bypass —
  the DISCLOSURE stop condition was **not** triggered.

---

## 3. Discrepancies vs the breadth page (`out/components/crypto.md`)

I cross-checked the breadth page against the source and found **no contradictions**; the breadth
labels and §9/§10 notes are source-consistent. Refinements / additions this annex contributes:

1. **Torsion gate now has a concrete consensus citation.** Breadth §9 double_spend / §10 say the
   key-image prime-order check lives "outside `src/crypto/`" and cite `ringct/rctOps.cpp:428`
   `isInMainSubgroup`. This annex adds the **legacy/global** consensus gate I located:
   `cryptonote_core/cryptonote_core.cpp:1073` (`l·I == identity`, preceded by the "valid domain"
   reject at `cryptonote_core.cpp:912`). Breadth did not cite this specific line; not a conflict, a
   fill-in. (Both citations are in *other* components and were located by allowed source search; the
   cross-walk should line-verify them against those components' own pages.)
2. **`sc_check` vs `sc_reduce*` distinction.** Breadth lists both symbols but does not spell out that
   verify paths use the **rejecting gate** `sc_check` (`crypto.cpp:735,330,518`) while
   key/hash generation uses the **silently-reducing** `sc_reduce32` (`crypto.cpp:145,167`). This
   gate-vs-transform distinction is the load-bearing point for scalar-malleability/chain-split and is
   made explicit here. Consistent with breadth §10's open question.
3. **`check_ring_signature` is the lone decision-shaped export.** Breadth §7 reaches the same
   conclusion; this annex states it sharply: it is the only function returning a consensus
   accept/reject bit directly (`crypto.cpp:750`), all other symbols return values the caller decides
   on. No discrepancy.
4. **Caller line `tx_verification_utils.cpp:198` verified.** Breadth §4/§7 cite it; I confirmed the
   call at that line and the `tx.version==1` gating at `tx_verification_utils.cpp:167-168`. No
   discrepancy.

---

## 4. Provenance

- **Model:** Claude Opus 4.8 (1M context). SECOND (cross-checking) pass, symbol-annex.
- **Files read (source + in-tree comments only):** `crypto/crypto.cpp`, `crypto/crypto.h` (via
  breadth refs), `crypto/crypto-ops.h`, targeted `crypto/crypto-ops.c`
  (`ge_frombytes_vartime`, `ge_mul8`, `ge_fromfe_frombytes_vartime`, `sc_check`, `sc_reduce32`,
  `sc_isnonzero`, `ge_p3_is_point_at_infinity_vartime`), `crypto/generators.cpp`, directory listing of
  `crypto/` and `crypto/wallet/`. Caller citations located by allowed grep over the isolated tree:
  `cryptonote_core/tx_verification_utils.cpp`, `cryptonote_core/cryptonote_core.cpp`,
  `cryptonote_core/blockchain.cpp`, `ringct/rctOps.cpp`, `ringct/rctSigs.cpp` (cross-component lines —
  to be line-verified against those components' pages in the cross-walk).
- **Cross-check input read:** `out/components/crypto.md` (the breadth page).
- **Attestation:** Derived everything from source code + in-tree comments at the pin. I did NOT read
  research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/
  gpt-5.5-retest/research papers, *.tmp.md, gpt-* files). No live inflation/double-spend candidate was
  confirmed; the key-image torsion observation is a coverage-boundary note (the enforcing check exists
  in `cryptonote_core`/`ringct`), so the DISCLOSURE-excerpt stop condition was not triggered.
