# R8 - Range/Proof Count Binding Retest

- Timestamp: 2026-06-15T23:41:04Z
- Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Result: `confirm`

## Prior Claim

Prior claims A1, A3, A14, A15, and A55 say Bulletproof/Bulletproof+ range verification cannot be made to prove a different commitment set than the one used by the RingCT balance equation, and that proof-count, padding, and batch aggregation do not leave an output commitment outside the verified range-proof set.

The replay target is whether a malformed Bulletproof/Bulletproof+ transaction can pass consensus with proof capacity, proof count, padding, or batch aggregation disagreeing with `rv.outPk`, especially at the boundary between serialized prunable proof data, reconstructed `V`, `verRctSemanticsSimple`, and the real batch verifier.

## Blind-Phase Match

GPT-5.5 independently found the same angle as blind H1, "Batched Bulletproof/Bulletproof+ Amount Count Mismatch". The blind verdict killed it because serialized proof objects do not supply consensus `V`, expansion reconstructs `V` from `outPk`, canonical layout permits one proof object for Bulletproof/Bulletproof+ transaction types, semantic verification requires exact output/proof amount equality, and the proof verifier binds every reconstructed commitment.

The prior work is broader because it also covers BP+ transcript soundness, padding tightness, and a faithful binary confirmation that the real BP+ batch verifier rejects a batch containing one corrupted proof.

## Source Anchors

- `src/ringct/rctTypes.h:265-279` and `src/ringct/rctTypes.h:410-470`: Bulletproof+ serialization comments out `FIELD(V)`, and prunable serialization only accepts proof capacity that can cover `outputs`; the same prunable capacity rule exists for legacy Bulletproof objects.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:121-198`: `expand_transaction_1` rejects `outPk`/`vout` count mismatch, requires exactly one Bulletproof/Bulletproof+ object, checks max proof capacity, then reconstructs `proof.V[i] = scalarmultKey(rv.outPk[i].mask, INV_EIGHT)` for every output.
- `src/cryptonote_core/tx_verification_utils.cpp:229-247`: canonical Bulletproof and Bulletproof+ layout requires exactly one proof and rejects `V.size() == 0` or `V.size() > 16`.
- `src/cryptonote_config.h:206-207`: both `BULLETPROOF_MAX_OUTPUTS` and `BULLETPROOF_PLUS_MAX_OUTPUTS` are 16.
- `src/ringct/rctTypes.cpp:258-268`: `n_bulletproof_amounts_base` enforces `L.size() == R.size()`, `V.size() <= 1 << (L.size() - 6)`, `2 * V.size() > 1 << (L.size() - 6)`, and nonempty `V`, so `L/R` size cannot claim a looser padded shape for a given `V`.
- `src/cryptonote_core/tx_verification_utils.cpp:249-303` and `src/cryptonote_core/tx_verification_utils.cpp:394-464`: non-input consensus batches RingCT semantic verification only after semantic checks, output gates, and canonical proof-layout checks.
- `src/ringct/rctSigs.cpp:1344-1462`: `verRctSemanticsSimple` requires `rv.outPk.size() == n_bulletproof_plus_amounts(rv.p.bulletproofs_plus)` or `rv.outPk.size() == n_bulletproof_amounts(rv.p.bulletproofs)`, requires matching `ecdhInfo`, checks `sumPseudoOuts == sum(outPk.mask) + fee*H`, and then calls the selected range-proof batch verifier.
- `src/ringct/bulletproofs_plus.cc:840-865`: BP+ verification hashes the reconstructed `proof.V` vector into the transcript before deriving challenges.
- `src/ringct/bulletproofs_plus.cc:915-985`: BP+ batch verification draws a fresh nonzero per-proof weight, cofactor-clears `proof.V`, `L`, `R`, `A1`, `B`, and `A`, and adds every `proof8_V[j]` to the weighted multiexponent equation.
- `src/ringct/bulletproofs_plus.cc:1070-1097`: the weighted batch is accepted only if the final multiexponent equals identity.
- `experiments/trackB/B2-RESULTS.md`: faithful binary Track B run reports real-verifier BP+ batch behavior: a batch of four valid BP+ proofs accepted and the same batch with one corrupted proof rejected.

## Reachability Status

Reachable for v2 RingCT transactions in ordinary block validation, but no accepted malformed count or padding path was found.

At the HF16 tip, R7 already confirms new non-coinbase RingCT transactions are BulletproofPlus only. Historical Bulletproof-family verifier code remains consensus-relevant for old blocks and fixed historical exceptions, so R8 also rechecked the shared Bulletproof/Bulletproof+ count-binding logic rather than relying only on the HF16 whitelist.

## Kill Criterion Tested

Kill the candidate if source shows:

- serialized proof data cannot provide an independent `V` commitment list;
- expansion reconstructs `V` from every `rv.outPk[i].mask`;
- canonical layout and proof-count helpers require exact, nonempty, capped proof/output counts;
- the RingCT balance equation sums the same `rv.outPk` commitments whose reconstructed `V` points are range-verified;
- batch verification includes every reconstructed `V` and fails closed for corrupted proofs.

Upgrade to candidate bug only if an accepted transaction can leave any output commitment unrange-proved, can range-prove a different commitment than the one summed by balance, or can use batch aggregation to hide a bad proof.

## Reasoning

1. The wire format does not provide consensus `V` for Bulletproof+. `BulletproofPlus::serialize` deliberately omits `FIELD(V)`. Prunable serialization checks only that the number and max capacity of proof objects can cover the transaction outputs. That capacity gate alone would not be enough, so the replay followed the later expansion and semantic gates.
2. Expansion is the binding step. For v2 non-coinbase transactions, `expand_transaction_1` first requires `rv.outPk.size() == tx.vout.size()`, then for Bulletproof+ and Bulletproof it requires exactly one proof object, checks its max capacity, resizes `proof.V` to the output count, and fills each entry from the corresponding `rv.outPk[i].mask`.
3. Canonical semantic dispatch narrows the shape before batching. `ver_mixed_rct_semantics` accepts Bulletproof/Bulletproof+ batching only after the canonical layout check, and that check rejects zero outputs, more than 16 outputs, or any vector of proofs whose size is not exactly one.
4. The proof-count helper is exact, not only a capacity calculation. `n_bulletproof_amounts_base` returns `V.size()` only after checking the `L/R` dimensions match the exact next power-of-two bucket for the supplied `V.size()`. A claimed padded bucket that is too small or too loose returns zero and makes the later count equality fail.
5. `verRctSemanticsSimple` then compares `rv.outPk.size()` against the exact proof amount total derived from `proof.V.size()`. The same function builds `masks` from every `rv.outPk[i].mask`, checks `sumPseudoOuts == sumOutpks + fee*H`, and only then collects the selected proof objects for batch range verification. There is no branch where balance uses an output not represented in the proof-count total.
6. BP+ verification binds and verifies the reconstructed commitments. The transcript hashes `proof.V`; the verifier derives dimensions from `proof.V.size()`, cofactor-clears every `proof.V[j]`, applies a fresh nonzero per-proof batch weight, and adds each reconstructed commitment to the final multiexponent. The batch returns false unless the aggregate identity check passes.
7. The A55/Track B real-verifier run supports the fail-closed batch behavior for the compiled pin: valid BP+ batch accepted, one-corrupted-proof batch rejected. This is not needed to establish count binding, but it confirms that the implementation path used by consensus does not exhibit an obvious batch aggregation accept-on-corruption divergence.

## Result

`confirm`: the prior clean-negative result is confirmed. Bulletproof/Bulletproof+ proof counts, padding, and batch aggregation cannot disagree with the output commitments used by RingCT balance on an accepted consensus path. `V` is reconstructed from `outPk`, exact proof-count equality is enforced before batching, canonical layout caps the single proof at 16 outputs, and the BP+ batch verifier binds every reconstructed commitment and fails closed on corrupted proof material.

No credible consensus inflation or de-facto double-spend candidate appeared.

## Follow-Up

No candidate-bug follow-up. Keep this as regression-sensitive coverage for future range-proof or serialization changes: any new proof family must preserve the same three bindings, namely no independent serialized commitment list, exact equality between balance-summed outputs and range-proved commitments, and fail-closed batch aggregation.
