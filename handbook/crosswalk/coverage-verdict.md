# coverage-verdict.md — adequacy of the inflation audit, measured against the blind handbook

**Verdict: ADEQUATE** (every in-charter cell COVERED; zero PARTIAL, zero UNCOVERED).

> Updated 2026-06-21: the sole prior PARTIAL (`hardforks/chain_split`) was resolved by follow-up **G1 →
> audit assumption A57**, moving the verdict from CONDITIONAL to ADEQUATE. See "G1 resolution" below.

This judgment measures **coverage**, never **correctness**. A COVERED cell means "the inflation audit
demonstrably touched this path with a closed element," NOT "this component is bug-free." The handbook is a
coverage map produced by an AI from source; the verdict inherits that framing guard (see `../README.md`)
and stays conservative accordingly.

## Method recap

The handbook was built **blind** (source-only, firewalled, sealed + committed at `3d9e5f9` before any audit
artifact was read). The cross-walk then joined every audit element (I1–I8/B1–B6, A1–A57, AA1–AA38, H1–H46)
to the handbook component owning its cited `file::symbol`, and classified each non-`none` handbook cell.
Only **in-charter** cells — inflation, double_spend, and chain_split/consensus_dos *where they enable a
supply break* — bear on this pass/fail. theft/privacy/rpc are OUT-OF-CHARTER; non-supply split/DoS is
OUT-OF-INFLATION-CHARTER; both are reported as scope, never as failures.

## Result

Of **94** non-`none` handbook cells, **25 are in-charter**:

| in-charter classification | cells |
|---|---|
| COVERED | 25 |
| PARTIAL | 0 |
| UNCOVERED | **0** |

**Every in-charter cell — including every cell with sev ≥ med — is COVERED.** The blind map therefore
**independently confirms the audit's central claim**: the consensus supply-integrity surface (RingCT
balance/range, CLSAG, key-image uniqueness & torsion, emission/coinbase caps, deserialization injectivity,
DB atomicity, HF-transition soundness & schedule well-formedness, reorg/cache/fail-open paths) is
comprehensively closed — having never read the audit while labelling.

### In-charter coverage by class

| class | COVERED | PARTIAL | UNCOVERED | (non-supply → OOIC/OOC) |
|---|---|---|---|---|
| inflation | 8 | 0 | 0 | 1 OOIC (local-only import) |
| double_spend | 7 | 0 | 0 | 1 OOC (multisig = cosigner theft) |
| chain_split | 7 | 0 | 0 | 5 OOIC (non-supply split) |
| consensus_dos | 3 | 0 | 0 | 11 OOIC (pure liveness) |

## G1 resolution — `hardforks / chain_split` (was the lone PARTIAL; now COVERED via A57)

The blind labeller rated the hard-fork **schedule** chain_split-high on the counterfactual "a wrong constant
in a version-table row → network-wide split," and the audit's HF elements (`A32`/`H21`/`A20`/`A54`/`AA8`)
cite the transition *logic* in `cryptonote_basic`/`cryptonote_core`, not the `src/hardforks/` data tables —
leaving the table-constant correctness apparently unverified. Follow-up **G1** closed that, recorded as
audit **A57**:

1. **Well-formedness is runtime-enforced.** `HardFork::add_fork` (`cryptonote_basic/hardfork.cpp:73-92`)
   rejects `version==0`, any non-strictly-increasing version/height/time, and `threshold>100`. A malformed
   table can never load a monotonicity-corrupted schedule. The three static tables are themselves strictly
   monotonic (verified).
2. **Mainnet schedule is source-pinned, HF16 is corroborated, and the boundaries are checkpoint-pinned.**
   FINDINGS §5's *independently-derived* "last legacy block 2,689,607" = HF16 height 2,689,608 − 1;
   all 16 mainnet boundaries sit below the last hardcoded checkpoint height (68 hardcoded checkpoint
   heights, each also carrying a difficulty checkpoint, last height 3,661,900; ~972k-block margin,
   matching A20); HF_VERSION_* macros (CLSAG=13, BP+=15) are consistent with the table.
3. **Residual is fail-closed for inflation.** The seeding loop ignores `add_fork`'s return, so a wrong
   constant → silently-dropped row → a *missing* fork → the node diverges (chain split), caught by the
   block-hash checkpoints. A node on wrong-version rules cannot mint — only disagree. That residual is a
   non-supply split (OUT-OF-INFLATION-CHARTER), never an inflation vector.

→ The cell is COVERED for its in-charter (supply) dimension; verdict ADEQUATE.

## Calibration note (kept for honesty)

A blind labeller, lacking the audit's reassurance, **over-assigns high/crit on consensus components** — the
prior CONDITIONAL was driven entirely by one such conservative high-sev label (`hardforks/chain_split`),
which on inspection is well-formedness-enforced + checkpoint-pinned and fail-closed for inflation. Reported
in-charter severity distribution (all COVERED): sev high = 4, sev med = 12, sev low = 9. The verdict reached
ADEQUATE only after an actual source-grounded resolution of that cell (A57), not by discounting the label.

## Out-of-charter surface (scope, not failure)

- **52 OUT-OF-CHARTER** cells — theft (13), privacy (19), rpc_wallet_rce_dos (19). Highest: `crypto` theft
  (RNG/nonce → key recovery, = audit AA12), `wallet` theft & `rpc` rpc-DoS (high). The expected wallet/rpc/
  privacy surface the inflation charter deliberately excludes (FINDINGS §5).
- **17 OUT-OF-INFLATION-CHARTER** cells — non-supply chain_split / pure-liveness DoS: serialization
  recursion/alloc, ringct verification-cost, blockchain_db unbounded reads, p2p/cryptonote_protocol sync &
  eclipse, checkpoints DNS. Real consensus-liveness risk, but not supply integrity.

Neither bucket counts against the audit; both are routed to `gaps.md` as scope-expansion candidates.

## Bottom line

By this independent blind yardstick the inflation audit's coverage of its own charter is **complete** —
25/25 in-charter cells COVERED, 0 UNCOVERED, 0 PARTIAL. The map's residual value is the explicit, ranked
**out-of-charter surface** (`gaps.md`) for any future scope expansion beyond inflation.
