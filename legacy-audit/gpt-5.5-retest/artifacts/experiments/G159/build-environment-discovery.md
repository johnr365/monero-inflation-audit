# G159 Build-Environment Discovery

Timestamp: 2026-06-19T09:22:12Z

## Scope

Bounded local configure-only probe for the pinned clean checkout:

- Source: `gpt-5.5-retest/source/monero-clean`
- Commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Build directory: `gpt-5.5-retest/artifacts/experiments/G159/cmake-probe`
- Clean source checkout modification: none

## Toolchain Observed

- CMake: 3.28.3
- C compiler: GCC 13.3.0 at `/usr/bin/cc`
- C++ compiler: GCC 13.3.0 at `/usr/bin/c++`
- Make: GNU Make 4.3
- pkg-config: 1.8.1
- Ninja: absent
- Compiler cache tools checked: no `ccache` or `sccache` found on PATH

## Configure Probe

Command:

```sh
cmake -S gpt-5.5-retest/source/monero-clean \
  -B gpt-5.5-retest/artifacts/experiments/G159/cmake-probe \
  -G "Unix Makefiles" \
  -DCMAKE_BUILD_TYPE=Debug \
  -DMANUAL_SUBMODULES=1 \
  -DBUILD_TESTS=OFF \
  -DBUILD_DOCUMENTATION=OFF \
  -DUSE_COMPILER_CACHE=OFF \
  -DUSE_READLINE=OFF \
  -DSTATIC=OFF
```

Result: configure failed before target generation.

First blocker:

```text
Could NOT find OpenSSL, try to set the path to OpenSSL root folder in the
system variable OPENSSL_ROOT_DIR (missing: OPENSSL_CRYPTO_LIBRARY
OPENSSL_INCLUDE_DIR) (Required is at least version "1.1.1")
```

Supporting observations:

- `pkg-config --modversion libzmq libsodium openssl libunbound` failed because none of those package metadata files were visible.
- Runtime libraries were present for some dependencies (`libssl.so.3`, `libsodium.so.23`, `libzmq.so.5`), but development headers/symlinks/pkg-config files required by CMake were not present for the configure path.
- Header discovery found only `/usr/include/node/openssl/ssl.h`, not the system OpenSSL development header path expected by CMake.

## Feasibility Verdict

Future regression harness work is not practical in this current environment without installing or pointing CMake at development dependencies. The source tree and generated artifact path are suitable for out-of-tree probes, and the compiler/Make path works, but Monero CMake configuration is blocked before any consensus or test target can be generated.

Minimum practical remediation for a later harness cycle:

- install or expose OpenSSL development headers/libraries;
- install or expose pkg-config metadata and development files for `libzmq`, `libsodium`, and likely `libunbound`;
- optionally install `ninja` and `ccache` for faster bounded builds, though GNU Make is available.

Candidate-bug status: none.
