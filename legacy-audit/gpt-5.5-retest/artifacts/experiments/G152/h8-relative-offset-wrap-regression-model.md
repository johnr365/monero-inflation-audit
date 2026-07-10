# G152 - H8 Relative-Offset Wrap Regression Model

## Scope

This is a local-only, non-exploit regression model for the H8 hardening edge.
It models only integer offset conversion and exact output-lookup outcomes. It
does not contain transaction bytes, signatures, proof material, wallet data, or
network actions.

Source truth: `gpt-5.5-retest/source/monero-clean` at
`101e607139dd26e1b58006ac1d4b9c86b8c7c418`.

## Source Invariant

`relative_output_offsets_to_absolute()` copies the relative offset vector and
adds each previous cumulative value with unchecked `uint64_t` arithmetic:

```text
abs[0] = rel[0]
abs[i] = (rel[i] + abs[i - 1]) mod 2^64
```

For hard fork 6 and later, `core::check_tx_inputs_ring_members_diff()` rejects
only direct parsed zero deltas after the first member:

```text
rel[i] == 0 for i > 0 -> semantic rejection
```

It does not reject a nonzero delta that wraps the cumulative absolute value
back to an existing earlier absolute offset.

## Regression Cases

Assume the amount bucket contains exact output indexes `{0, 1, 2, 3, 4, 5}`.

| Case | Relative offsets | Absolute offsets after uint64 wrap | Zero-delta semantic check | Exact DB lookup | Distinct outcome |
| --- | --- | --- | --- | --- | --- |
| Direct duplicate | `[5, 0]` | `[5, 5]` | reject | all exist | reject before lookup/proof |
| Wrap duplicate existing | `[5, UINT64_MAX, 1]` | `[5, 4, 5]` | pass | all exist | reaches proof with duplicated real output material |
| Multi-wrap duplicate existing | `[2, UINT64_MAX, UINT64_MAX, 2]` | `[2, 1, 0, 2]` | pass | all exist | reaches proof with duplicated real output material |
| Wrap missing final | `[5, UINT64_MAX, 6]` | `[5, 4, 10]` | pass | missing `10` | reject on short exact output lookup |
| Wrap nonduplicate existing | `[5, UINT64_MAX, 7]` | `[5, 4, 11]` | pass | requires `11` | reject unless every exact output exists |

## Scanner Behavior

The non-prefetch path calls bulk `get_output_key(amount, absolute_offsets,
outputs, true)`. LMDB iterates offsets in order, stops on the first missing
exact `(amount, offset)` when partial results are allowed, and the scanner
rejects any `outputs.size() != absolute_offsets.size()` before proof
verification.

The scan-table prefetch path first deduplicates the global query set for
efficiency, but later reconstructs each input's requested absolute-offset
sequence. Duplicate existing offsets therefore reinsert the same stored
`output_data_t` into that input's per-key-image vector. Missing offsets produce
a short vector; `scan_outputkeys_for_indexes()` either fetches the remaining
exact offsets successfully or rejects the mismatch before proof verification.

## Security Classification

This is a hardening/regression edge, not a candidate exploit.

An accepted duplicate-existing-offset case does not create a phantom output and
does not substitute attacker-controlled commitment material. It supplies the
RingCT verifier with duplicated copies of real DB-returned `(pubkey,
commitment)` entries. The later gates still require:

- key image not already spent in the DB;
- output existence and unlock/age checks;
- `output_keys.size() == key_offsets.size()`;
- RingCT/legacy input proof verification over the dereferenced ring;
- verification-cache identity bound to transaction hash plus dereferenced
  mix ring.

## Hardening Recommendation

A non-exploit regression test or source hardening patch should distinguish two
expected outcomes:

- wrapped duplicate existing absolute offsets currently pass the offset lookup
  phase and fail or pass only according to normal proof/key-image validity;
- wrapped missing offsets reject before proof verification because exact lookup
  returns too few outputs.

Defense-in-depth source hardening could reject any post-conversion decrease:

```text
if i > 0 and abs[i] < abs[i - 1]: reject offset overflow
```

That would preserve ordinary sorted relative-offset behavior, make cumulative
overflow explicit, and turn duplicate-existing wrap cases into early
non-consensus-regression rejections.
