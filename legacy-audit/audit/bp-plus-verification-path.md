# bp-plus-verification-path.md - Lens A trace (the spearpoint)

Pinned commit `101e6071…`. Anchored on `file::symbol`; **line ranges are a convenience
accelerator valid while the pin holds** - on a pin bump, re-confirm via symbol. Each
sub-block carries `Lstart-Lend` so a future cycle Reads exactly that slice (no re-grep).

Trace status: **structural inventory done (Sonnet, Cycle 1); algebraic step-mapping + the
H1/H2 judgments are Opus TODO (next cycle).**

## Entry chain (to confirm by tracing next cycle)
tx -> `tx_verification_utils.cpp::ver_mixed_rct_semantics` -> `rctSigs.cpp::verRctSemanticsSimple`
(:1344 batch / :1477 single) -> `verBulletproofPlus` (:163/:170) ->
`bulletproofs_plus.cc::bulletproof_plus_VERIFY` core (:799).

## bulletproofs_plus.cc::bulletproof_plus_VERIFY (core batch overload) - anchors

Constants: `maxN=64`, `maxM=BULLETPROOF_PLUS_MAX_OUTPUTS=16` (cryptonote_config.h:207); `N=64,logN=6` set at :803-804.

| Sub-block | Lines | What | Notes for Opus review |
|---|---|---|---|
| Scalar canonicality | 825-827 | `is_reduced(r1/s1/d1)` (`sc_check`) | only r1/s1/d1 checked here; **points NOT yet** |
| Structural size guards | 829-831 | `V.size()>=1`, `L.size()==R.size()`, `L.size()>0` | before any hashing |
| **Transcript hashing begins** | 840-866 | V,A,L[j],R[j],A1,B fed as **raw bytes**; zero-challenge guards (y,z,e, per-round) | **H1: raw bytes hashed before point decode** |
| logM derivation | 849 | loop `M<=maxM && M<V.size()` | **H4: maxM=16 silent cap** |
| Expected-size guard | 850 | `L.size()==6+logM` | ties round count to V count |
| Global size guard | 875 | `max_length<32` | after all hashing |
| Batch weight gen | 921-926 | `weight=skGen()` nonzero | **H3: batch random weighting** |
| **Point decoding** | 931-939 | `scalarmult8(V/L/R/A1/B/A)` -> `ge_frombytes_vartime`; cofactor x8 (torsion clear); **throws** on bad point | **H1: decode/cofactor AFTER transcript** |

Delegators: `vector<BulletproofPlus>` :1106 and single `BulletproofPlus` :1115 both build a
`vector<const*>` and tail-call the core -> **single verification IS batch-of-one (H3).**

## Open Opus judgments (next cycle, in priority order)
1. **H1:** does feeding raw point bytes into the FS transcript before `scalarmult8` cofactor-clearing
   admit a torsion/non-canonical encoding that verifies for an out-of-range amount? Map each algebraic
   check to the decoded vs hashed form.
2. **H2:** is `proof.V` here byte-identical to the commitments summed in `verRctSemanticsSimple`
   balance block (rctSigs.cpp:1415-1418)? Trace the vector from tx outputs to both consumers.
3. Confirm entry chain line anchors (above) by reading `verRctSemanticsSimple` :1344/:1477.
