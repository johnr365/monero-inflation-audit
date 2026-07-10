# T-HASHTOPOINT — biased/unbiased Hp(O) dispatch (key-image generator selection)

**Verdict: REFUTED / designed-out — Phase-A static.** The biased/unbiased key-image-generator
selection is a **pure function of the output's immutable on-chain target type**; the NODE fixes
`I = Hp(O)` per that type when building the leaf, the membership proof binds the spent `I~` to that
committed `I`, and the **consensus verifier never recomputes `Hp(O)`**. The prover has no freedom to
produce a second key image for the same output. (Same chain as Target #1 = CLOSED.)

Pins: FORK `8ed2f78`.

---

## Risk hypothesis (from the plan)

If the biased/unbiased selection could diverge between the key image the prover computes and the `I`
committed in the leaf, the same output yields two key images → double-spend. Kill criterion: show the
leaf-build hash variant is a pure function of the on-chain target type and matches the legacy
`generate_key_image` hash for legacy outputs (biased).

## The selector is a pure function of the immutable target type

`use_biased_hash_to_point(OutputPair)` (`fcmp_pp_types.cpp:365-376`) is a `std::visit` over the
output-pair variant:
```
CarrotOutputPairV1 -> false   (unbiased)
LegacyOutputPair   -> true    (biased)
```
The variant is determined by the output's on-chain target type (`txout_to_carrot_v1` vs legacy),
which is immutable once the output exists. No field the spender controls at spend time feeds this.

## The node fixes I per type; the verifier never recomputes it

- **Node, leaf build:** `curve_trees.cpp:136-144`:
  `derive_key_image_generator(output_pubkey, use_biased_hash_to_point(output_pair), I)` — the node
  computes the key-image generator `I` for the output using the variant chosen by the immutable type,
  and commits it into the curve-tree leaf.
- **Verifier:** the consensus verify path (`tx_verification_utils.cpp`) contains **no** call to
  `derive_key_image_generator` / `unbiased_hash_to_ec` / `hash_to_ec`. It does not recompute `Hp(O)`;
  it relies on the membership proof binding the spent `I~` to the leaf-committed `I` (and the SAL/
  shared-i_blind binding, T-OXIDE-SOUND strand b). So there is exactly one `I` per output, fixed by
  the node, and the spend must prove against it.
- **Prover:** `prove.cpp:56-88,170-172` uses the same `use_biased_hash_to_point` flag; a prover that
  picks the wrong variant computes an `I` that won't match the leaf-committed `I` → membership/SAL
  fails. No second valid key image exists.

## Legacy compatibility (no cross-scheme split)

Legacy outputs select **biased** (`true`), matching the legacy `generate_key_image` /
`biased_derive_key_image_generator` (`crypto.cpp:660-665`) hash — so a legacy output's FCMP++ key
image equals its pre-FCMP key image. One output ⇒ one key image across both schemes ⇒ the unified
`spent_keys` table dedups correctly (this is the Target #1 CLOSED binding chain:
`cross-scheme-spent-set.md`).

## Conclusion

The key-image generator is a deterministic function of the immutable output type, fixed node-side and
committed in the leaf; the verifier never recomputes it and the prover cannot diverge without failing
the proof. No output yields two key images. T-HASHTOPOINT killed (designed-out).

## Residual

RESIDUAL-VERIFY (low): any *future* output target variant must be added to the
`use_biased_hash_to_point` visitor with the correct branch — a new variant defaulting to the wrong
hash would be a (future) double-spend risk. Currently exhaustive over the two variants
(`CarrotOutputPairV1`, `LegacyOutputPair`); `std::visit` over the variant is compile-time exhaustive,
so a new type cannot silently default. No current gap.

## Anchors

- `src/fcmp_pp/fcmp_pp_types.cpp:365-376` (`use_biased_hash_to_point`, pure-by-type selector).
- `src/fcmp_pp/curve_trees.cpp:136-144` (node fixes `I` into the leaf).
- `src/crypto/crypto.cpp:655-665` (`derive_key_image_generator` biased/unbiased dispatch).
- `src/fcmp_pp/prove.cpp:56-88,170-172` (prover uses the same flag).
- consensus verifier (`src/cryptonote_core/tx_verification_utils.cpp`): no `Hp(O)` recompute.
- Cross-ref: `cross-scheme-spent-set.md` (Target #1 CLOSED), T-DS (KI subgroup gate).
