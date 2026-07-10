---
component: ringct
path: src/ringct/
owned_paths: ["src/ringct/**"]
depth: deep
consensus_critical: true
key_symbols:
  - "rctSigs.cpp::rct::verRctSemanticsSimple"
  - "rctSigs.cpp::rct::verRctNonSemanticsSimple"
  - "rctSigs.cpp::rct::verRct"
  - "rctSigs.cpp::rct::verRctCLSAGSimple"
  - "rctSigs.cpp::rct::verRctMGSimple"
  - "rctSigs.cpp::rct::MLSAG_Ver"
  - "rctSigs.cpp::rct::verRange"
  - "bulletproofs.cc::bulletproof_VERIFY"
  - "bulletproofs_plus.cc::bulletproof_plus_VERIFY"
  - "rctOps.cpp::rct::genC"
  - "rctOps.cpp::rct::addKeys"
  - "rctTypes.cpp::rct::n_bulletproof_amounts_base"
risk:
  inflation:           {sev: high, like: rare, conf: med}
  double_spend:        {sev: med,  like: rare, conf: med}
  chain_split:         {sev: med,  like: rare, conf: med}
  consensus_dos:       {sev: med,  like: poss, conf: med}
  theft_keycompromise: {sev: low,  like: rare, conf: med}
  privacy_leak:        {sev: low,  like: rare, conf: low}
  rpc_wallet_rce_dos:  {sev: low,  like: rare, conf: low}
---

## 1. Purpose
`src/ringct/` implements Monero's RingCT (Ring Confidential Transactions) cryptography: amount range proofs (legacy Borromean `proveRange`/`verRange`, plus Bulletproofs and Bulletproofs+), ring signatures (MLSAG and CLSAG) that prove input ownership and produce key images, Pedersen-commitment math (`C = aG + bH`), and the per-transaction verification entry points `verRct` / `verRctSemanticsSimple` / `verRctNonSemanticsSimple`. These functions are the cryptographic core that enforces the two supply invariants: amounts balance (no inflation) and each ring exposes a deterministic key image (basis for no-double-spend). The header comment summarises the design as "verifies that all signatures (rangeProogs, MG sig, sum inputs = outputs) are correct" (`rctSigs.cpp:1276-1277`).

## 2. Key files & symbols
| file | symbol | role | path:line |
|---|---|---|---|
| rctSigs.cpp | `verRctSemanticsSimple` | per-tx batch semantics: balance check + range proofs | rctSigs.cpp:1344 |
| rctSigs.cpp | `verRctNonSemanticsSimple` | per-input ring-signature (CLSAG/MLSAG) check | rctSigs.cpp:1484 |
| rctSigs.cpp | `verRct` | full-RCT (legacy v1) semantics + MG check | rctSigs.cpp:1281 |
| rctSigs.cpp | `verRctCLSAGSimple` | CLSAG ring-sig verify (current type) | rctSigs.cpp:875 |
| rctSigs.cpp | `verRctMGSimple` | MLSAG simple ring-sig verify | rctSigs.cpp:844 |
| rctSigs.cpp | `MLSAG_Ver` | core MLSAG verification loop | rctSigs.cpp:462 |
| rctSigs.cpp | `verRange` | Borromean range-proof verify | rctSigs.cpp:567 |
| rctSigs.cpp | `verifyBorromean` | Borromean signature check | rctSigs.cpp:210 |
| rctSigs.cpp | `get_pre_mlsag_hash` | binds message to sig-base + proofs | rctSigs.cpp:602 |
| bulletproofs.cc | `bulletproof_VERIFY` | batch Bulletproof range verify | bulletproofs.cc:810 |
| bulletproofs_plus.cc | `bulletproof_plus_VERIFY` | batch Bulletproof+ range verify | bulletproofs_plus.cc:799 |
| rctOps.cpp | `genC` | build commitment `C = aG + amount*H` | rctOps.cpp:300 |
| rctOps.cpp | `addKeys`/`equalKeys`/`scalarmult8` | point add / equality / cofactor mul | rctOps.cpp:436,552,402 |
| rctTypes.cpp | `n_bulletproof_amounts_base` | maps proof L-size to #amounts; size sanity | rctTypes.cpp:258 |
| rctTypes.h | `rctSigPrunable::serialize_rctsig_prunable` | wire (de)serialization of prunable sig data | rctTypes.h:427 |
| rctTypes.h | `rctSigBase::serialize_rctsig_base` | wire (de)serialization of sig base | rctTypes.h:~330 |

## 3. Public surface / entry points
Externally-callable verification functions declared in `rctSigs.h`:
- `verRct(rv, semantics)` and inline `verRct(rv)` — rctSigs.h:130-131.
- `verRctSemanticsSimple(rv)` / `verRctSemanticsSimple(vector<const rctSig*>)` (batched) — rctSigs.h:132-133.
- `verRctNonSemanticsSimple(rv)` — rctSigs.h:134.
- inline `verRctSimple(rv)` = semantics && non-semantics — rctSigs.h:135.
- `decodeRct` / `decodeRctSimple` (wallet-side amount recovery) — rctSigs.h:136-139.
- `get_pre_mlsag_hash` — rctSigs.h:140.
- Bulletproof/Bulletproof+ verify wrappers `verBulletproof` / `verBulletproofPlus` (rctSigs.cpp:137-175) delegating to `bulletproof_VERIFY` (bulletproofs.cc:810) / `bulletproof_plus_VERIFY` (bulletproofs_plus.cc:799).
No RPC handlers, CLI commands or P2P sockets are defined in this component; it is a library (`monero_add_library(ringct ...)`, CMakeLists.txt:60).

## 4. Inbound relations
RingCT is invoked from the consensus layer in `src/cryptonote_core/`:
- `cryptonote_core/tx_verification_utils.cpp:87` → `rct::verRctNonSemanticsSimple(rv)` (per-input ring sigs, simple types).
- `cryptonote_core/tx_verification_utils.cpp:156` → `rct::verRct(rv, false)` (full-type non-semantics).
- `cryptonote_core/tx_verification_utils.cpp:411` → `rct::verRctSemanticsSimple(rv)` (RCTTypeSimple semantics).
- `cryptonote_core/tx_verification_utils.cpp:418` → `rct::verRct(rv, /*semantics=*/true)` (RCTTypeFull semantics).
- `cryptonote_core/tx_verification_utils.cpp:456` → `rct::verRctSemanticsSimple(rvv)` (batched semantics for current types).
- `cryptonote_core/blockchain.cpp:3236` `expand_transaction_2` reconstructs `rv.mixRing`, key images (II/I) and references the outPk commitments before these verify calls run.
- `cryptonote_basic/cryptonote_format_utils.cpp` reads/uses `rv.type`, bulletproof flags and `is_rct_*` helpers during tx expansion (e.g. lines 86,146-147,428-429).
Wallet code (`src/wallet/`, `src/device/`) calls the `genRct*` / `decodeRct*` prover/decoder paths (not consensus-critical for supply, but theft/privacy relevant).

## 5. Outbound relations
CMake (`CMakeLists.txt`): `ringct_basic` links `common`, `cncrypto` PUBLIC (lines 41-44); `ringct` links `common`, `cncrypto`, `device` PUBLIC (lines 64-71). `#include`s in `rctSigs.cpp:31-43`: `rctSigs.h`, `bulletproofs.h`, `bulletproofs_plus.h`, `cryptonote_config.h`, `device/device.hpp`, `serialization/crypto.h`, `common/threadpool.h`, `common/perf_timer.h`. Crypto primitives (`ge_*`, `sc_*`, `ge_frombytes_vartime`, `hash_to_scalar`, `cn_fast_hash`) come from `crypto/` via `rctOps.h`/`rctTypes.h` and the `extern "C"` block in `rctSigs.h:44-48`. Domain-separation constants (`HASH_KEY_CLSAG_AGG_0/1`, `HASH_KEY_CLSAG_ROUND`) come from `config::` in `cryptonote_config.h` (used rctSigs.cpp:277-279,302,908-910,932). `H`, `H2[]`, `G`, `INV_EIGHT` generators live in `rctOps.cpp`/`rctTypes.h`. Multiexp backends `straus`/`pippenger` live in `multiexp.cc` (used bulletproofs*.cc:1070,1097).

## 6. Key data structures
- `rctSig` / `rctSigBase` / `rctSigPrunable` (rctTypes.h:~325-613) — the transaction signature object. `type` selects the scheme (enum RCTTypeNull..RCTTypeBulletproofPlus, rctTypes.h:299-307). `outPk[i].mask` holds output Pedersen commitments `C`; `txnFee` is a plaintext scalar; `pseudoOuts` (or `p.pseudoOuts`) hold per-input commitments; `ecdhInfo` holds masked amounts.
- `ctkey {dest, mask}` and `ctkeyM mixRing` — ring of (P, C) pairs; `mask` column is the commitment used in balance/ring math.
- `mgSig {ss, cc, II}` and `clsag {s, c1, D, I}` — ring signatures; `II`/`I` are key images (double-spend tag). Note: in the prunable serialization, `MGs[i].II` and `CLSAGs[i].I` are **not** stored on the wire — "it can be reconstructed" (rctTypes.h:525,579) — so the key image is recomputed in `expand_transaction_2`, not taken from attacker bytes.
- `Bulletproof {V,A,S,T1,T2,taux,mu,L,R,a,b,t}` and `BulletproofPlus {V,A,A1,B,r1,s1,d1,L,R}` — range proofs; `V` are the commitments, derived from `outPk.mask*8` and so not separately hashed (rctSigs.cpp:627-628,649-650).
- Size/consistency invariants: `BULLETPROOF_MAX_OUTPUTS = BULLETPROOF_PLUS_MAX_OUTPUTS = 16` (cryptonote_config.h:206-207); `maxN=64`, `maxM=16` (bulletproofs.cc:71-72). `n_bulletproof_amounts_base` ties `L.size()`, `V.size()` and `max_outputs` together (rctTypes.cpp:258-269).

## 7. Consensus reachability
Directly consensus-reachable. Shortest path: a P2P/RPC transaction blob is parsed into a `transaction` (with embedded `rctSig`) → `Blockchain::expand_transaction_2` (blockchain.cpp:3236) rebuilds `mixRing`/key images → `check_tx_inputs` (blockchain.cpp:3329) and the semantics path call into `tx_verification_utils.cpp` → `rct::verRctSemanticsSimple` (line 411/456) enforces the **balance equation** and **range proofs**, and `rct::verRctNonSemanticsSimple` (line 87) enforces the **ring signatures + key images**. A `false` return there rejects the tx, so it is excluded from a block; a wrong `true` would let an invalid tx be accepted. The semantics functions are exactly the accept/reject decision for supply correctness, so consensus-class severities are not capped by reachability for this component.

## 8. Trust boundaries & untrusted inputs
Attacker-controlled bytes arrive as the serialized `rctSig` and are bounded by the (de)serializers in `rctTypes.h`:
- `serialize_rctsig_base` — outPk masks, ecdhInfo, txnFee, type (rctTypes.h:~330-415).
- `serialize_rctsig_prunable` — bulletproofs/bulletproofs_plus, MGs, CLSAGs, pseudoOuts, with explicit size gates: `nbp > outputs` reject (rctTypes.h:445-446,467-468); `n_bulletproof_(plus_)max_amounts < outputs` reject (rctTypes.h:454,476); CLSAG `s.size() != mixin+1` reject (rctTypes.h:512-513); MG `ss` rectangularity (rctTypes.h:555-563); `pseudoOuts.size() != inputs` reject (rctTypes.h:592-593); top-level `inputs/outputs/mixin >= 0xffffffff` reject (rctTypes.h:429-434).
- The verifiers re-check structure and scalar ranges defensively: scalar reduction `is_reduced(...)` (bulletproofs.cc:833-837; bulletproofs_plus.cc:825-827), `sc_check` on CLSAG/MLSAG scalars (rctSigs.cpp:479,482,885-886), non-identity key images (rctSigs.cpp:489,887,898), point decode via `ge_frombytes_vartime` wrapped in try/catch (rctSigs.cpp:140-148,872,985, rctOps.cpp:438-439). `mixRing` and key images are **reconstructed** server-side in `expand_transaction_2`, not trusted from the wire (rctTypes.h:525,579).

## 9. Per-bug-class risk

### inflation — sev: high, like: rare, conf: med
- `attacker_input:` serialized range proof + output commitments + txnFee in the `rctSig` blob, parsed in `serialize_rctsig_prunable`/`serialize_rctsig_base` (rctTypes.h:427,~330) and verified via `verRctSemanticsSimple` (rctSigs.cpp:1344).
- `effect:` if the balance check or a range proof accepted a forged proof, an output commitment could encode value not matching inputs or an out-of-range/overflowed amount, creating XMR from nothing — the supply effect lands at the balance equality `equalKeys(sumPseudoOuts, sumOutpks)` (rctSigs.cpp:1416) and the range proofs (rctSigs.cpp:1434-1451).
- `enforcing_check:` balance: `sumOutpks = sum(outPk.mask) + txnFee*H` compared to `sum(pseudoOuts)` via `equalKeys` returning false ⇒ reject (rctSigs.cpp:1407-1419); range: `verRange` (rctSigs.cpp:567), `bulletproof_VERIFY` final multiexp == identity (bulletproofs.cc:1070-1075), `bulletproof_plus_VERIFY` final multiexp == identity (bulletproofs_plus.cc:1097-1101), each preceded by scalar-range/size checks (bulletproofs.cc:833-885; bulletproofs_plus.cc:825-875; rctTypes.cpp:258-269).
- `boundary_condition:` always-on for accepted tx types; the active range-proof scheme is HF-gated (Bulletproof2 ≥ v10, CLSAG ≥ v13, Bulletproof+ ≥ v15) per blockchain.cpp:3121-3202 and `HF_VERSION_*` (cryptonote_config.h:184,193,195). Severity is `high` not `crit` because no missing check was identified from source; this is the impact counterfactual if one of these enforcing checks were absent.

### double_spend — sev: med, like: rare, conf: med
- `attacker_input:` the CLSAG/MLSAG ring signature bytes (`s`, `c1`, `D` / `ss`, `cc`) in `serialize_rctsig_prunable` (rctTypes.h:496-586); the key image is recomputed, not supplied.
- `effect:` a forged ring signature that verifies for a different/colliding key image would let the same output be spent twice — gated at `verRctCLSAGSimple`/`verRctMGSimple` (rctSigs.cpp:875,844) and the ring closure `sc_isnonzero(c_new) == 0` (rctSigs.cpp:983) / `MLSAG_Ver` final `sc_sub` (rctSigs.cpp:522-523).
- `enforcing_check:` ring-sig verification returns false on mismatch (rctSigs.cpp:983,522-523), non-identity key image rejected (`sig.I == identity` ⇒ false, rctSigs.cpp:887; MLSAG `rv.II[i] == identity` ⇒ false, rctSigs.cpp:489). The **actual** double-spend dedup (same key image seen before) is enforced outside this component in `cryptonote_core` (`have_tx_keyimg_as_spent`, blockchain.cpp:3488; tx_pool.cpp:1414) — ringct only guarantees the image is the deterministic one for the spent key.
- `boundary_condition:` CLSAG gated ≥ HF v13 (HF_VERSION_CLSAG, cryptonote_config.h:193; blockchain.cpp:3143-3152); MLSAG for older simple types. `med` because the spent-set check that finalizes no-double-spend lives in another component.

### chain_split — sev: med, like: rare, conf: med
- `attacker_input:` any rctSig field whose verification could be evaluated non-deterministically across nodes (e.g. a proof on/near a structural boundary), parsed in rctTypes.h:427.
- `effect:` if two node versions disagreed on accept/reject for the same tx, the chain could split — decided at the same verify entry points (rctSigs.cpp:1344,1484).
- `enforcing_check:` verification is deterministic given the same inputs: fixed size gates (`proof.L.size()==6+pd.logM`, bulletproofs.cc:863,912; bulletproofs_plus.cc:850,917), fixed scalar reduction (bulletproofs.cc:833-837), `max_length < 32` (bulletproofs.cc:885), and the `is_rct_*` type switch (rctTypes.cpp:195-256). Randomized verifier weights (`skGen`, bulletproofs.cc:915-916) only affect the batched aggregate, not the boolean outcome.
- `boundary_condition:` the per-HF type allow/deny table in blockchain.cpp:3121-3202 ties which `rv.type` is valid to the network's HF version; mismatch there (not in ringct) is the more likely split source. `med`: no source-visible nondeterminism found inside ringct.

### consensus_dos — sev: med, like: poss, conf: med
- `attacker_input:` a malformed or maximally-large rctSig (oversized vectors, degenerate proofs) submitted via tx relay, parsed in serialize_rctsig_prunable (rctTypes.h:427).
- `effect:` excessive CPU during verification or a crash could wedge/slow validation — the work happens in `bulletproof_VERIFY`/`bulletproof_plus_VERIFY` multiexp loops (bulletproofs.cc:997-1057; bulletproofs_plus.cc:962-1080) and the threadpool fan-out in `verRctSemanticsSimple`/`verRctNonSemanticsSimple` (rctSigs.cpp:1299-1304,1511-1518).
- `enforcing_check:` size bounds reject oversized inputs early — `nbp > outputs` (rctTypes.h:445,467), `max_length < 32` (bulletproofs.cc:885; bulletproofs_plus.cc:875), `V_size`/`L_size` consistency (rctTypes.cpp:258-269), and all decode paths are wrapped in try/catch returning false (rctSigs.cpp:140-148,568-599,845-872,1296-1339,1464-1474; bulletproofs.cc:138-148). Per-tx weight/size limits are additionally enforced upstream in cryptonote_core.
- `boundary_condition:` `n/a` (applies to all accepted types); throttling/weight caps live in cryptonote_core, not here. `med`/`poss` because verification cost scales with attacker-chosen ring/output counts but is bounded by the size gates above.

### theft_keycompromise — sev: low, like: rare, conf: med
- `attacker_input:` not a verification-path input; relevant to the prover/decoder side `genRct*`/`decodeRct*` (rctSigs.cpp:1049,1554) which run on the owner's secrets via `hw::device`.
- `effect:` a flaw in commitment-mask derivation or ecdh handling could leak/weaken a spend key — `genCommitmentMask` (rctOps.cpp:692), `ecdhEncode`/`ecdhDecode` (delegated to device, rctSigs.cpp:1079,1561).
- `enforcing_check:` secret material is wiped (`memwipe`, rctSigs.cpp:363,734,792,397), and `decodeRct` rejects mismatched commitments (`equalKeys(C, Ctmp)==false` ⇒ throw, rctSigs.cpp:1573-1575,1607-1609). `boundary_condition:` n/a (owner-local, not attacker-reachable over consensus). `low` because no remote attacker byte path to key material exists in this component.

### privacy_leak — sev: low, like: rare, conf: low
- `attacker_input:` published rctSig fields (commitments, key images, ring members) visible to any observer, serialized at rctTypes.h:427,~330.
- `effect:` deanonymization would come from linking key images or ring members, not from a check in this file; ringct exposes the key image as a deterministic function of the spent key by design (`MLSAG_Ver`/CLSAG, rctSigs.cpp:462,875).
- `enforcing_check:` `none found` here — privacy (ring construction, decoy selection) is enforced in wallet/tx-builder components, not in ringct verification. `boundary_condition:` n/a. `low`: ringct's role is correctness, not decoy policy.

### rpc_wallet_rce_dos — sev: low, like: rare, conf: low
- `attacker_input:` rctSig bytes reach ringct only after cryptonote parsing; ringct itself opens no socket/RPC (no handlers in CMakeLists.txt:30-71).
- `effect:` a memory-safety fault in a verify path could be a DoS/RCE vector — the C-level point/scalar ops in rctOps.cpp/rctCryptoOps.c operate on fixed 32-byte `key` buffers.
- `enforcing_check:` fixed-size `key`/`key64` types and try/catch wrappers (rctSigs.cpp:140-148,1296-1339,1464-1474,1531-1541) contain decode faults; size gates (rctTypes.h:429-434) bound allocations. `boundary_condition:` n/a. `low`: no parser/allocator in this component takes raw length-prefixed attacker bytes directly (that is the serialization/epee layer).

## 10. Open questions / unverified
- Cryptographic soundness of Bulletproofs/Bulletproofs+/CLSAG (that a verifying-but-false proof is infeasible) is **out of scope for this source map** and depends on the underlying group-math libraries in `crypto/` and `multiexp.cc`; not provable from ringct source alone.
- Whether every reachable `rv.type` value is rejected at the correct HF height is enforced in `cryptonote_core/blockchain.cpp:3121-3202`, not here — needs the blockchain.cpp page to confirm no gap leaves a deprecated type accepted.
- The interaction between batched `verRctSemanticsSimple(rvv)` (rctSigs.cpp:1344) and the per-tx weight accounting (`get_pruned_transaction_weight`, referenced rctTypes.h:425) is cross-component; unverified here.
- `verRct(rv, false)` (full type) reconstructs the MG matrix from `mixRing`/`outPk`; whether legacy RCTTypeFull is still acceptable at the current HF is a cryptonote_core question.
- Confirm that `decodeRct*` mismatch-throws cannot be reached on the consensus verification path (they appear wallet-only) — cross-walk with wallet component.

## 11. Provenance
- Model: Claude Opus 4.8 (1M context). Single blind authoring pass over the isolated source at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
- Files read in full or part: `src/ringct/` — CMakeLists.txt, rctSigs.cpp, rctSigs.h, rctTypes.h, rctTypes.cpp, rctOps.cpp (commitment/point ops), bulletproofs.cc (verify), bulletproofs_plus.cc (verify); plus grep-level confirmation of inbound callers in `src/cryptonote_core/tx_verification_utils.cpp`, `src/cryptonote_core/blockchain.cpp`, `src/cryptonote_basic/cryptonote_format_utils.cpp`, and HF constants in `src/cryptonote_config.h` (for inbound/reachability/boundary citations only).
- Inbound/reachability citations into `cryptonote_core` were gathered via a read-only source-only sub-search; no out-of-tree or audit material was consulted.
- Attestation: I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims derive from source code and in-tree comments only.
