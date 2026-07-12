# FCMP++ Stage Follow-up — Final Status

**The canonical frozen summary of record** for the FCMP++ **stage** re-audit — a delta-focused
inflation/double-spend review of the `fcmp++-stage` tip against its master merge-base, run as **two
independent blind model passes over one immutable factual packet, then reconciled.** This is the
stage counterpart to the beta result in [`../fcmp-audit/FINAL-STATUS.md`](../fcmp-audit/FINAL-STATUS.md);
it does not restate the beta target reasoning, which it inherits and revalidates.

## Summary

**Two independent blind passes agree: no inflation/double-spend candidate at the frozen stage tip.
Every prior beta target is closed at stage, with the single external cryptographic-soundness item
(`B-OXIDE-SOUND-CORE`) carried forward unchanged and still open.**

Both passes — one by Claude (Opus), one by Codex (`gpt-5.6-sol`) — independently classified the
293-file stage delta, revalidated the nine prior beta target families, generated fresh hypotheses
under a shared surface checklist, and sealed. Reconciliation found **independent agreement on the
negative**: all nine prior families `refuted` at stage (plus the designed-out cross-scheme
spent-set `closed-negative`); the sole non-closed item across the whole audit is the external
per-proof ZK soundness of the off-tree proof crypto — **an evidence limit, not a stage-introduced
weakness and not a forgery finding.** Neither pass raised a safety gate.

## Methodology

- **100% AI-executed**, human-directed on scope/priorities only, per the workspace charter
  ([`../README.md`](../README.md)). **Static-only** — no build, no execution against any network
  (mainnet/testnet/stagenet/stressnet), no PoC — ever.
- **Two independent passes over one factual packet.** A single immutable input packet (opaque
  Phase-A substrate + a withheld Phase-B semantic layer) was generated deterministically. Each pass
  ran object-blind through Phase A (scope classification, provenance, fresh hypotheses — no beta
  reasoning readable), checkpointed, then unblinded for Phase B (revalidate the nine prior targets,
  dedup fresh hypotheses, write verdicts), and sealed. The two runs were object-isolated (neither
  run's evidence was reachable from the other's working tree).
- **Reconciliation** imported both sealed runs over their common base via ordinary merges (each
  run's evidence kept byte-identical and immutable) and cross-walked scope, hypotheses, and
  verdicts. Divergences were never averaged: each was resolved by re-reading the sealed source or
  carried as an explicit note.

## Pins

| role | value |
|---|---|
| stage tip (audit subject) | `228b9b7f51c3bb2a16c4c38dbaf847e95db01f81` (`fcmp++-stage`) |
| stage diff BASE (merge-base with master) | `f9fe258d117c3c43f2ad6828218a3cf4e88a0edf` |
| off-tree proof crypto | monero-oxide @ `0e438aed2cce5c0ab8a935916c1a89bb0077f97f` + crypto-bigint @ `78352771` — **byte-identical to beta** (stage `Cargo.lock` unchanged) |
| comparison | Comparison-A = `f9fe258d..228b9b7f`, 293 changed files |

**Caveat:** stage consensus is a frozen *snapshot for this audit*, not a release. monero-oxide is a
movable Cargo rev; because the stage pin is byte-identical to beta here, the beta soundness residual
carries verbatim. Any final sign-off must re-validate against the release/RC tag when one exists.

## Reconciled Target Verdicts

Verdicts are the reconciled status (a mechanism is closed in the merge only if **both** passes
closed it and **neither** raised a candidate). "claude / codex" shows each pass's independent
verdict.

| target | reconciled verdict | claude / codex | note |
|---|---|---|---|
| Cross-scheme spent-set replay (#1) | closed-negative | closed-negative / (implicit via T-DS + fork-boundary hyp.) | designed-out property unchanged at stage |
| T2 balance/commitment binding | refuted | refuted / refuted | pseudo-out bytes bound to a tree-member commitment; cardinality gates |
| T-DS key-image torsion / double-spend | refuted | refuted / refuted | unconditional prime-order check before spent-key insertion |
| T-ISOG isogeny constants | refuted | refuted / refuted | 6/6 constants dep-pinned unchanged; KI-backstopped torsion path |
| T-VERID verification-cache soundness | refuted | refuted / refuted | cache token binds full tx hash + fresh root, minted post-verify |
| T-FAST checkpoint skip | refuted | refuted / refuted | wholesale skip restricted to baked checkpoints; tip always fully verified |
| T-COINBASE reward / transparent commitment | refuted | refuted / refuted | one capped plaintext amount source; deterministic transparent commitment |
| T-CURVETREE-DB tree faithfulness | refuted | refuted / refuted | live/import/migration/rollback share ordered derivation; roots header-bound |
| T-HASHTOPOINT key-image generator selection | refuted | refuted / refuted | one generator per output, fixed by consensus at tree build |
| T-OXIDE-SOUND — FFI / C++↔Rust integration | refuted | refuted / refuted (inline) | n_tree_layers bounded + proof-length-bound + node-authoritative root; fail-closed |
| **T-OXIDE-SOUND — CORE (external per-proof ZK)** | **open (missing-input)** | open / missing-input | dep pins byte-identical to beta; not source-decidable — `B-OXIDE-SOUND-CORE` |

Enum note: the single residual is labelled `open` by one pass and `missing-input` by the other —
both denote "not closable from static source; external proof/audit evidence required." Carried as
`open (missing-input)` without picking one.

## Fresh hypotheses

Neither pass surfaced a **new** attack family the beta pass missed; every fresh hypothesis deduped
onto an existing family or a non-consensus (wallet/device/RPC) surface. The passes reached the same
consensus-critical seams independently — most notably the tx-supplied `n_tree_layers` value crossing
the C++→Rust FFI, which both found bounded and bound to proof length (fail-closed), and the
one-generator-per-output key-image derivation fixed by consensus at tree build. Codex additionally
swept the wallet/construction/cache/device surface (all closed-negative as non-authoritative); Claude
focused its fresh hypotheses on the consensus-critical FFI/serialization/generator anchors.

## Candidate / Safety-Gate Status

**None.** No credible inflation/double-spend candidate in either pass; zero safety gates raised. The
only non-closed item is `B-OXIDE-SOUND-CORE`, a `missing-input` (external evidence), explicitly
**not a bug**.

## Residual Blocker

**`B-OXIDE-SOUND-CORE`** — per-proof ZK soundness of the divisor-dlog gadget composed with
Generalized Bulletproofs + IPA, in the off-tree `monero-oxide`/`crypto-bigint` crates whose stage
pins are **byte-identical to beta**. It cannot be established or refuted by source reading; every
other verdict assumes this verifier is sound. Status: **OPEN — external proof/audit evidence
required**, carried forward verbatim from the beta audit. Full docket:
[`../fcmp-audit/B-OXIDE-SOUND-CORE-resolution.md`](../fcmp-audit/B-OXIDE-SOUND-CORE-resolution.md).
**A known-open community/MRL item, not a discovery of this project; no disclosure action warranted.**

## Confidence & limitations (stated honestly)

- **What makes the agreement strong.** Two architecturally different models, with different
  decompositions and cycle counts, converged on the same negative and the same single residual.
  Decisively, the **Codex pass ran name-blind in Phase A** — without the beta target list it
  independently re-derived, via its fresh hypotheses, mechanisms that map onto the same nine beta
  families. The agreement is therefore not an artifact of a shared target list.
- **What tempers it (recorded, not hidden).**
  1. **Blinding was object-level, not sandboxed.** A sanitized base repo with no beta-reasoning
     objects enforced object-level blindness; the filesystem deny-read was procedural (this host had
     no unprivileged filesystem sandbox), under recorded operator approval. This result must not be
     read as sandbox-grade clean-room separation.
  2. **The Claude pass was object-blind but not name-blind** in Phase A (target family names were
     visible from the design). Treat its target-name attribution as informed-by-the-list; its
     independent signal is its scope classification and fresh hypotheses.
  3. **Reconciliation used a fallback reconciler** (one of the original judging models, after
     unblinding) rather than a neutral third model; no verdict was changed in reconciliation.
  4. **Static-only.** Dynamic/consensus-runtime behavior and the external ZK-soundness core are
     outside what static source review can decide.

## Disclosure Notes

- **No public/live-network execution** was performed (static analysis only).
- **No inflation/double-spend candidate is recorded; no disclosure action is warranted.**
  `B-OXIDE-SOUND-CORE` is a known-open community/MRL cryptographic-soundness item, **not** a
  discovery of this project.
- If later work produces a credible candidate, follow [`../DISCLOSURE.md`](../DISCLOSURE.md) (log a
  `safety-gate`; the human owns disclosure to the Monero Research Lab; no PoC against any network,
  ever).
- This work is **100% AI-executed**; any report or communication arising from it must disclose that
  up front.

## Conclusion

The FCMP++ stage delta introduces no inflation/double-spend mechanism reachable by static review:
two independent blind passes agree that every prior beta target remains closed at the frozen stage
tip, conditional on the same external per-proof soundness assumption (`B-OXIDE-SOUND-CORE`) inherited
unchanged from beta. That assumption is a known-open external item, not a finding of ours. The raw
per-run evidence and the reconciliation working tree are retained privately; this document is the
public summary of record.
