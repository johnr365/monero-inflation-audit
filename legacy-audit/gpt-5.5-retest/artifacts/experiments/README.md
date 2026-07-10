# Experiments

GPT-5.5-only experiments go here.

New experiments must be local-only, must not touch mainnet/testnet/stagenet, and must
answer a specific hypothesis kill criterion.

## Shipped carve-out

The files currently checked in under this directory are a deliberate exception to the
local-only rule: sanitized, human-reviewed defensive artifacts (models and defensive
patches, no exploit-capable code) intentionally published alongside the audit. The exact
approved set is enumerated in `scripts/approved-artifacts.txt`, and
`scripts/prepublish-check.sh` warns on any file in this directory that is not listed
there.

New, unreviewed, or exploit-capable artifacts remain local-only and must never be
committed - only files that have been explicitly reviewed and added to
`scripts/approved-artifacts.txt` may ship.
