# G162 - Checked Relative-Offset Patch Sketch

## Scope

This is a source-only hardening sketch. It does not modify the pinned clean
checkout and does not contain transaction bytes, proofs, wallet material,
network actions, or exploit-capable fixtures.

Source truth: `gpt-5.5-retest/source/monero-clean` at
`101e607139dd26e1b58006ac1d4b9c86b8c7c418`.

## Current Behavior

`cryptonote::relative_output_offsets_to_absolute()` is declared in
`src/cryptonote_basic/cryptonote_format_utils.h` and implemented in
`src/cryptonote_basic/cryptonote_format_utils.cpp`.

Current implementation:

```cpp
std::vector<uint64_t> relative_output_offsets_to_absolute(const std::vector<uint64_t>& off)
{
  std::vector<uint64_t> res = off;
  for(size_t i = 1; i < res.size(); i++)
    res[i] += res[i-1];
  return res;
}
```

The cumulative addition is unchecked. With modulo `uint64_t` arithmetic,
relative offsets such as `[5, UINT64_MAX, 1]` convert to `[5, 4, 5]`.
Hard-fork 6+ input semantic validation rejects parsed zero deltas after the
first ring member, but it does not reject nonzero deltas that wrap the
cumulative absolute offset.

## Minimal API Shape

Keep the existing converter for non-consensus display, wallet, and utility
callers that currently expect a returned vector and have no local error path.
Add a checked variant for consensus validation:

```cpp
bool relative_output_offsets_to_absolute_checked(
    const std::vector<uint64_t>& off,
    std::vector<uint64_t>& res)
{
  res = off;
  for (size_t i = 1; i < res.size(); ++i)
  {
    if (res[i] > std::numeric_limits<uint64_t>::max() - res[i - 1])
      return false;
    res[i] += res[i - 1];
  }
  return true;
}
```

Equivalent post-addition logic is:

```cpp
res[i] += res[i - 1];
if (res[i] < res[i - 1])
  return false;
```

The pre-addition form states the overflow check directly and avoids relying on
wrap for detection.

## Minimal Consensus Call Sites

The source-review patch should update both consensus-facing conversion points
in `src/cryptonote_core/blockchain.cpp`.

1. Direct input/output-key scan:

```cpp
std::vector<uint64_t> absolute_offsets;
if (!relative_output_offsets_to_absolute_checked(tx_in_to_key.key_offsets, absolute_offsets))
{
  MERROR_VER("Output offset overflow for tx input amount = " << tx_in_to_key.amount);
  return false;
}
```

This replaces the unchecked conversion near
`Blockchain::scan_outputkeys_for_indexes()`. It makes wrapped input offsets
reject before scan-table lookup, DB exact-output lookup, output unlock checks,
or proof verification.

2. Scan-table prefetch construction:

```cpp
std::vector<uint64_t> absolute_offsets;
if (!relative_output_offsets_to_absolute_checked(in_to_key.key_offsets, absolute_offsets))
  SCAN_TABLE_QUIT("Output offset overflow while preparing scan table");
```

This replaces the unchecked conversion when adding offsets to `offset_map`.

3. Scan-table per-input reconstruction:

```cpp
std::vector<uint64_t> needed_offsets;
if (!relative_output_offsets_to_absolute_checked(in_to_key.key_offsets, needed_offsets))
  SCAN_TABLE_QUIT("Output offset overflow while reconstructing scan table entry");
```

This replaces the unchecked conversion used to reconstruct each input's
requested sequence from the prefetch map.

Updating all three spots prevents disagreement between uncached validation,
prefetch population, and per-key-image scan-table reconstruction.

## Expected Behavior Change

Unchanged:

- empty key-offset vectors still reject through the existing
  `scan_outputkeys_for_indexes()` empty-vector check;
- ordinary sorted relative offsets whose cumulative sum fits in `uint64_t`
  convert to the same absolute offsets as before;
- direct parsed duplicate deltas such as `[5, 0]` still reject through
  `core::check_tx_inputs_ring_members_diff()` on hard fork 6 and later;
- missing exact outputs still reject through the existing DB lookup count gates.

Changed:

- wrapped duplicate-existing cases such as `[5, UINT64_MAX, 1]` reject before
  DB lookup instead of reaching proof verification with duplicated real output
  material;
- multi-wrap cases such as `[2, UINT64_MAX, UINT64_MAX, 2]` reject at the first
  overflowing accumulation;
- scan-table precomputation rejects the same malformed input as direct scanning,
  avoiding cache-path behavioral drift.

## Compatibility Notes

This is a consensus-hardening behavior change. It should be activated with the
same care as any validation tightening. The source-only minimum is to apply the
checked variant in block/transaction consensus input validation and leave wallet
and blockchain utility callers on the legacy converter unless a separate UX
decision is made.

Non-consensus callers found during review include wallet tracking/proof display,
ring DB display, simplewallet proof checks, tx sanity checks, and blockchain
analysis utilities. They may optionally switch to the checked helper and report
invalid offsets to users, but they are not the minimal consensus call sites.

## Classification

Hardening-only. This patch sketch makes the refined H8 wrap edge explicit and
turns wrapped cumulative offsets into early validation failures. It does not
change the prior candidate-bug status: no consensus inflation or de-facto
double-spend candidate is identified here.
