# handbook-fcmp-stage — frozen pins

Every artifact cites the frozen commit object, never the branch name (`fcmp++-stage` is
rebased frequently). Branch movement is provenance, not failure: proceed against the
frozen object as long as `git cat-file -t 228b9b7f…` verifies locally.

| role | commit | note |
|---|---|---|
| TARGET (stage tip) | `228b9b7f51c3bb2a16c4c38dbaf847e95db01f81` | fcmp++-stage @ 2026-07-10, **frozen** |
| stage base | `f9fe258d117c3c43f2ad6828218a3cf4e88a0edf` | merge-base(stage, origin/master) |
| beta pin | `8ed2f782517db08bd6069517b7dcc2959b816e69` | v0.19.0.0-beta.2.0 feature-series tip |
| beta base | `230de379498039b5ca229ab80d4dd04812bb33cd` | beta feature-series base |
| monero-oxide | `0e438aed2cce5c0ab8a935916c1a89bb0077f97f` | **unchanged vs beta** — soundness core carries |
| crypto-bigint | `78352771313f1e9b8e48abe5ce30d50d6bdd291d` | **unchanged vs beta** — metadata-only review carries |
| policy commit | `7451b2e9c44c888f6c7dc4bcfdaa6b2dd55fb115` | AGENTS.md+DISCLOSURE.md continue-on-candidate |

Comparison-A = `f9fe258d..228b9b7f`. Comparison-B = `230de379..8ed2f782` vs
`f9fe258d..228b9b7f`. Re-anchor by **symbol name** against `f9fe258d`/`228b9b7f`, never
beta line numbers.
