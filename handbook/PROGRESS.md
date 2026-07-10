# PROGRESS.md — AI Codebase Handbook build ledger

Sole source of truth for the unattended loop. Only the orchestrator writes this file.
Statuses: `todo | in-progress | done | verified | needs-review | blocked`.
A stale `in-progress` (killed iteration) is reclaimable → treat as `todo` and rebuild.

- STAGING_DIR: `$STAGING/`
- Layout: `monero/` (isolated worktree @ pin), `inputs/` (blind-safe), `out/` (handbook pages), `PROGRESS.md`
- Baseline pin: `101e607139dd26e1b58006ac1d4b9c86b8c7c418` (v0.18.0.0-1809-g101e60713)

## Phases
| unit | status | note |
|---|---|---|
| P0 Scaffold | done | ledger+worktree@pin+4 inputs provisioned; preflight PASS (all 6 groups) |
| P1 Blind deep | done | 9/9 breadth (wake-2) + 8/8 annexes (wake-3) done; consensus-symbol-coverage PASS |
| P2 Blind shallow | done | 18/18 shallow pages done @ wake-4; schema+cite+contam PASS. NOTE: P3 citation check must be backtick-agnostic + count-anywhere (deep pages backtick labels, shallow plain) |
| P3 Assemble + seal | done | wake-5; relations/index/component-map/README + all 8 checks; sealed+committed to main. NOTE: authoritative PROGRESS.md stays in STAGING (loop bootstrap reads it); handbook/PROGRESS.md is a committed snapshot |
| P4 Cross-walk | done | wake-6; crosswalk.md matrix: 94 cells, 25 in-charter; follow-up G1/A57 updated matrix to 25 COV/0 PART/0 UNCOV in 906f8b2 |
| P5 Verdict + gaps | done | wake-6; original verdict CONDITIONAL; follow-up G1/A57 resolved hardforks/chain_split and updated verdict to ADEQUATE in 906f8b2 |

## Component pages (27: 26 subdir + _src-root)
### Deep (9 — get breadth page; 8 also get a symbol annex; _src-root has no annex)
| unit | status | note |
|---|---|---|
| components/cryptonote_core.md | done | deep; wake-2; schema+cite+contam PASS |
| components/ringct.md | done | deep; wake-2; schema+cite+contam PASS |
| components/cryptonote_basic.md | done | deep; wake-2; schema+cite+contam PASS |
| components/blockchain_db.md | done | deep; owns src/blockchain_db/** + src/lmdb/**; wake-2; PASS |
| components/serialization.md | done | deep; wake-2; schema+cite+contam PASS |
| components/crypto.md | done | deep; owns src/crypto/** incl crypto/wallet/**; wake-2; PASS |
| components/hardforks.md | done | deep; data-only tables; wake-2; PASS |
| components/checkpoints.md | done | deep; wake-2; PASS (H3 hdr omits 'sev:' prefix, fm authoritative) |
| components/_src-root.md | done | deep; cites cryptonote_config.h MONEY_SUPPLY:54; wake-2; PASS |
### Shallow (18)
| unit | status | note |
|---|---|---|
| components/blockchain_utilities.md | done | wake-4; PASS (plain field labels, not backticked) |
| components/blocks.md | done | wake-4; PASS; all-none (trusted compiled-in blobs) |
| components/common.md | done | wake-4; PASS; varint/dns_utils indirect paths cited |
| components/cryptonote_protocol.md | done | wake-4; PASS; indirect chain_split/dos path to core |
| components/daemon.md | done | wake-4; PASS |
| components/daemonizer.md | done | wake-4; PASS; all-none (OS glue, no attacker bytes) |
| components/debug_utilities.md | done | wake-4; PASS |
| components/device.md | done | wake-4; PASS |
| components/device_trezor.md | done | wake-4; PASS |
| components/gen_multisig.md | done | wake-4; PASS |
| components/gen_ssl_cert.md | done | wake-4; PASS |
| components/mnemonics.md | done | wake-4; PASS |
| components/multisig.md | done | wake-4; PASS |
| components/net.md | done | wake-4; PASS |
| components/p2p.md | done | wake-4; PASS |
| components/rpc.md | done | wake-4; PASS; primary RPC surface |
| components/simplewallet.md | done | wake-4; PASS |
| components/wallet.md | done | wake-4; PASS |

## Deep symbol annexes (8)
| unit | status | note |
|---|---|---|
| deep/cryptonote_core.symbols.md | done | wake-3; all 5 accept-path symbols present; cross-check no contradictions |
| deep/ringct.symbols.md | done | wake-3; verRct*+bp_plus_VERIFY present; H2 token code-grounded innocent |
| deep/cryptonote_basic.symbols.md | done | wake-3; get_block_reward→validate_miner_tx traced |
| deep/blockchain_db.symbols.md | done | wake-3; BlockchainLMDB::add_block both forms; NODUPDATA reject terminus |
| deep/serialization.symbols.md | done | wake-3; parse-boundary, no accept/reject decision (explicit) |
| deep/crypto.symbols.md | done | wake-3; primitives + torsion IS/IS-NOT-enforced row |
| deep/hardforks.symbols.md | done | wake-3; data-only; tables→seed→version-gate chain |
| deep/checkpoints.symbols.md | done | wake-3; REGENERATED with SRC-/DEC- labels (A#/B# collision fixed); clean |

## P3 assemble artifacts + seal gate
| unit | status | note |
|---|---|---|
| relations.md | verified | wake-5; 99 CMake link edges + 148 #include edges, mechanically derived |
| index.md | verified | wake-5; 27-row heatmap projected from front-matter; index parity 27<->27 |
| component-map.json | verified | wake-5; 31 rules; ownership-totality PASS (642 files, 1:1) |
| README.md | verified | wake-5; authored from method/pin only; contamination CLEAN |
| seal+commit | verified | wake-5; imported->repo handbook/; committed to main 3d9e5f9; seal-integrity PASS. P4 gate OPEN |

## Verification checks
| check | status | note |
|---|---|---|
| preflight | verified | pin/clean/input-iso/output-iso/not-tmp/ledger-init all PASS @ wake-1 |
| completeness | verified | wake-5; only lmdb(folded)/_src-root mismatches; _src-root cites cryptonote_config.h |
| ownership-totality | verified | wake-5; 642 files each resolve to exactly 1 component; 0 unmatched/double |
| schema-conformance | verified | wake-5; all 27: 7 risk keys + owned_paths + 11 H2 |
| citation-discipline | verified | wake-5; backtick-agnostic; every non-none H3 has 4 fields; none has non_reachability |
| consensus-symbol-coverage | verified | wake-3/5; all 9 accept-path symbols present in deep annexes |
| contamination-scan | verified | wake-5; all outputs incl assembly; CLEAN (only rct::H2 code-grounded innocent) |
| seal-integrity | verified | wake-5; handbook commit is first; no crosswalk/ commit exists yet |
| crosswalk-soundness | verified | wake-6; 146/150 elements map (4 intentional meta); 0 stale citations; all high-risk cells adjudicated; bidir reconcile in gaps.md §D |

## STATUS
STATUS: COMPLETE — P0-P5 done, 9/9 checks verified. Handbook sealed (3d9e5f9) + cross-walk (acc0910). Follow-up G1 resolved via A57 -> verdict CONDITIONAL->ADEQUATE (2026-06-21).
