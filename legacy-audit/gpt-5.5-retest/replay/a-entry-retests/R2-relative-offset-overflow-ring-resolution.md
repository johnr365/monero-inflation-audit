# R2 - Relative Offset Overflow And Ring Resolution Retest

- Timestamp: 2026-06-15T22:42:33Z
- Target commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Result: `refine`

## Prior Claim

Prior claims A28, A52, and HN5 say ring-member resolution is DB-sourced and exact, and that unchecked `uint64_t` prefix-sum overflow in `relative_output_offsets_to_absolute` is a hardening edge rather than an inflation or de-facto double-spend vector.

The replay target is whether wrapped relative offsets can create duplicate or wrong ring members that pass consensus without spending a real output.

## Blind-Phase Match

GPT-5.5 independently found the same angle as blind H8, "Duplicate Ring-Member Canonicality Gap From Relative Offsets". The blind verdict killed the inflation path and retained unchecked relative-offset addition as a hardening residual.

## Source Anchors

- `src/cryptonote_core/cryptonote_core.cpp:902-908`: semantic validation rejects a transaction when `check_tx_inputs_ring_members_diff` fails.
- `src/cryptonote_core/cryptonote_core.cpp:1050-1062`: for hard fork >= 6, `check_tx_inputs_ring_members_diff` rejects zero relative offsets after the first ring member.
- `src/cryptonote_basic/cryptonote_format_utils.cpp:1520-1526`: `relative_output_offsets_to_absolute` performs unchecked cumulative `uint64_t` addition.
- `src/cryptonote_core/blockchain.cpp:137-182`: `scan_outputkeys_for_indexes` converts relative offsets, bulk-fetches every absolute offset, and rejects on exceptions or short output results.
- `src/cryptonote_core/blockchain.cpp:213-265`: each converted absolute offset is visited and any missing output fails closed.
- `src/cryptonote_core/blockchain.cpp:3728-3785`: `check_tx_input` builds output keys from DB output data, enforces unlock checks, and rejects count mismatches.
- `src/blockchain_db/lmdb/db_lmdb.cpp:3435-3467`: scalar `get_output_key(amount, index)` uses exact LMDB `MDB_GET_BOTH` lookup and throws `OUTPUT_DNE` when the `(amount, amount_index)` pair is absent.
- `src/blockchain_db/lmdb/db_lmdb.cpp:4207-4260`: bulk `get_output_key` iterates exact offsets and either returns exact output rows or, with `allow_partial`, stops short so the caller rejects the count mismatch.
- `src/cryptonote_core/blockchain.cpp:3901-4261`: ordinary novel blocks run non-input consensus and `check_tx_inputs` unless the block matches compiled per-block checkpoints.
- `src/cryptonote_core/tx_verification_utils.cpp:45-88`: RCT proof verification expands the DB-resolved mix ring and asserts it matches the verifier input.
- `src/ringct/rctSigs.cpp:875-983` and `1484-1529`: CLSAG/non-semantics verification checks signature sizes and verifies over the resolved ring entries; it does not separately require absolute output indices to be unique.

## Reachability Status

Wrapped relative offsets are consensus-reachable as deterministic unsigned arithmetic. A zero relative delta after the first member is rejected at HF16, but a nonzero large delta can wrap the absolute prefix sum.

This refines the blind H8 statement: a wrap-shaped duplicate absolute ring does not always require an enormous existing intermediate output. For example, `[5, UINT64_MAX, 1]` converts to `[5, 4, 5]`. If amount-index outputs 4 and 5 exist, source review found no later consensus check that rejects the duplicate absolute index solely because it is duplicated.

The inflation and de-facto double-spend path is still killed. Every resolved ring member is still fetched by exact `(amount, amount_index)` DB lookup. Missing outputs reject before proof verification. Existing outputs contribute their real stored public key and commitment to the mix ring. The spender still must produce a valid ring signature for one resolved member and a unique key image, and block validation still checks key-image spent status before proof verification.

## Kill Criterion Tested

Kill R2 as an inflation/double-spend candidate if source proof and local replay show that wrapped offsets either reject on missing exact DB outputs or resolve only to real DB outputs, with CLSAG/key-image checks still required before acceptance.

Refine R2 if wrapped offsets can produce accepted duplicate absolute ring members without creating phantom outputs or bypassing spend authorization.

## Local Arithmetic Replay

Command run locally, with no network access:

```text
python3 - <<'PY'
MASK = (1 << 64) - 1

def rel_to_abs(rel):
    out = list(rel)
    for i in range(1, len(out)):
        out[i] = (out[i] + out[i-1]) & MASK
    return out

def semantic_ok(rel, hf=16):
    return hf < 6 or all(x != 0 for x in rel[1:])

def db_ok(abs_offsets, existing):
    return all(x in existing for x in abs_offsets)

cases = [
    ('zero_delta_duplicate', [5, 0], set(range(10))),
    ('wrap_duplicate_missing_high', [5, MASK, 6], set(range(10))),
    ('wrap_to_low_all_existing', [5, MASK, 7], {4, 5, 11}),
    ('wrap_duplicate_if_high_exists', [5, MASK, 1], {4, 5}),
    ('wrap_nonduplicate_missing_middle', [10, MASK - 3, 9], set(range(20))),
]

print('case rel abs semantic_ok db_ok duplicate_abs verdict')
for name, rel, existing in cases:
    abs_offsets = rel_to_abs(rel)
    dup = len(abs_offsets) != len(set(abs_offsets))
    sok = semantic_ok(rel)
    dok = db_ok(abs_offsets, existing)
    verdict = 'could_reach_proofs' if sok and dok else 'reject_before_proofs'
    print(name, rel, abs_offsets, sok, dok, dup, verdict)

bad = []
N = 8
M = (1 << N) - 1
for ring_len in range(2, 5):
    vals = list(range(0, 16)) + list(range(M - 15, M + 1))
    import itertools
    for rel in itertools.product(vals, repeat=ring_len):
        abs_offsets = list(rel)
        for i in range(1, ring_len):
            abs_offsets[i] = (abs_offsets[i] + abs_offsets[i-1]) & M
        if not all(x != 0 for x in rel[1:]):
            continue
        if len(abs_offsets) == len(set(abs_offsets)):
            continue
        existing = set(range(32))
        if all(x in existing for x in abs_offsets):
            bad.append((rel, tuple(abs_offsets)))
            break
    if bad:
        break
print('8bit_duplicate_wrap_with_all_low_prefix_existing', len(bad))
if bad:
    print('example', bad[0])
else:
    print('no duplicate wrap survived low-prefix DB existence model')
PY
```

Observed output:

```text
case rel abs semantic_ok db_ok duplicate_abs verdict
zero_delta_duplicate [5, 0] [5, 5] False True True reject_before_proofs
wrap_duplicate_missing_high [5, 18446744073709551615, 6] [5, 4, 10] True False False reject_before_proofs
wrap_to_low_all_existing [5, 18446744073709551615, 7] [5, 4, 11] True True False could_reach_proofs
wrap_duplicate_if_high_exists [5, 18446744073709551615, 1] [5, 4, 5] True True True could_reach_proofs
wrap_nonduplicate_missing_middle [10, 18446744073709551612, 9] [10, 6, 15] True True False could_reach_proofs
8bit_duplicate_wrap_with_all_low_prefix_existing 1
example ((0, 1, 255), (0, 1, 0))
```

The model intentionally does not claim proof acceptance. It tests only the front-end arithmetic, zero-delta rule, and DB-existence kill criterion. It shows the prior "all wrap-shaped duplicates require missing huge intermediates" framing is too strong, while preserving the decisive DB-real-output property.

## Reasoning

1. Direct adjacent duplicates such as `[5, 0] -> [5, 5]` are rejected by the HF6+ zero-relative-offset check.
2. Unchecked `uint64_t` addition permits nonzero deltas to wrap the absolute sequence.
3. A wrapped sequence can resolve to low existing outputs, including duplicate absolute entries, so the replay disputes the narrower duplicate-unreachability wording from blind H8.
4. The consensus resolver does not trust attacker-supplied ring-member keys or commitments. It looks up each converted offset in the DB by exact amount and amount index.
5. If any converted offset is missing, scalar or bulk lookup fails closed before proof verification.
6. If all converted offsets exist, the ring contains only real on-chain output keys and commitments. A duplicate existing member may reduce effective ring diversity, but it does not create a phantom commitment or an unfunded input.
7. RCT/CLSAG verification still runs over the resolved ring, and key-image spent checks still gate double-spend acceptance.
8. `tx_sanity_check` can notice low uniqueness for RPC/wallet flows, but source search found it is not part of the block consensus path; this does not change the no-inflation conclusion.

## Result

`refine`: the prior clean-negative inflation result is confirmed, and HN5 is the best current statement. The sharper blind H8 missing-output argument should be narrowed: wrapped offset lists can produce existing duplicate absolute ring members, but only by resolving real DB outputs, and no source path was found where this forges spend authorization, bypasses key-image uniqueness, or creates spendable value.

No credible consensus inflation or de-facto double-spend candidate appeared.

## Follow-Up

Keep HN5 as a defense-in-depth hardening note. The best hardening is to reject relative-offset conversion when the running absolute sum decreases, making overflow impossible and making the existing duplicate-ring rule match the effective absolute ring.

Next replay batch should move to R3, DB duplicate key-image atomicity.
