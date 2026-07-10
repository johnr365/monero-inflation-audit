# G161 Parser EOF And Varint Fixture Sketch

## Goal

Cover the B009 parser-boundary invariant with a local unit-test fixture that does not embed historical, live-network, spendable, or exploit-capable transaction artifacts.

The fixture should prove two parser properties:

1. A full transaction blob produced from a synthetic in-memory object parses successfully, but the same blob with one trailing byte is rejected by the full transaction parser.
2. A full transaction blob whose first varint field is rewritten from canonical `1` to noncanonical `0x81 0x00` is rejected before object acceptance.

## Source Anchors

- `src/cryptonote_basic/cryptonote_format_utils.cpp`: `parse_and_validate_tx_from_blob()` constructs `binary_archive<false>` and calls `serialization::serialize(ba, tx)`.
- `src/serialization/serialization.h`: `serialize()` calls `check_stream_state(ar, false)`, while `serialize_noeof()` is the explicit no-EOF variant.
- `src/serialization/binary_archive.h`: load-side `serialize_uvarint()` sets archive state from `tools::read_varint()`.
- `src/common/varint.h`: `read_varint()` returns `EVARINT_REPRESENT` for zero-extended noncanonical encodings such as `0x81 0x00`.

## Proposed Test Location

Add the tests to `tests/unit_tests/cryptonote_format_utils.cpp`.

That file already links the cryptonote format helpers and has access to `cryptonote_basic/cryptonote_format_utils.h`, `serialization/binary_utils.h`, and gtest. No CMake entry is needed because the file is already listed in `tests/unit_tests/CMakeLists.txt`.

## Fixture Shape

Use a synthetic parser-only v1 transaction object:

```cpp
static cryptonote::transaction make_parser_only_v1_tx()
{
  cryptonote::transaction tx;
  tx.version = 1;
  tx.unlock_time = 0;
  tx.vin.push_back(cryptonote::txin_gen{0});
  tx.vout.clear();
  tx.extra.clear();
  tx.signatures.clear();
  return tx;
}
```

This object is deliberately not a spendable transaction artifact. It is only a minimal serialization carrier for the parser boundary: v1 serialization includes the prefix and an empty signature array for the generator input, and `parse_and_validate_tx_from_blob()` exercises the same EOF/canonical archive path used by full transaction parsing. No block, wallet, key image, output, proof, peer, mining, or chain state is involved.

## Patch Sketch

```cpp
namespace
{
  cryptonote::transaction make_parser_only_v1_tx()
  {
    cryptonote::transaction tx;
    tx.version = 1;
    tx.unlock_time = 0;
    tx.vin.push_back(cryptonote::txin_gen{0});
    tx.vout.clear();
    tx.extra.clear();
    tx.signatures.clear();
    return tx;
  }
}

TEST(cn_format_utils, full_tx_parser_rejects_trailing_bytes)
{
  const cryptonote::transaction source = make_parser_only_v1_tx();
  std::string blob;
  ASSERT_TRUE(::serialization::dump_binary(source, blob));

  cryptonote::transaction parsed;
  ASSERT_TRUE(cryptonote::parse_and_validate_tx_from_blob(blob, parsed));

  blob.push_back('\x42');
  cryptonote::transaction with_tail;
  ASSERT_FALSE(cryptonote::parse_and_validate_tx_from_blob(blob, with_tail));
}

TEST(cn_format_utils, full_tx_parser_rejects_noncanonical_version_varint)
{
  const cryptonote::transaction source = make_parser_only_v1_tx();
  std::string blob;
  ASSERT_TRUE(::serialization::dump_binary(source, blob));
  ASSERT_FALSE(blob.empty());
  ASSERT_EQ('\x01', blob[0]);

  blob.replace(0, 1, std::string("\x81\x00", 2));
  cryptonote::transaction parsed;
  ASSERT_FALSE(cryptonote::parse_and_validate_tx_from_blob(blob, parsed));
}
```

## Expected Result

- The unmodified synthetic blob parses because it is canonical for the parser layer.
- The trailing-byte mutation fails because `serialization::serialize()` requires EOF on load.
- The `0x81 0x00` mutation fails because `read_varint()` rejects zero-extended representations and `binary_archive::serialize_uvarint()` marks the archive bad.

## Harness Notes

- If a future build environment is available, run only the unit test binary with a gtest filter such as `--gtest_filter=cn_format_utils.full_tx_parser_rejects_*`.
- The fixture is a regression/hardening test for parser boundaries only; it must not be presented as a consensus transaction generator or as independent rediscovery of B009.
- The same fixture can optionally assert that `parse_and_validate_tx_prefix_from_blob()` accepts a prefix plus trailing bytes, but that should be a separate named test because prefix parsing intentionally uses `serialize_noeof()` and is not a full transaction acceptance path.
