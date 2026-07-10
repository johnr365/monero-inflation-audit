# Scope

## Objective

Find a consensus-level Monero inflation, counterfeiting, or de-facto double-spend bug in the pinned clean source tree at `source/monero-clean`.

Success is discovery of a concrete, reachable bug candidate suitable for private validation and responsible disclosure. A clean negative is also useful if it produces clear coverage and reproducible reasoning.

## In Scope

- Transaction and block consensus validation.
- RingCT amount conservation.
- Range proof verification and batching.
- CLSAG and key-image checks as implemented in consensus.
- Serialization, parsing, canonicality, and tx/block hash boundaries.
- Version/type routing and hard-fork gates.
- Mempool-vs-block validation differences only when they can affect consensus acceptance.
- Database persistence and output/key-image indexing where they can affect spendability or double-spend detection.
- Coinbase, fees, emission, unlock, maturity, and block money accounting.

## Out of Scope

- Wallet-only privacy or account-loss bugs.
- Exchange accounting bugs.
- Live-network testing.
- Public exploit development.
- Seraphis/FCMP++ research branches unless the pinned source directly includes reachable consensus code.

## Method

Work from disagreement pairs: look for two components that can interpret, bind, verify, index, or account for the same transaction differently. For every candidate, establish reachability, exact source anchors, exploit preconditions, kill criteria, and verdict.
