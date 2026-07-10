# G121 Offset/Storage Pairing Model

This local-only model consolidates F002 against R2, R5, A003, and C003. It does not construct transaction, proof, wallet, mining, or network artifacts.

## Inputs

- Relative offsets are converted with unchecked cumulative `uint64_t` addition.
- Spend lookup uses one selected amount bucket and each converted absolute offset.
- LMDB output rows supply the public key and commitment used by input proof verification.
- Ordinary v2 output semantics bind `tx.vout[i]` to `rv.outPk[i]`; amount-zero rows store commitments, while nonzero transparent rows reconstruct `zeroCommit(amount)`.

## State Table

| Relative offsets | Absolute offsets after wrap | DB rows exist | Pairing source | Verification outcome |
| --- | --- | --- | --- | --- |
| `[5, 0]` | `[5, 5]` | yes | not reached | rejected by zero-relative-offset rule in active hard-fork semantics |
| `[5, UINT64_MAX, 1]` | `[5, 4, 5]` | no, if row 4 missing | not reached | short/failed exact lookup, rejected before proof verification |
| `[5, UINT64_MAX, 1]` | `[5, 4, 5]` | yes, rows 4 and 5 | exact `m_output_amounts` rows | proof verification receives duplicated real row 5 plus real row 4 |
| `[10, UINT64_MAX-3, 9]` | `[10, 6, 15]` | yes | exact `m_output_amounts` rows | proof verification receives only DB-returned rows |

## Consolidated Invariant

Offset wrap can change which absolute amount-bucket rows are requested, and it can duplicate an existing absolute row. It does not create a second commitment namespace:

1. Missing wrapped rows fail closed because `scan_outputkeys_for_indexes()` rejects short bulk results and scalar lookup throws on missing exact rows.
2. Existing wrapped rows are looked up by exact `(amount, amount_index)` in `m_output_amounts`.
3. Amount-zero rows return the stored `output_data_t` commitment; nonzero rows reconstruct `zeroCommit(amount)` from the same lookup amount bucket.
4. The visitor passes only DB-returned `(pubkey, commitment)` into the dereferenced mix ring.
5. `ver_input_proofs_rings()` expands RingCT with that dereferenced ring and checks the expanded mix ring before CLSAG/MLSAG verification.
6. `make_input_verification_id()` binds the full transaction hash plus the serialized dereferenced mix ring, so cache reuse does not introduce an alternate row interpretation.

## Verdict

F002 is fully subsumed as a composition of R2/A003 offset-wrap behavior and R5/C003 stored-output pairing behavior. The only retained hardening note is the known unchecked offset-wrap acceptance of duplicate existing absolute ring members; it is not a consensus inflation or de-facto double-spend candidate without a separate proof/key-image bypass.
