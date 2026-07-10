# G127 Offset-Wrap Storage Repetition Model

Scope: local deterministic consolidation only. This model records the state
transition covered by F002 and F008 without transaction blobs, proof material,
wallet state, mining, network sync, or live-network interaction.

## Source-Bound Transitions

1. Relative offsets are converted by copying the input vector and cumulatively
   adding each prior absolute value with `uint64_t` arithmetic.
2. Spend-time lookup uses the converted offsets only as exact `(amount,
   amount_index)` selectors into LMDB.
3. A missing selected row returns a short partial result or throws, and the
   caller rejects before RingCT proof verification.
4. An existing selected row contributes only its stored public key and
   commitment to the dereferenced mix ring.
5. Amount-zero rows return the stored commitment. Nonzero rows reconstruct
   `zeroCommit(amount)` from the same amount bucket used by the lookup.
6. RingCT input verification expands with the dereferenced mix ring and checks
   the expanded ring against that same material before CLSAG or MLSAG
   verification.
7. The input-verification cache key, when used, hashes the full transaction hash
   plus the serialized dereferenced mix ring.

## Deterministic Cases

| Case | Relative offsets | Converted offsets | DB rows exist? | Reaches proof verification? | Ring material |
| --- | --- | --- | --- | --- | --- |
| direct zero duplicate | `[5, 0]` | `[5, 5]` | irrelevant | no, rejected by active relative-offset member rule before this model's storage boundary | none |
| wrap to missing row | `[5, UINT64_MAX, 6]` | `[5, 4, 10]` | row 10 missing | no, exact lookup is short/missing | none |
| wrap to existing rows | `[5, UINT64_MAX, 7]` | `[5, 4, 11]` | all selected rows exist | yes | exact rows 5, 4, and 11 |
| wrap duplicate existing row | `[5, UINT64_MAX, 1]` | `[5, 4, 5]` | rows 4 and 5 exist | yes | exact rows 5, 4, and 5 |

## Consolidated Invariant

Offset wrap can alter the effective absolute indexes, including by duplicating
an existing absolute row. It does not create a second commitment namespace. The
post-conversion path has only two outcomes:

- missing exact amount-bucket row: reject before input proof verification;
- existing exact amount-bucket row: verify over the DB-returned public key and
  commitment for that row.

This fully matches the repeated F002/F008 observation. The useful hardening note
remains the R2/A003 overflow guard: reject relative-offset conversion when the
running absolute sum decreases, making wrap explicit and aligning effective
absolute-ring uniqueness with the relative-offset rule.
