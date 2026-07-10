# B012 Count-Domain Model

This is a local-only deterministic model note. It contains no transaction fixture,
network action, wallet action, mining action, or exploit payload.

## Domains Tested

| Domain | Source of count | Consumer | Kill criterion |
| --- | --- | --- | --- |
| Transaction inputs | `transaction_prefix::vin.size()` after prefix parse | signatures, RCT base, RCT prunable, input checks, mixRing expansion | Any independent RCT input count accepted with a different semantic input count |
| Transaction outputs | `transaction_prefix::vout.size()` after prefix parse | RCT `ecdhInfo`, `outPk`, range proofs, output expansion | Any independent RCT output/proof count accepted with a different semantic output count |
| Ring members | first `txin_to_key.key_offsets.size() - 1` for serialized RCT proof arrays, per-input `key_offsets.size()` for DB lookup | MG/CLSAG serialized arrays, output scan, signature verification | Any decoded ring vector accepted after silently shrinking or expanding resolved output keys |
| Relative offsets | Parsed `key_offsets` converted by unchecked cumulative `uint64_t` addition | DB exact output lookup and output-key count check | Wrapped offsets produce accepted alternate semantic spend or de-facto double spend |

## Deterministic Verdict

- Varint decoding rejects overflow and noncanonical zero-extension encodings before
  a vector count is accepted.
- Generic container loading accepts a decoded count only if enough bytes remain for
  at least one byte per element, then serializes exactly that many elements or fails.
- RCT base and prunable serialization are parameterized by transaction-prefix
  counts; their vectors are either materialized at exactly those sizes or rejected.
- Semantic RingCT checks recheck `outPk` against range-proof amount counts,
  `ecdhInfo`, `pseudoOuts`, `MGs`, `CLSAGs`, and later `mixRing`.
- Relative offsets can wrap during cumulative conversion, but lookup remains exact:
  missing outputs reject, and output-key count must equal the parsed offset count.

No new accepted object with different parser and semantic count domains was found.
