# G171 - Checked Relative-Offset Compatibility Notes

Source truth: `gpt-5.5-retest/source/monero-clean` at
`101e607139dd26e1b58006ac1d4b9c86b8c7c418`.

Patch artifact:
`gpt-5.5-retest/artifacts/experiments/G171/checked-relative-offset-hardening.patch`.

## Behavior Boundary

The patch keeps the legacy
`cryptonote::relative_output_offsets_to_absolute()` helper unchanged and adds
`cryptonote::relative_output_offsets_to_absolute_checked()` for validation
paths that have an explicit reject return.

Consensus-facing callers in `src/cryptonote_core/blockchain.cpp` switch to the
checked helper at three conversion points:

- direct `Blockchain::scan_outputkeys_for_indexes()` lookup;
- scan-table prefetch `offset_map` construction;
- scan-table per-input reconstruction from the prefetched output map.

This keeps direct scanning and scan-table preprocessing aligned. Updating only
one path would preserve a behavior split for overflowed relative offsets.

## Compatibility Impact

Ordinary relative offset vectors whose cumulative sum fits in `uint64_t`
produce exactly the same absolute offsets as before.

The patch changes validation behavior only for cumulative addition overflow.
Vectors such as `[5, UINT64_MAX, 1]`, which currently wrap to `[5, 4, 5]`, now
reject before output DB lookup, scan-table reuse, output unlock checks, or proof
verification.

The existing hard-fork 6+ duplicate-ring-member semantic check remains
responsible for parsed zero deltas such as `[5, 0]`. The checked helper is not a
replacement for that rule; it rejects only cumulative overflow.

## Non-Consensus Callers

Wallet, display, proof-checking, tx sanity, ring database display, and analysis
utility callers can keep using the legacy converter. They currently do not all
have consensus-style error paths, and changing them is not needed for the
minimal hardening patch.

A separate UX hardening pass could switch those callers to the checked helper
and report malformed offsets to users, but that should be reviewed separately
from the consensus-validation tightening.

## Activation Note

This is a validation-tightening hardening change. It is not evidence of a
consensus inflation or de-facto double-spend bug in the pinned source tree.
Activation should be handled with the same release and fork-policy care as any
consensus behavior change.
