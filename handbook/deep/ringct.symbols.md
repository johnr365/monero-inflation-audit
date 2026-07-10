# ringct — deep symbol annex (cross-check pass)

Component: `src/ringct/`. Pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
This is a SECOND, cross-checking pass over the breadth page `out/components/ringct.md`. It is a
coverage map from source only — NOT a proof of cryptographic correctness. Paths below are relative
to `src/ringct/` unless prefixed with `src/`. All citations are independently re-traced from source.

Attestation: derived from source + in-tree comments ONLY. Did NOT read any research artifact
(FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research
papers, *.tmp.md, gpt-* files).

---

## 1. Call-chain table — caller → callee, down to the accept/reject boolean

The accept/reject boolean returned to `cryptonote_core` is the `bool` from `verRctSemanticsSimple`,
`verRctNonSemanticsSimple`, or `verRct`. Within `ringct`, those decompose as below. (The `→ false`
column names the source-of-`false` line that constitutes a *reject*.)

| # | caller (file:line) | callee | what it decides | reject line(s) |
|---|---|---|---|---|
| 1 | `src/cryptonote_core/tx_verification_utils.cpp` (per breadth page ~411/456) | `rct::verRctSemanticsSimple(const rctSig&)` rctSigs.cpp:1477 | wraps single rv into a 1-vector | delegates to #2 |
| 2 | rctSigs.cpp:1479 | `rct::verRctSemanticsSimple(const std::vector<const rctSig*>&)` rctSigs.cpp:1344 | **balance eq + range proofs (semantics)** | 1358,1360,1367,1369,1372-1388,1418,1440,1447,1456,1467,1472 |
| 3 | rctSigs.cpp:1438 → 1445 (via wrappers) | `rct::verBulletproofPlus` rctSigs.cpp:170 / `rct::verBulletproof` rctSigs.cpp:144 | try/catch wrapper around batch BP verify | catch ⇒ false (167/147) |
| 4 | rctSigs.cpp:172 | `rct::bulletproof_plus_VERIFY(vector<const BulletproofPlus*>)` bulletproofs_plus.cc:799 | **BP+ batch range-proof check** | 825-866,875,917,1021,1097-1101 |
| 5 | rctSigs.cpp:146 | `rct::bulletproof_VERIFY(vector<const Bulletproof*>)` bulletproofs.cc:810 | **BP batch range-proof check** | 833-885,912,941,1011-1012,1070-1075 |
| 6 | rctSigs.cpp:1434 (legacy/simple) | `rct::verRange` rctSigs.cpp:567 | Borromean range proof (RCTTypeSimple) | 581,583,592,594,599 |
| 7 | rctSigs.cpp:594 | `rct::verifyBorromean` rctSigs.cpp:210 | Borromean ring check | (returns bool; reject inside) |
| 8 | rctSigs.cpp:1416 | `rct::equalKeys(sumPseudoOuts, sumOutpks)` rctOps.cpp:552 | **balance equality** ⇒ reject if unequal | 1416-1419 |
| 9 | rctSigs.cpp:1407,1410,1412 | `rct::addKeys(const keyV&)` rctOps.cpp:454 / `addKeys(key&,key&,key&)` rctOps.cpp:436 | sum outPk masks, add fee·H, sum pseudoOuts | n/a (no reject; feeds #8) |
| 10 | `src/cryptonote_core/tx_verification_utils.cpp:87` (per breadth page) | `rct::verRctNonSemanticsSimple(const rctSig&)` rctSigs.cpp:1484 | **per-input ring sigs + key images** | 1489,1495,1497,1519,1523-1526,1535,1539 |
| 11 | rctSigs.cpp:1514 | `rct::verRctCLSAGSimple(message, CLSAGs[i], mixRing[i], pseudoOuts[i])` rctSigs.cpp:875 | CLSAG ring-sig verify (current) | 882-887,891,898,961,977,**983** |
| 12 | rctSigs.cpp:1516 | `rct::verRctMGSimple(message, MGs[i], mixRing[i], pseudoOuts[i])` rctSigs.cpp:844 | MLSAG simple ring-sig verify | 851,856,864 → #13 |
| 13 | rctSigs.cpp:870 | `rct::MLSAG_Ver(message, M, mg, rows=1)` rctSigs.cpp:462 | MLSAG core loop | 464-482,489,518,**522-523** |
| 14 | rctSigs.cpp:1507,1319 | `rct::get_pre_mlsag_hash(rv, hwdev)` rctSigs.cpp:602 | binds message to sig-base + proofs | throws if mixRing empty (611) ⇒ caught ⇒ false |
| 15 | `src/cryptonote_core/tx_verification_utils.cpp` (per breadth page ~156/418) | `rct::verRct(const rctSig&, bool semantics)` rctSigs.cpp:1281 | legacy RCTTypeFull semantics / MG | 1283-1288,1304-1313,1322-1325,1333,1338 |
| 16 | rctSigs.cpp:1319 | `rct::verRctMG` (full) → `MLSAG_Ver` rctSigs.cpp:462 | full-type MG check | as #13 |

Terminal accept: each entry function returns `true` only after every sub-check passed
(rctSigs.cpp:1462, 1529, 1328). That boolean is the supply/double-spend accept/reject decision
returned to `cryptonote_core`; a `false` excludes the tx, a (wrongly) `true` would admit it.

Note on key images: `MGs[i].II` / `CLSAGs[i].I` are NOT trusted from the wire — they are reconstructed
in `Blockchain::expand_transaction_2` before #10 runs (breadth page §6; rctTypes.h comments). The
ring members `mixRing[i]` are likewise reconstructed server-side. `verRctNonSemanticsSimple` consumes
the reconstructed `rv.mixRing` / `pseudoOuts` (rctSigs.cpp:1495-1516), confirmed by code.

---

## 2. Per-symbol risk rows (property enforced/assumed — in my own words)

| symbol (file:line) | property it ENFORCES or ASSUMES (my words) |
|---|---|
| `verRctSemanticsSimple` (vector) rctSigs.cpp:1344 | ENFORCES the supply/no-inflation invariant for "simple" tx types: every output commitment is matched by a per-input pseudo-output commitment plus the plaintext fee, AND every output amount is range-proven. It first re-checks structural consistency (outPk count == #bulletproof amounts / #rangeSigs / #ecdhInfo; pseudoOut/MG/CLSAG vector arities; emptiness rules) before the math, so malformed shapes reject early (1358-1391). The balance check (1404-1419) is its inflation gate; range proofs (1421-1460) are its over/underflow gate. ASSUMES the BP/BP+/Borromean verifiers are sound and that mixRing/pseudoOuts were correctly reconstructed upstream. |
| `verRctNonSemanticsSimple` rctSigs.cpp:1484 | ENFORCES that each input is authorized by a valid ring signature over the *reconstructed* ring `mixRing[i]` and commitment offset `pseudoOuts[i]`, and that the per-input key image is well-formed. It checks `pseudoOuts.size()==mixRing.size()` (1495-1497) and fans out one CLSAG-or-MG verify per input (1511-1518); ANY input failing ⇒ false (1523-1526). It does NOT itself dedup key images across the chain — it only guarantees each image is the deterministic one for the spent key; cross-tx double-spend rejection lives in cryptonote_core. |
| `bulletproof_plus_VERIFY` bulletproofs_plus.cc:799 | ENFORCES that each output amount committed in `V` lies in [0, 2^64) (no negative/overflow amount that would forge value), via the BP+ aggregate range proof. Pre-checks: scalars `r1,s1,d1` reduced (825-827); `V` non-empty, `L.size()==R.size()>0` (829-831); `L.size()==6+logM` ties proof length to aggregation count (850,917); `max_length<32` bounds work (875); all Fiat-Shamir challenges non-zero (843,845,861,866). Final gate: the single weighted multiexp over the batch must equal identity (1097-1101) else reject. `V` are pre-multiplied by 8 (931) to force the prime-order subgroup. ASSUMES BP+ soundness and that `V` equals `outPk.mask*8` (the V-not-hashed coupling enforced by get_pre_mlsag_hash, see below). |
| `bulletproof_VERIFY` bulletproofs.cc:810 | ENFORCES the same [0,2^64) range invariant for the older Bulletproof scheme. Pre-checks: `taux,mu,a,b,t` reduced (833-837); `V>=1`, `L==R>0` (839-841); `L.size()==6+logM` (863,912); `max_length<32` (885); challenges non-zero (852-858,875); zpow/twoN index bounds (941,1011-1012). Final gate: batch multiexp == identity (1070-1075). `V`,`L`,`R`,`T1`,`T2`,`S`,`A` pre-multiplied by 8 (919-929). ASSUMES BP soundness; the V-binding to outPk.mask is enforced in get_pre_mlsag_hash. |
| `verRctCLSAGSimple` rctSigs.cpp:875 | ENFORCES that the signer knows a secret key for one ring member whose commitment, offset by `C_offset` (= pseudoOut), opens to zero — i.e. authorizes the spend and binds it to the amount commitment — and that the key image `I` is the deterministic linkable tag. Pre-checks: ring non-empty and `s.size()==ring size` (882-883); every `s[i]` and `c1` reduced via `sc_check` (884-886); `I != identity` (887) and aux `D*8 != identity` (898); each ring `mask` point decodes (961). The loop recomputes the challenge chain; ACCEPT iff `c_new = c - c1` is zero (982-983). ASSUMES domain-separation constants `HASH_KEY_CLSAG_*` (908-932) match the prover and that `C_offset`/`mixRing` were reconstructed correctly. |
| `verRctMGSimple` rctSigs.cpp:844 | ENFORCES the same input-authorization for the legacy MLSAG "simple" scheme: builds a 2-row matrix per ring member [dest, (commitment − C)] (861-868) and delegates to `MLSAG_Ver` with `dsRows=1`. The commitment column being `mask − C` makes the signature prove the offset opens to zero. Decode failure of `C` or any `mask` ⇒ false (856,864). |
| `MLSAG_Ver` rctSigs.cpp:462 | ENFORCES the core MLSAG ring equation: recompute the challenge chain around the ring and ACCEPT iff `cc` (the stored seed) equals the recomputed closure (`sc_sub(c, c_old, rv.cc)` is zero, 522-523). Structural pre-checks: `cols>=2` (464), `rows>=1` (466), every column same #rows (467-469), `II.size()==dsRows` (470), `ss` rectangular `cols×rows` (471-474), `dsRows<=rows` (475). Scalar checks: every `ss[i][j]` and `cc` reduced (`sc_check`, 477-482). Key-image well-formedness: each `II[i] != identity` (489). Intermediate challenge non-zero each round (518). This is the no-forgery / linkability gate for MG inputs. |
| `equalKeys` (balance) rctOps.cpp:552 | ENFORCES the no-inflation balance equality byte-for-byte: at rctSigs.cpp:1416 it compares `sumPseudoOuts` against `sumOutpks = Σ outPk.mask + txnFee·H`. Returns true only if all 32 bytes match (constant structure, no early-out 554-558). A mismatch ⇒ reject (1417-1418). It compares *encodings*, so it relies on both sides being canonical point encodings (the in-tree comment at rctOps.cpp:550-551 warns it "may say no if one is a non-reduced scalar" — i.e. it is a byte equality, not a curve-equality). Both sides are produced by `addKeys` of decoded/re-encoded points, so canonical. |
| `addKeys(const keyV&)` rctOps.cpp:454 / `addKeys(key&,key&,key&)` rctOps.cpp:436 | COMPUTES the homomorphic sums feeding the balance check: `sumOutpks` (Σ output masks, rctSigs.cpp:1407), `+ txnFee·H` (1409-1410), and `sumPseudoOuts` (Σ pseudoOuts, 1412). Correctness of the inflation gate depends on these being the real elliptic-curve point addition; they decode each input point and re-encode the sum. No reject of its own. |
| `genC` rctOps.cpp:300 | Pedersen commitment constructor `C = a·G + amount·H` (via `addKeys2`). PROVER-side (not on the verify accept path); relevant only to how commitments are formed. The amount·H term is what the balance equality cancels across inputs/outputs/fee. |
| `verRange` rctSigs.cpp:567 | ENFORCES the legacy Borromean range proof for RCTTypeSimple: reconstructs `ΣCi` and checks it equals the output commitment `C` (592-593), then checks the Borromean signature proves each `Ci` commits to 0 or 2^i (594). Decode failures of `Ci`/`H2[i]` ⇒ false (581,583); any throw ⇒ false (599). This is the over/underflow gate for the pre-Bulletproof type. |
| `verifyBorromean` rctSigs.cpp:210 | ENFORCES the 64-bit Borromean ring signature underlying `verRange` — each bit is a 1-of-2 ring proving the commitment opens to 0 or 2^i. Soundness of "amount in range" reduces to this. |
| `get_pre_mlsag_hash` rctSigs.cpp:602 | BINDS the signature message to the whole sig base (commitments, ecdhInfo, fee, type via `serialize_rctsig_base`, 615) AND the proof transcript (BP/BP+/range fields, 622-677), so a ring signature cannot be replayed against altered amounts/proofs. CRITICAL coupling: the range-proof `V` commitments are deliberately NOT hashed here ("V are not hashed as they're expanded from outPk.mask", 627-628,649-650) — the V↔outPk.mask binding is therefore enforced by `outPk.mask` being inside `serialize_rctsig_base` and by the range verifier consuming `V = outPk.mask*8`. Throws (caught upstream ⇒ false) if mixRing empty (611) or serialization fails (615). |
| `n_bulletproof_amounts_base` rctTypes.cpp:258 | ENFORCES proof-shape sanity that ties `L.size()` (and thus the aggregation count `2^(L-6)`) to the number of committed amounts `V.size()`: `L>=6`, `L==R`, `L<=6+4` (max 16 outputs), and `V.size()` must satisfy `2^(L-7) < V.size() <= 2^(L-6)` (264-266) so the declared proof size can't be inflated relative to outputs. Returns 0 (treated as failure by callers comparing to `outPk.size()`) on any violation. Backs the `outPk.size()==n_bulletproof_amounts(_plus)` checks in verRctSemanticsSimple (1367,1369). |
| `verRct` rctSigs.cpp:1281 | Legacy full-RCT entry: ENFORCES (semantics branch) range proofs over all outputs (1298-1314) and (non-semantics branch) a single MG over the reconstructed mixRing with the fee folded in via `scalarmultH(txnFee)` (1316-1326). Requires exactly one MG (1288). The MG itself proves both authorization and balance for the full type. Whether this type is still HF-acceptable is a cryptonote_core question (see open items). |

---

## 3. Required-symbol presence confirmation

Present with file:line citations: `verRctSemanticsSimple` (rctSigs.cpp:1344/1477),
`verRctNonSemanticsSimple` (rctSigs.cpp:1484), `bulletproof_plus_VERIFY` (bulletproofs_plus.cc:799),
`bulletproof_VERIFY` (bulletproofs.cc:810), `verRctCLSAGSimple` (rctSigs.cpp:875),
`verRctMGSimple` (rctSigs.cpp:844), `MLSAG_Ver` (rctSigs.cpp:462), and the balance equality
`equalKeys(sumPseudoOuts, sumOutpks)` (rctSigs.cpp:1416 / rctOps.cpp:552) with
`sumPseudoOuts`/`sumOutpks` built by `addKeys` (rctSigs.cpp:1407-1412).

---

## 4. Discrepancies vs the breadth page (`out/components/ringct.md`)

No contradictions found. The breadth page and this independent trace agree on all entry symbols,
reject lines, and the reconstruction-not-from-wire property of key images / mixRing. Minor
refinements / notes:

1. **CLSAG aux key-image check.** Breadth §double_spend cites `sig.I == identity ⇒ false`
   (rctSigs.cpp:887). My re-trace confirms that AND an additional gate the breadth page omits:
   `D_8 = scalarmult8(sig.D); D_8 == identity ⇒ false` (rctSigs.cpp:898). Worth noting since both
   the primary and auxiliary key images are checked non-identity.

2. **`verRct` reject ordering.** Breadth §1 cites the header comment at rctSigs.cpp:1276-1277; the
   `verRct` body and its `RCTTypeFull`-only guard are at rctSigs.cpp:1281-1283. Consistent; I add
   the explicit "exactly one MG" structural gate at rctSigs.cpp:1288.

3. **`equalKeys` is a byte comparison, not curve equality.** Breadth §inflation cites the balance
   check at rctSigs.cpp:1416 but does not surface the in-tree caveat (rctOps.cpp:550-551) that
   `equalKeys` is a 32-byte memcmp that "may say no if one is a non-reduced scalar." Not a
   discrepancy — both operands are canonical re-encodings from `addKeys` — but it is the assumption
   the inflation gate rests on, so I flag it explicitly for the audit (encoding-canonicality, not a
   found defect).

4. **`n_bulletproof_amounts_base` bound.** Breadth §6/§8 says it "ties L.size(), V.size() and
   max_outputs together (rctTypes.cpp:258-269)." My read confirms the precise inequality
   `2^(L-7) < V.size() <= 2^(L-6)` (rctTypes.cpp:265-266) — i.e. it both upper- and lower-bounds the
   amount count relative to declared proof size. Consistent, just more specific.

No live inflation/double-spend candidate identified from source in this pass. All enforcing checks
named above are present; cryptographic soundness of BP/BP+/CLSAG/Borromean and the upstream HF
type-gating in `cryptonote_core` remain out of scope for this source map (audit's job).

---

## 5. Provenance
- Model: Claude Opus 4.8 (1M context). Second, cross-checking blind pass over isolated source at
  pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
- Files read: `src/ringct/` rctSigs.cpp (verify entry points, MLSAG_Ver, CLSAG/MG simple, verRange,
  get_pre_mlsag_hash, verBulletproof(+) wrappers, verRct), rctOps.cpp (genC, equalKeys, addKeys,
  scalarmult8), rctTypes.cpp (n_bulletproof_amounts_base, is_rct_* type predicates),
  bulletproofs.cc (bulletproof_VERIFY), bulletproofs_plus.cc (bulletproof_plus_VERIFY).
  Cross-check input: `out/components/ringct.md` (allowed).
- Attestation: did NOT read research artifacts
  (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research
  papers, *.tmp.md, gpt-* files). All claims derive from source code and in-tree comments only.
