# gaps.md — ranked gaps & scope items from the cross-walk

Ranked. **In-charter actionable gaps** (bear on the inflation/supply verdict) are separated from
**out-of-charter scope items** (real risk, but outside the inflation charter — candidates only if the
charter is widened). Coverage map, not a correctness proof.

## A. In-charter actionable gaps

### G1 — `hardforks / chain_split` — ✅ RESOLVED (2026-06-21, audit A57) — was the only in-charter gap
- **Was:** the audit closed the HF *transition logic* (`A32`/`H21`/`A20`/`A54`/`AA8`) but those cite
  `cryptonote_basic`/`cryptonote_core`, not the `src/hardforks/` data tables — so table-constant
  correctness read as unverified (PARTIAL, sev high).
- **Resolution (A57):** (a) well-formedness is **runtime-enforced** — `HardFork::add_fork`
  (`cryptonote_basic/hardfork.cpp:73-92`) rejects `version==0`, non-strictly-increasing
  version/height/time, and `threshold>100`; the three static tables are strictly monotonic (verified).
  (b) the mainnet schedule is source-pinned, HF16 is corroborated, and the boundaries are checkpoint-pinned —
  FINDINGS §5's independent "last legacy 2,689,607" = HF16 (2,689,608) − 1, all 16 boundaries sit below
  the last hardcoded checkpoint height (68 hardcoded checkpoint heights, each also carrying a difficulty
  checkpoint, last height 3,661,900), and HF_VERSION_* macros are consistent. (c) residual is
  **fail-closed for inflation** — the seeding loop ignores `add_fork`'s return, so a wrong constant →
  silently-dropped row → missing fork → non-supply chain split (checkpoint-caught), never a mint.
- **Outcome:** cell → COVERED; **handbook verdict CONDITIONAL → ADEQUATE**. No remaining in-charter gap.

> **All 25 in-charter cells are now COVERED.** Zero UNCOVERED, zero PARTIAL.

## B. Out-of-charter scope items (NOT audit failures — widen-the-charter candidates)

Ranked by handbook severity. These are *expected* to read as "uncovered by an inflation audit."

### theft / key-compromise (13 cells)
- **G2 — `crypto/theft` (high):** RNG/nonce quality → key recovery — this is **audit AA12** (Tier-3,
  explicitly out-of-charter). Reproduced by the blind map without reading it.
- **G3 — `wallet/theft` (high):** key/seed handling, tx signing, untrusted daemon responses.
- **G4 — device / device_trezor / multisig / gen_multisig / gen_ssl_cert / mnemonics / simplewallet theft
  (med):** HW-wallet signing flow, multisig cosigner kex (= FINDINGS §5 cosigner-theft), seed/key gen.

### rpc / wallet RCE & DoS (19 cells)
- **G5 — `rpc/rpc_wallet_rce_dos` (high):** the primary daemon RPC surface (unauthenticated endpoints,
  `on_pop_blocks` unbounded `nblocks`, bootstrap-daemon forwarding/SSRF, `get_output_distribution`
  amplification). Highest-value out-of-charter target if scope widens.
- **G6 — `wallet` / `device_trezor` / `serialization` (ZMQ json codec) / `blockchain_db` (unbounded
  reads) rpc-DoS (med).**

### privacy (19 cells)
- **G7 — `wallet` / `rpc` / `net` / `crypto` / `simplewallet` privacy (med):** output scanning, decoy
  selection, address handling, tor/i2p, RPC data exposure. (Stealth-address/burning-bug = FINDINGS §5.)

### non-supply consensus liveness — OUT-OF-INFLATION-CHARTER (17 cells)
- **G8 — `serialization/consensus_dos` (med):** no global recursion-depth / total-alloc cap in the
  decode layer (per-alloc bounded by `remaining_bytes`); compensating upstream P2P/RPC blob-size limit
  unconfirmed from this layer.
- **G9 — `ringct/consensus_dos` (med):** verification-cost (multiexp) scales with attacker-chosen
  ring/output counts; bounded by size gates + upstream weight caps.
- **G10 — `p2p` / `cryptonote_protocol` / `checkpoints` / `rpc` consensus_dos & non-supply chain_split
  (med):** eclipse/peerlist exhaustion, sync wedging, DNS-checkpoint trust. Liveness, not supply.

## C. Method sanity check (did the blind+cross-walk reproduce what the audit self-flagged?)

The plan predicted the method should *independently* surface the audit's own out-of-charter set without
having read it during the blind build. It did:
- **multisig → FINDINGS §5** (cosigner theft): reproduced as `multisig` OUT-OF-CHARTER, `F§5=yes`. ✓
- **AA12 RNG/nonce → theft:** reproduced as `crypto/theft` (high) OUT-OF-CHARTER. ✓
- **AA13 difficulty/timestamp → non-supply:** reproduced as `_src-root`/`p2p` OUT-OF-INFLATION-CHARTER. ✓
- **B4 legacy cleartext path:** independently labelled and found COVERED (`A50`/`H46`). ✓

The method is working: the second axis lands on the same scope boundary the audit drew, from the
opposite (component-first, source-blind) direction.

## D. Bidirectional reconciliation

- **(a) Audit elements mapping to NO component (4):** `A17, A45, A48, A49` — intentionally
  component-agnostic meta-arguments (historical-disclosure-analog, composition-completeness,
  negative-control, blind-red-team). **Not** stale/dangling citations; no file to bucket by design.
  No audit element cites a file outside the 27 components (zero stale citations).
- **(b) High-risk handbook cells with NO mapped audit element:** none. Every component with
  inflation/double_spend sev ≥ med maps to many closed elements, and the prior closest hole (`G1`,
  hardforks data-table verification) is now resolved by `A57` and carried above.
