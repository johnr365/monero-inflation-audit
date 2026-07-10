# G159 Remediation - 2026-06-19

## Action

Installed the local development dependencies needed for Monero CMake discovery:

- `libssl-dev`
- `libzmq3-dev`
- `libsodium-dev`
- `libunbound-dev`
- `libboost-all-dev`
- `libreadline-dev`

Initialized pinned git submodules in the clean checkout:

- `external/gtest`
- `external/randomx`
- `external/rapidjson`
- `external/rapidjson/thirdparty/gtest`
- `external/supercop`

The superproject remained clean after submodule initialization.

## Dependency Discovery

`pkg-config --modversion openssl libzmq libsodium libunbound` now reports:

- OpenSSL: `3.0.13`
- libzmq: `4.3.5`
- libsodium: `1.0.18`
- libunbound: `1.19.2`

## Configure Retry

Command:

```bash
cmake -S gpt-5.5-retest/source/monero-clean \
  -B gpt-5.5-retest/artifacts/experiments/G159/cmake-probe-submodules \
  -G "Unix Makefiles" \
  -DCMAKE_BUILD_TYPE=Debug \
  -DMANUAL_SUBMODULES=1 \
  -DBUILD_TESTS=ON \
  -DBUILD_DOCUMENTATION=OFF \
  -DUSE_COMPILER_CACHE=OFF \
  -DUSE_READLINE=OFF \
  -DSTATIC=OFF
```

Result: configure and generation succeeded.

Generated target listing confirms build targets including:

- `unit_tests`
- `core_tests`
- `cncrypto-tests`
- `randomx-tests`
- `ringct`
- `cryptonote_core`

## Remaining Notes

- Trezor support remains disabled because protobuf/HIDAPI are absent. This is not needed for the local consensus/regression harness direction.
- Python functional RPC tests are partly skipped because Python modules `zmq` and `deepdiff` are absent. This is not needed for source-level or unit-test harness work.
- No compile target was built in this remediation pass.
- No wallet, mining, network sync, public node, testnet, stagenet, or mainnet action was attempted.

## Classification

`G159` environmental blocker remediated for configure-level and target-discovery work. Future compile-backed harness rows are now practical, subject to bounded target selection and no-network constraints.
