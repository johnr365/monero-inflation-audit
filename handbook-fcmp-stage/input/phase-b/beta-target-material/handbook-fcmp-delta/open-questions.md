# open-questions.md — unresolved assumptions & caveats (FCMP++ delta)

Tracks what the delta has NOT closed: assumptions the static analysis rests on, the
feasibility of any Phase-B dynamic check, and the re-validation caveats that bound every
conclusion in this directory. Read alongside `inflation-inspection-plan.md` (RESIDUAL-VERIFY
items) and `cross-scheme-spent-set.md` (re-validation note).

## 1. Assumptions the static refutations rest on (un-discharged by static analysis)

The adversarial verdicts pass returned REFUTED for all NEEDS-RE-PROOF elements, but each
*assumed* the following without independently proving them. These are the genuinely open core.

- **A1 — FCMP++ proof-system soundness (the assumed black box).** Every REFUTED verdict that
  touches input authorization (I3/A19/A28/A45/A47) explicitly carves out "the per-proof verifier
  returns false on a bad proof" as a SEPARATE target. The soundness of the divisor-based dlog
  gadget, the generalized-bulletproofs arithmetic-circuit proof, and the IPA — for the exact
  membership/SAL statement used — is **assumed, not shown**. This is plan target **T-OXIDE-SOUND**.
  Open: is there an MRL / peer-reviewed soundness proof for this exact construction at this rev?
- **A2 — Isogeny/field constants are correct.** `crypto/crypto-ops-data.c:42-46` carries an
  in-source `TODO: double check these consts`; `fcmp_pp/fcmp_pp_crypto.cpp:261-264`
  `torsion_check_vartime` is self-labeled "unvetted, needs academic review." A wrong constant
  could make leaf encoding map to wrong-but-bijective points → membership proof for a non-existent
  output = inflation, uncatchable by balance. Plan target **T-ISOG**. Open: independent recompute
  of the six constants from the Ed25519↔Wei25519 isogeny parameters.
- **A3 — The C++↔Rust byte-identity holds across the FFI for C̃.** T2's refutation is a byte-trace
  (`rctSigs` pseudoOuts → `fcmp_pp_types.cpp:315` memcpy → `lib.rs` read → `circuit.rs` constraint)
  plus a "rerandomization is G-axis-only" argument. Open: confirm the G-only property on EVERY
  path (incl. batch/prove) and that `incomplete_add_pub` has no equal-x soundness gap that lets
  `c_blind` absorb an H-component.
- **A4 — The unconditional KI subgroup check (`cryptonote_core.cpp:1117`) gates every spent_keys
  insert path.** T-DS's refutation leans on this being complete (rejects all non-prime-order
  points) and running on the same bytes used for the LMDB lookup, on every accept path
  (block/pool/fluffy-batch/reorg). Open: enumerate all paths and confirm.
- **A5 — `n_tree_layers` / tree root passed to the Rust verifier are always the consensus values.**
  `fcmps/lib.rs:762` trusts caller `layers`; `transcript.rs:179` does not bind vector lengths.
  Refutation relies on C++ pinning `layers`=DB height (`get_fcmp_tx_tree_root:114`) and
  `tree`=consensus root. Open: confirm no path lets attacker proof-framing set `layers`.

## 2. Build / bring-up feasibility for any Phase-B dynamic check

All findings to date are **Phase-A static** and require no build. A handful of RESIDUAL-VERIFY
items (T-ISOG constant round-trip; T2 amount-axis isolation of `incomplete_add_pub`) would be
*strengthened* by a local, offline unit harness. Open feasibility questions before any Phase-B:

- **Is a build even in scope?** The safety rules forbid running a node/daemon and any network
  command. A *standalone, offline, isolated* unit/arithmetic harness (no P2P, no chain, no
  daemon) is the only admissible dynamic check, and only if it adds value a static proof cannot.
  Default posture: **prefer static**; Phase-B is opt-in, never a prerequisite for a finding.
- **Toolchain.** FCMP++ pulls Rust crates from monero-oxide @ `0e438aed` as Cargo git deps via
  `src/fcmp_pp/fcmp_pp_rust/`. A dynamic check of the proof crypto needs a Rust toolchain + the
  pinned crates + the C++ build (CMake). Feasibility of reproducing the pinned build offline (no
  network fetch) is **unverified** — Cargo would normally need to fetch the git rev.
- **Minimal harness alternative.** For T-ISOG, the constants can be recomputed in an independent
  CAS (sage/python) with NO Monero build at all — preferred over building the tree. For T2's
  `incomplete_add_pub`, a small Rust unit test against the monero-oxide gadget (if the crate
  builds in isolation) is the minimal path; feasibility unverified.
- **Open:** can the Rust crates be vendored offline for an isolated `cargo test`? Can the relevant
  C++ TUs be compiled standalone? Until answered, all RESIDUAL-VERIFY items are pursued statically.

## 3. beta.2.0-not-frozen / re-validation caveat

- **Consensus is NOT frozen at beta.2.0.** Everything in this directory is anchored to FORK
  `8ed2f782` (`v0.19.0.0-beta.2.0`) and monero-oxide @ `0e438aed` (a Cargo rev that can move).
  Before any final sign-off, **re-confirm the binding chains (esp. T2, T-DS, T-HASHTOPOINT steps
  2–5 of `cross-scheme-spent-set.md`) against the release/RC tag** when it appears.
- **A clean-GO re-pin may become available.** The fork's dev branches carry newer-master rebases
  (e.g. `fcmp++-stage-backup-7-3-26`) whose base ≥ the handbook audit pin, which would erase the
  341-commit drift and upgrade the gate from GO-WITH-CAVEAT to clean GO. Declined for now (unstable
  dev branches, not frozen tags). **Revisit when a beta.3/RC tag with base ≥ the audit pin appears.**
- **341-commit drift line-citation caveat (carried).** For the 68 drifted consensus files, every
  `file:line` must be re-anchored against BASE/FORK at read time; the handbook's *reasoning*
  carries (no consensus rule changed across the drift) but coordinates may have moved.
- **Line numbers in delta docs are FORK-worktree-relative.** `interfaces.md` notes the read
  worktree HEAD is a few commits ahead of the FORK pin (±2 line drift); re-anchor by symbol name
  (stable), not line number.

## 4. Deployment-gating items (NOT consensus inflation, tracked for completeness)

- **Mock mainnet HF17/18 heights.** `hardforks.cpp:77-79` sets mainnet HF17/18 at 2689609/2689610
  ("Mock values for tests"), below the live mainnet tip (~3.66M) and below the top checkpoint
  3661900. On mainnet this is **fail-closed** (a syncing node expects v17 at a deep historical
  v16 block and rejects → cannot sync past the mock height = liveness break), NOT an inflation
  path (A57 = REFUTED). Open only as a deployment/release-gating risk to flag to MRL, not a
  consensus bug. Must be set to real heights before any mainnet release.
- **Stressnet beta-rollback hack** (`blockchain.cpp:422-435`): stressnet-only deployment artifact,
  not a consensus rule. Not in-charter.

## 5. Out-of-charter surface noted but not audited

Per the Carrot scope bound: address derivation, output scanning, view-tags, Janus, wallet
construction guards (`sanity_check()` skip, removed overflow guards), RPC tree-seeding, P2P /
display / cold-signing plumbing. All node-backstopped or non-consensus. Catalogued in
`component-diff.md` (OOC rows); not part of the inflation/double-spend hunt.
