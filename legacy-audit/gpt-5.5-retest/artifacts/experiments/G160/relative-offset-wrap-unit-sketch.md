# G160 - Relative-Offset Wrap Unit-Harness Sketch

## Scope

This is a non-exploit regression-test sketch. It uses only integer vectors and
the public conversion helper `cryptonote::relative_output_offsets_to_absolute`.
It does not construct transactions, rings, signatures, RingCT proofs, wallet
state, daemon state, or network state.

Source truth:
`gpt-5.5-retest/source/monero-clean` at
`101e607139dd26e1b58006ac1d4b9c86b8c7c418`.

## Existing Test Placement

The lowest-risk placement is the existing unit-test target:

- file: `tests/unit_tests/cryptonote_format_utils.cpp`
- CMake target: `unit_tests`
- existing include: `cryptonote_basic/cryptonote_format_utils.h`

This target already links the cryptonote helpers needed for the conversion
function. A source-only sketch belongs here rather than in `core_tests`, because
the property under test is deterministic offset arithmetic, not transaction or
block acceptance.

## Current-Behavior Regression Test

This test documents the current hardening edge without asserting consensus
acceptance. It shows that a nonzero relative offset can wrap the cumulative
absolute offset and create a duplicate existing absolute member.

```cpp
#include <limits>

TEST(cn_format_utils, relative_output_offsets_wrap_current_behavior)
{
  const std::vector<uint64_t> direct_duplicate{5, 0};
  EXPECT_EQ((std::vector<uint64_t>{5, 5}),
      cryptonote::relative_output_offsets_to_absolute(direct_duplicate));

  const std::vector<uint64_t> wrap_duplicate{
      5, std::numeric_limits<uint64_t>::max(), 1};
  EXPECT_EQ((std::vector<uint64_t>{5, 4, 5}),
      cryptonote::relative_output_offsets_to_absolute(wrap_duplicate));

  const std::vector<uint64_t> multi_wrap_duplicate{
      2, std::numeric_limits<uint64_t>::max(),
      std::numeric_limits<uint64_t>::max(), 2};
  EXPECT_EQ((std::vector<uint64_t>{2, 1, 0, 2}),
      cryptonote::relative_output_offsets_to_absolute(multi_wrap_duplicate));
}
```

Expected value:

- protects against accidental loss of coverage for the known wrap behavior;
- proves the case can be modeled without spendable transaction artifacts;
- keeps the expected result neutral, because current consensus behavior still
  depends on exact output lookup, proof verification, and key-image checks.

Limitation:

- this alone is a documentation/regression guard, not a rejection test.

## Post-Hardening Unit Test

If `G162` or a later human patch introduces checked conversion, prefer a
dedicated helper with a boolean/error result rather than changing this sketch
into transaction-level fixture code. For example:

```cpp
TEST(cn_format_utils, relative_output_offsets_checked_rejects_wrap)
{
  std::vector<uint64_t> absolute;

  EXPECT_TRUE(cryptonote::relative_output_offsets_to_absolute_checked(
      std::vector<uint64_t>{0, 1, 3}, absolute));
  EXPECT_EQ((std::vector<uint64_t>{0, 1, 4}), absolute);

  EXPECT_TRUE(cryptonote::relative_output_offsets_to_absolute_checked(
      std::vector<uint64_t>{5, 1, 1}, absolute));
  EXPECT_EQ((std::vector<uint64_t>{5, 6, 7}), absolute);

  EXPECT_FALSE(cryptonote::relative_output_offsets_to_absolute_checked(
      std::vector<uint64_t>{5, std::numeric_limits<uint64_t>::max(), 1},
      absolute));
  EXPECT_FALSE(cryptonote::relative_output_offsets_to_absolute_checked(
      std::vector<uint64_t>{2, std::numeric_limits<uint64_t>::max(),
          std::numeric_limits<uint64_t>::max(), 2},
      absolute));
}
```

The expected rejection predicate is simple: after adding a relative offset to
the previous absolute offset, the new absolute offset must not be smaller than
the previous absolute offset. A decrease means cumulative `uint64_t` overflow.

## Optional Post-Conversion Uniqueness Test

If maintainers prefer to leave wrap arithmetic behavior untouched but enforce
effective ring-member uniqueness after conversion, a second helper can be tested
without database or proof fixtures:

```cpp
TEST(cn_format_utils, absolute_offsets_are_unique_after_conversion)
{
  EXPECT_TRUE(cryptonote::absolute_output_offsets_are_unique(
      std::vector<uint64_t>{5, 4, 6}));

  EXPECT_FALSE(cryptonote::absolute_output_offsets_are_unique(
      std::vector<uint64_t>{5, 4, 5}));
  EXPECT_FALSE(cryptonote::absolute_output_offsets_are_unique(
      std::vector<uint64_t>{2, 1, 0, 2}));
}
```

This is slightly broader than checked accumulation: it rejects any duplicate
absolute offsets after conversion, including duplicates that arise from wrap.
It also decouples uniqueness policy from integer-overflow policy, which can make
the test easier to review.

## Harness Recommendation

Prefer a unit-level arithmetic/hardening test over a spendability fixture.
Constructing a valid transaction, output bucket, and RingCT proof would add
wallet/proof complexity while testing less directly than the conversion helper.
The current build environment is also blocked before CMake target generation by
missing development dependencies, so this cycle should not attempt to compile
the sketch.

## Candidate-Bug Status

None. The sketch preserves the prior classification: wrapped duplicate existing
absolute offsets are a defense-in-depth hardening edge, while missing outputs
reject before proof verification and duplicate existing outputs still use real
DB-returned material plus normal proof and key-image gates.
