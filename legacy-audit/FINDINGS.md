# FINDINGS.md - Monero inflation-bug audit report (negative result + hardening notes)

> **What this file is (read before editing or citing it).** This is a **derived synthesis
> deliverable**, NOT a source of truth. The canonical evidence is `audit/assumption-ledger.md`
> (A-entries); per-invariant HEAD state is `audit/invariant-map.md`; per-hypothesis detail is
> `ideas/hypotheses-phase1.md` / `ideas/hypotheses.md`; hardening detail is
> `audit/hardening-notes.md`; the chronological record is `LOG.md`. **If this file ever
> disagrees with those, they win.** It exists for two consumers nothing else serves: the human
> making the publish / Phase-close decision, and an eventual external reader (MRL / public repo).
> It is **regenerated at synthesis / decision / publish milestones, not maintained per cycle** -
> a routine audit cycle should update the ledger, not this file. Treat any counts here as a
> milestone snapshot to be re-derived from the ledger at the next regeneration.

**Pinned target:** monero `101e607139dd26e1b58006ac1d4b9c86b8c7c418` (`v0.18.0.0-1809`), tip = hard fork 16
(CLSAG + Bulletproofs+). **Audit dates:** 2026-06-05 → 2026-06-07, cycles 1-57 (Phase 1: 1-15; Phase 2: 16-36;
Phase 4 empirical + continuation: 37-47; Phase 5/6 DB-faithfulness + audit self-checks + assurance re-walks: 48-57).
**Conducted by:** AI (Opus 4.8 main loop + Sonnet recon subagents) per the workspace charter. **Status of this report:**
**PHASES 1-6 ALL CLOSED clean negative; the autonomous in-charter audit is COMPLETE - point-in-time, NOT a security clearance.**
**ALL anti-inflation invariant cells (I1-I8, B1-B6) are now positively CONFIRMED (no `?` seeds remain).**
Phase 1 (cycles 1-15) closed the *enumerated per-mechanism* consensus surface (§2-§6). Phase 2 (cycles 16-36)
drilled the axiom layer below the mechanisms - byte/encoding canonicality, consensus determinism, ring/output
validity, scalar canonicality, mempool/block divergence, cross-mechanism arithmetic, the HF-transition window,
reorg/alt-chain asymmetry, and deep crypto primitives - and is **exhausted clean** (§7, ledger A23-A34).
Phase 4 (cycles 37-47, §8) then (a) re-derived the five most load-bearing reasoning-only closes by INDEPENDENT
COMPUTATION (standalone pure-Python ed25519/CLSAG/encoding/multiexp, ledger A35-A39, 0 refutations), (b) closed
four in-charter continuation residuals (raw-blob-length vs canonical weight, miner-tx extra/merge-mining,
coinbase structural edges, deserialization entry-point breadth, A40-A43), (c) ran a present-day differential
against current upstream master (A44, pin is consensus-equivalent), and (d) confirmed the pieces compose to the
MRL-0005 conservation theorem with no unmapped seam (A45).
Phase 5/6 (cycles 48-57, §8b) then audited the surfaces the crypto-focused frontier had only ASSUMED: the LMDB
persistence layer (block-commit atomicity, stored-object round-trip faithfulness, duplicate-tx indexing - A46), the
parallelized per-proof verification (fail-closed worker aggregation - A47), the legacy/cleartext-v1 input path (A50,
the last open invariant cell B4), and four belt-and-suspenders assurance re-walks (checkpoint fast-path, DB ring-member
lifecycle, error-code taxonomy, version-routing - A51-A54). It also ran two AUDIT SELF-CHECKS: a finite-model
conservation checker proving each load-bearing invariant is NECESSARY and jointly SUFFICIENT (A48), and a blind
anti-anchor red-team (two clean-context enumerations found ZERO angles outside the existing coverage, A49). A faithful
real-verifier confirmation harness (Track B) is written and awaiting a human-run build. **~40 distinct inflation/
double-spend shapes investigated (ledger A1-A54) across Phases 1-6, plus 2 audit self-checks, 0 live bugs, 0
refutations; every anti-inflation invariant cell (I1-I8, B1-B6) positively confirmed.** This is a point-in-time clean negative
for the *audited surface at the pinned commit*, NOT a proof of Monero's correctness and NOT a security clearance.
The final negative-result determination and any Phase close / publish action are HUMAN-GATED (see
`publishing-work.md` §0). Not a disclosure - there is no live bug to disclose at this stage.

This report is the capstone of a systematic search for an inflation / counterfeiting / double-spend
bug in Monero consensus. The headline result is a **clean negative with affirmative soundness**: across
every consensus surface we enumerated, the anti-inflation invariants hold, and in the high-value areas we
went beyond "no bug found" to positively confirm the property the soundness proofs require is present.
Several **non-inflation** defense-in-depth observations (HN1-HN9) are recorded for possible upstream hardening.

The single source of truth for evidence is `audit/assumption-ledger.md` (entries A1-A54); each finding
below cites it. Per-hypothesis detail for the closed H1-H13 is in `ideas/hypotheses-phase1.md`; the
Phase-2 H14-H23 + Phase-4 H24-H34 + Phase-5/6 H35-H46 detail is in `ideas/hypotheses.md`; Phase-4/5/6 scripts/fixtures
are in `experiments/` + `fixtures/` (incl. `experiments/M4-conservation-model/` and the Track B driver/runbook in
`experiments/trackB/`). Lab notebook: `LOG.md`.

---

## 1. Scope and method

**Goal (charter):** find a way to create XMR from nothing, or spend one output more than once
(de-facto inflation), to responsibly disclose to the Monero Research Lab. Discovery is success;
exploitation is out of scope.

**In scope:** the *consensus* transaction- and block-validation path - range proofs, the balance
equation, ring signatures, key-image / double-spend handling, version routing, verification caching,
and block-level money (coinbase / emission / fees).

**Out of scope (and why):** wallet-layer and exchange-accounting issues (e.g. the 2018 burning bug and
the 2018 multiple-counting bug) do not affect coin supply at consensus; the multisig signing protocol
and stealth-address derivation are off-chain (consensus sees only the final signature / an opaque output
key). See §5.

**Method - five systematic lenses (PLAN.md), Opus judgment over Sonnet recon:**
- ranked falsifiable hypotheses (H1-H13), each with an explicit kill criterion;
- **Lens E** recency / git-delta (audit recently-changed consensus code first);
- **Lens F** spec-vs-code differential against the primary papers (BP+ 2020/735, CLSAG 2019/654, MRL-0005)
  and the BP+ / CLSAG implementation audits;
- version-routing coverage grid (`audit/checks-coverage.md`);
- the historical-disclosure idiom pass (map each shipped Monero bug to an invariant, hunt a live analog).
All work was read-only. Cryptographic and "close it" judgments were made by the Opus main loop; Sonnet/
Explore subagents only gathered evidence (tagged as such).

---

## 2. Anti-inflation invariants - final status

| # | Invariant | Status | Evidence |
|---|---|---|---|
| I1 | Every input key image unique (no double-spend) | **confirmed** | A6/A8/A9 (H7/H8/H6), A19 (CLSAG binds I) |
| I2 | Key image in prime-order subgroup (torsion-free) | **confirmed** | A6 `check_tx_inputs_keyimages_domain` `l·KI==O`, load-bearing (A7); coverage A8 |
| I3 | Spend authorization: signer owns a ring member; output exists & mature | **confirmed** | A19 (CLSAG soundness), ring-member-exists + maturity in checks-coverage §A |
| I4 | Every amount commitment well-formed | **confirmed** | A1 (V rebuilt from outPk), A15 (count binding) |
| I5 | Every hidden output amount in `[0, 2^64)` (range proof) | **confirmed** | A13 (BP+ transcript sound), A14 (batch sound), A15 (M-padding tight) |
| I6 | Balance: `sum(pseudoOut) = sum(outPk) + fee·H` | **confirmed** | A1 (binds same commitments), A5 (torsion-robust) |
| I7 | Version/type cannot route around I1-I6 | **confirmed** | A16 (only BP+ at tip; balance unconditional; legacy types checkpoint-gated) |
| I8 | Parsed bytes == verified object (parse == verified) | **confirmed** | A1/A3 (V not on wire), A10 (h2d wallet-only), A15 (V-provenance) |
| I9 | Block-level money conservation (coinbase ≤ reward+fees; exact emission) | **confirmed** | A18 (strict bound, capped emission, weight-penalty only reduces) |

All nine hold for the live CLSAG/BP+ path. No invariant is left in an open/unproven state. Phase 5/6 further
strengthened these at the persistence/execution layer and closed the last `?` cell: I3 extended read-side → write-side
(A46 atomic commit + faithful round-trip; A52 ring-member integrity across prune/reorg/pop), I5 parallel-verify shown
fail-closed (A47), and the legacy/cleartext-v1 path (the former seed B4) confirmed non-tip-reachable (A50). The
canonical per-invariant HEAD state (incl. the block-boundary cells B1-B6, all now confirmed) is `audit/invariant-map.md`.

---

## 3. Hypotheses - what was tried and ruled out

Phase 1 closed **14 distinct inflation/double-spend shapes** across the 13 ranked hypotheses H1-H13
(ledger A1-A22), 0 live bugs. Cite = ledger entry. (Shape count = the per-cycle `LOG.md` tally; it
exceeds the hypothesis count because two hypotheses each had a follow-up sub-stage closed in a later
cycle - see the note under the table. Combined with Phase 2's 12 shapes in §7, this is the headline 26.)

| H | Shape (disagreement pair) | Verdict | Cite |
|---|---|---|---|
| H1 | Transcript point-malleability / torsion on `outPk.mask` (Frozen-Heart) | killed - torsion value-free; transcript binds (C10) | A2,A5,A13 |
| H2 | Range proof vs balance: different commitments | closed by construction - `V` rebuilt from `outPk`, not on wire | A1,A3 |
| H3 | Single-vs-batch BP+ verification divergence | closed - per-proof independent random weights, Schwartz-Zippel sound | A14 |
| H4 | M-padding / aggregation-cap off-by-one | closed - double-sided `M/2<V≤M` guard; padded slots carry no commitment | A15 |
| H5 | Version routing skips a range/balance check | closed - only BP+ at tip; balance unconditional; legacy checkpoint-gated | A16 |
| H6 | verID cache skips ring-sig verification | closed - ID binds tx_hash + resolved ring, recomputed live | A9 |
| H7 | Key-image torsion → double-spend (2017 class) | closed - explicit `l·KI==O` check, all types, load-bearing | A6,A7 |
| H8 | KI-check coverage: cache/fast-path bypass | closed - set post-verify only; HF-transition revalidation backstop | A8 |
| H9 | Amount-decode (`h2d`) fallibility → inflation | closed - `h2d` is wallet-only; `ecdhInfo` outside consensus | A10 |
| H10 | Recently-removed consensus rules left a gap | closed - all 3 redundant / wallet-local / strictly-safer | A11 |
| H11 | Bulk `are_key_images_spent` diverges from per-KI gate | closed - batch path is RPC-only; consensus gate untouched | A12 |
| H12 | Block-level money arithmetic (emission/fee/overflow) | closed - bound strict; emission capped; fee-overflow unreachable (supply<2^64) | A18 |
| H13 | CLSAG verification-equation soundness (forgery/KI binding) | closed - binds full ring + I + D + C_offset + message; D cofactor-cleared | A19 |

(H1 and H2 are listed once though each had a transcript residual / weakened stage closed in a later cycle.)

**A note on the one historical consensus-inflation idiom.** Monero's only shipped consensus inflation bug
of the relevant class - the 2017 key-image torsion double-spend - maps exactly to H7. We rediscovered the
requirement independently before reading the disclosure, and confirmed its fix
(`check_tx_inputs_keyimages_domain`, `l·KI==identity`) is present, applies to every input of every type
with no hard-fork gate, and is load-bearing (the ring signature does not self-enforce it). See A6/A7/A17.

---

## 4. Hardening observations (NON-inflation; candidates to report upstream)

Six defense-in-depth observations (HN1-HN6) were recorded across the audit. All are **not exploitable**
(each is unreachable, deterministic, or backstopped by an audited-sound invariant) but are cheap hardening
worth raising with MRL. Full detail and the why-not-a-bug analysis for each is in `audit/hardening-notes.md`.

- **HN1 - block fee-sum and coinbase-bound use unguarded uint64 additions.** `fee_summary += fee`
  (`blockchain.cpp`:4260) and `base_reward + fee` (`:1413`) have no explicit overflow guard. Currently
  **unreachable**: the sum of block fees ≤ sum of real inputs consumed ≤ total emitted < 2^64 (guaranteed
  by no-in-block-double-spend + range proofs + emission cap). A one-line `if (fee_summary > UINT64_MAX -
  fee) reject` (mirroring `check_outs_overflow`) would make it self-protecting rather than relying on a
  global economic invariant.
- **HN2 - alt-chain vs main-chain `already_generated_coins` advance differs.** Main chain advances by
  `base_reward` (emission only); the alt-chain path advances by the full coinbase (`base_reward + fees`).
  This **over-counts** → deflationary bias, never inflation, and is deterministic (no fork). Worth
  confirming upstream that the alt-chain over-count is intentional.
- **HN3 - block-tx ingest uses trailing-byte-tolerant parse overloads.** Txs arriving inside a block
  (and pruned txs) are parsed with the lax `parse_and_validate_tx_base_from_blob` / `serialize_noeof`
  (no EOF check; trailing bytes accepted), while only the mempool new-tx path enforces strict EOF. **Not a
  bug:** every node runs the same lax code (deterministic, no accept/reject split), and txid/block-hash are
  taken over the canonical re-serialization (A23), so trailing bytes can't change identity - at most two
  wire encodings map to one block hash (benign relay dup). Enforcing EOF on the block path (or
  strip-and-recanonicalize on ingest) removes the strict/lax asymmetry. See A24/HN3.
- **HN4 - spent-key-image lookup fails OPEN on a non-NOTFOUND LMDB error.** `has_key_image`
  (`db_lmdb.cpp`:3548) maps *any* non-zero `mdb_cursor_get` return - not just `MDB_NOTFOUND` but a genuine
  error (`MDB_CORRUPTED`, `EINVAL`, …) - to "key image NOT spent", which on an already-spent KI would admit a
  double-spend. **Not a bug (not remotely reachable):** a healthy DB returns only found / NOTFOUND; a real
  error needs local corruption/OOM - a local, non-network-inducible, non-consensus-propagated condition.
  Failing **closed** on "cannot determine" (reject/abort rather than "unspent") would close the gap. See A26/HN4.
- **HN5 - ring key-offset prefix-sum has no uint64 overflow guard.** `relative_output_offsets_to_absolute`
  (`cryptonote_format_utils.cpp`:1520) builds absolute output indices via an unchecked running sum
  `res[i] += res[i-1]`; a crafted offset list can wrap it. **Not a bug:** the wrap is deterministic
  (no fork) and any wrapped index still hits the existence check (resolves to a real on-chain output or the
  tx is rejected); the attacker must still produce a valid CLSAG + unique key image, so it can't forge a
  spend or inflate - at most an odd decoy-selection edge. Rejecting a decreasing running sum removes it.
  See A28/HN5.
- **HN6 - `kept_by_block` skips pool-level key-image checks and forgives failed input verification.** A tx
  flagged `kept_by_block` (e.g. returning to the pool after a reorg) skips the pool KI-already-spent check
  (`tx_pool.cpp`:207, with an upstream `// TODO: Investigate why not?`) and, if `check_tx_inputs` fails, is
  pooled anyway as `m_verifivation_impossible`. **Not a bug:** these relaxations are pool-level only; when
  the tx is later mined, `handle_block_to_main_chain` runs the full 3-arg `check_tx_inputs` + the chain
  double-spend check and `add_block` throws `KEY_IMAGE_EXISTS` on any in-block duplicate - so nothing
  invalid reaches consensus. Re-checking KIs even for `kept_by_block` (or documenting why it's safe) closes
  the TODO. See A30/HN6.

---

## 5. Coverage boundaries - what was deliberately NOT deep-audited

For completeness and so future work knows the edges:
- **Multisig signing path** (`proveRctMG` / N-of-M key aggregation, partial signatures): off-chain. At
  consensus a multisig tx is byte-indistinguishable from a single-signer tx and is verified by the same
  CLSAG/MLSAG verifier already audited (A19). A multisig flaw is a theft-between-cosigners (wallet) issue,
  not network inflation.
- **Stealth-address / one-time output-key derivation** (`P = H_s(rA)G + B`): sender/receiver-side.
  Consensus treats the output key as an opaque point and does not validate its derivation. The known issue
  here (duplicate stealth addresses, the 2018 burning bug) is wallet-layer and does not affect supply.
- **Legacy MLSAG range/ring types (RCTTypeFull/Simple/Bulletproof/Bulletproof2/CLSAG, types 1-5)**: forbidden
  for new transactions since the relevant hard forks; reachable only when syncing historical blocks. Their
  verifiers (Borromean range, MLSAG balance-in-last-row) were inventoried but not differentially re-proven
  against MRL-0005, because they are **verifiably unreachable** for new inflation (A20): the last legacy-
  permitted height is **2,689,607** (CLSAG, banned at HF16), while two *independent* protections each cover
  the full legacy range with ~1M blocks of margin - the compiled hash-of-hashes pins every block up to height
  **3,661,823** (no tx substitution), and the last hardcoded checkpoint at **3,661,900** plus
  `is_alternative_block_allowed` blocks any deep reorg to a legacy-era height. No attacker-chosen legacy block
  can ever be accepted, so legacy-verifier soundness is moot for inflation.
- **`tx_extra` / non-money serialization edges**: a parse-vs-verify desync here is a node-disagreement /
  relay concern, not money creation; out of the inflation charter.

If a future cycle wants 100% closure rather than "consensus-inflation closure," the highest-value remaining
items are a differential of the legacy MLSAG balance-in-last-row construction and a pass over the multisig
aggregation - both low expected yield for *inflation* specifically.

---

## 7. Phase 2 - axiom-layer frontier (cycles 16-35): exhausted clean negative

Phase 1 closed the *per-mechanism* checks; its meta-learning was that the residual risk lives one layer down,
in the **primitives, encodings, and interactions treated as axioms**. Phase 2 enumerated that layer as a
prioritized backlog (`ideas/attack-angles.md`) and worked it top-down, one Opus-judged hypothesis per cycle
with two differently-framed Sonnet recon sweeps each (coverage-proof discipline; Opus owns every absence/close
verdict). **Twelve further inflation/double-spend shapes** (ledger A23-A34) were investigated and closed,
**0 live bugs** - the ten ranked hypotheses H14-H23 below, with H15 (A24/A25) and H16 (A26/A27) each
spanning two ledger entries. With Phase 1's 14 shapes (§3), this is the headline 26:

| H | Angle (shape) | Verdict | Cite |
|---|---|---|---|
| H14 | Key-image byte non-canonicality → double-spend (decode vs spent-set identity) | closed - `ge_frombytes_vartime` rejects all non-canonical encodings; every accepted KI has one byte form | A23 |
| H15 | Deserialization strictness / canonical blob (overlong varint, trailing bytes, RCT-type, variant tag) | closed - shared deterministic parser admits only canonical blobs; parse injective; variant tag whitelisted | A24,A25 |
| H16 | Consensus non-determinism → fork → double-spend (+ Lens-D fail-open sweep) | closed - output-resolution / hf-version / reorg-state all pure fns of chain data; no reachable fail-open | A26,A27 |
| H17 | Ring-member / referenced-output validity + key/commitment pairing | closed - (pubkey,commitment) DB-sourced atomically, `mixRing==`DB asserted; no type confusion; existence/maturity hard-enforced | A28 |
| H18 | Scalar non-canonicality (`s≥l`, `c1`) → signature/proof malleability | closed - `sc_check` on every CLSAG scalar at verify; double-spend identity independent of all sig scalars | A29 |
| H19 | Mempool-vs-block validation divergence (cache wrongful skip) | closed - caches bind the right object + set post-verify; double-spend check un-skippable; fluffy/kept_by_block re-validate at block-add | A30 |
| H20 | Cross-mechanism arithmetic interaction at extremes (reward/penalty/fee/balance) | closed - penalty is a scaled product (no underflow); overflow direction deflationary; balance is EC-point sum with ~180-bit mod-l margin | A31 |
| H21 | Hard-fork transition window (old-rule tx into new-rule block) | closed - activation block validated under NEW rules (`HardFork::add` height+1 lookahead); carried pool txs re-validated; inflation invariants hf-INDEPENDENT | A32 |
| H22 | Reorg / alt-chain validation asymmetry | closed - alt path DEFERS all per-tx validation but the reorg re-runs the IDENTICAL full gauntlet with rollback; alt storage ≠ consensus state | A33 |
| H23 | Deep crypto-primitive correctness (multiexp / field-group / hash-to-point) | closed - no consensus-accept-flipping defect; MSM==identity over scalarmult8-cleared points + random batch weight; canonical/injective encoding; value-free torsion | A34 |

**Frontier status: EXHAUSTED.** Every Tier-1 and Tier-2 angle in the backlog (AA1-AA11) is closed with a ledger
citation. The only un-worked residue is Tier-3, all out-of-charter for *inflation*: AA12 (RNG/nonce → key
recovery = theft), AA13 (difficulty/timestamp → chain-stability, accelerates toward the same emission cap, not
mint-from-nothing), AA14 (wallet/exchange: burning bug, tx_extra dup, multisig theft → consensus-supply
unaffected, mapped to A17). Blockchain pruning was considered and mapped (a sync-time concern gated by the
hash-of-hashes / checkpoint commitments A20 and pool_supplement re-validation A30), not a tip-validation mint
vector. **No un-promoted in-charter inflation/double-spend angle remains.**

**Residuals carried as watches (not vectors):** HN1-HN6 (defense-in-depth, `audit/hardening-notes.md`); the A33
alt-add **regression-watch** (alt-path soundness rests on the swap re-validating - a future "trust alt-add"
refactor would open a hole); the A32 `get_ideal`-vs-`get_current` lag (non-mainnet, threshold>0); and the A34
note that an upstream ed25519/ref10 implementation bug would be a global-ecosystem issue, out of this charter's
Monero-consensus scope.

**What this Phase-2 result is and is not.** It is a point-in-time clean negative for the audited consensus
surface at the pinned commit, produced by a structured adversarial search with explicit coverage discipline.
It is NOT a formal proof, NOT a guarantee of absence (a missing check Sonnet never surfaced and Opus never saw
is the structural blind spot named in the methodology), and NOT a security clearance for Monero. The
determination to treat this as a settled negative result, and any Phase-2 close / publication, is a human
decision (`publishing-work.md` §0), deliberately NOT taken by the unattended loop.

---

## 8. Phase 4 - empirical validation, continuation residuals, present-day differential (cycles 37-47)

Phase 2 closed the axiom layer by *reading and reasoning*. Phase 4 (human-steered, cycles 37-47) did three
distinct things the frozen reading-based audit structurally could not, each a different METHOD rather than a
re-audit of closed angles. **Eleven further shapes (H24-H34, ledger A35-A45), 0 live bugs, 0 refutations.**

**8a. Empirical re-derivation (AA19a-e, A35-A39).** The five most load-bearing reasoning-only closes were
converted from "reasoned safe" to "computed safe" by an INDEPENDENT standalone pure-Python implementation
(builds nothing, no network, no exploit; scripts in `experiments/aa19*/`, fixtures in `fixtures/`). Every
computation AGREED with the static close - a computed refutation would have been the phase's win condition; none
occurred.

| H | Empirical check (independent computation) | Result | Cite |
|---|---|---|---|
| H24 | Torsion-vs-value: pure-Python ed25519; build a real order-8 torsion T, run the EXACT balance byte-equality | 18/18 - uncancelled torsion → REJECT, cancelled → value bit-identical, scalarmult8 clears torsion, ZERO H-coeff DOF | A35 |
| H25 | CLSAG scalar canonicality: structurally-faithful sign+verify | 14/14 - `s+l` malleability is real but sc_check is the gate; key image independent of every sig scalar | A36 |
| H26 | Canonical re-encode / balance injectivity | 15/15 - all 19 `y≥p` reps + `x=0`-neg rejected; overlong varint/trailing bytes rejected; accepted blob is a round-trip fixpoint → two-blobs-one-txid impossible | A37 |
| H27 | BP+ batch soundness (reduced-form): random-weight/Schwartz-Zippel | 9/9 over 200k draws - invalid proof non-maskable; predictable weight WOULD let `[a,-a]` cancel, random `skGen()` never does | A38 |
| H28 | Multiexp / field edge: 3 independent algos (naive/Straus/Pippenger) | 11/11 - agree on every edge; `MSM==identity` accept-test faithful; non-canonical field decode rejected | A39 |

**8b. Continuation residuals (A40-A43, static cycles, Opus over double-covered Sonnet sweeps).** H29/AA22
raw-blob-length vs canonical weight (A40): consensus weight is strict-parsed or canonically recomputed, and the
reward penalty is deflationary-only - no under-count mints. H30/AA23 miner-tx extra/merge-mining/nonce (A41):
`extra` is an opaque, hash-committed, size-capped byte blob that feeds only identity/PoW, never money; the
merge-mining tag is never verified in consensus. H31/AA18 coinbase structural edges (A42): every output's value
is in the outer `tx_out.amount` and summed type-independently; RingCT/committed coinbase outputs and real
spending inputs forbidden; unlock_time and reward exact. H32/AA16 deserialization entry-point breadth (A43):
every consensus-feeding decode path is strict-before-commit or non-gating-lax bound by a strict-validated hash;
lax is confined to re-parse-of-accepted + A20-gated historical sync; no hand-rolled/JSON bypass.

**8c. Present-day differential (M3, A44).** A benign read-only `git fetch` showed the pin `101e60713`
(2026-06-05) is 7 commits behind current upstream master `8e3e85fda` (2026-06-06); all 7 are P2P-networking +
tooling + tests (zero consensus files, consensus-keyword scan = 0 hits), so the pin is **consensus-equivalent to
current master** - no post-pin inflation regression. (Pin-advance is a pending human decision, BLOCKERS 2026-06-06c.)

**8d. Composition completeness (AA20, A45).** The RingCT inflation-resistance theorem (MRL-0005 / Zero-to-Monero)
decomposes into 7 clauses (range, input-amount-binding, balance, value-isolation, no-replay, integrity, emission)
and EVERY clause maps to ≥1 pinned A-number with no unmapped seam - the piecewise results compose to the spec's
conservation theorem. The one subtle point (range proofs are on outputs only, not pseudo-outs) is covered
inductively: pseudo-outs are bound by CLSAG to real outputs that were range-proven at their own creation.

**Frontier status after Phase 4: EXHAUSTED clean negative.** The remaining FURTHER-RESERVE angles
(AA24/AA25/AA26/AA27) are assurance re-walks of already-pinned results, not fresh vectors; M2 (differential
deserializer fuzzing) needs the Track-B build (charter/toolchain blocked). A second regression-watch was added in
Phase 4: the A40 relay-tx pool weight is canonical-valued only because the relay parse is strict (a future
relaxation would make raw>canonical). The scope decision after exhaustion is human-gated (BLOCKERS 2026-06-06d;
default = close + periodic M3 re-runs as master accrues commits).

---

## 8b. Phase 5/6 - DB-faithfulness, audit self-checks, assurance re-walks (cycles 48-57)

After the static + empirical frontier was exhausted, Phase 5/6 (human-steered) audited the surfaces the crypto-focused
work had only *assumed*, ran two self-checks on the audit itself, and re-walked the reserve angles. All clean.

**8b.1 DB-faithfulness cluster (H41/AA28+AA38+AA35, A46).** The LMDB persistence layer faithfully stores/commits/returns
what consensus validated. Block commit is ONE atomic write txn - `already_generated_coins` (supply) is written in the
same txn as outputs + spent-key-images, so it cannot commit without its counterpart (resolves seed B6). A within-block
duplicate tx is blocked by 3 independent DB-layer throws (TX_EXISTS, KEY_IMAGE_EXISTS, MDB_KEYEXIST), each aborting the
atomic txn (resolves seed B5). Blocks/miner-tx are stored re-serialized, normal txs as original bytes, read-back trusted -
SAFE because it reduces to the canonical-strict + injective parse↔serialize bijection (A24/A37). Extends A28 read-side → write-side.

**8b.2 Parallel-verify fail-closed (H42/AA29, A47).** The threadpool-parallelized per-proof verification (range, CLSAG/MLSAG,
v1 rings) is fail-closed everywhere: result containers default to `false` (unwritten slot = failed proof), the reduction is
a strict AND, and both threadpool exception paths force REJECT. Conditional on the per-proof verifiers' correctness, which
is separately closed (A13/A14/A19/A29/A34/A38).

**8b.3 Legacy/cleartext-v1 input path (H46/B4-close, A50) - the LAST open invariant cell.** v1 plaintext balance is
v1-gated + strict (`amount_in > amount_out`), both sums overflow-guarded, and a new v1 tx is rejected at the HF16 tip
(`min_tx_version=2`); for v2 the plaintext branch is skipped so a cleartext input amount cannot bypass the commitment
balance. Resolves B4 → **all invariant cells (I1-I8, B1-B6) now confirmed.**

**8b.4 Assurance re-walks (H37-H40 / AA24-27, A51-A54).** Belt-and-suspenders re-walks, all clean: fast-path suppressions
are compiled-hash-gated (attacker-unreachable for a novel block; coinbase cap + KI-dedup never suppressed) (A51); DB
ring-member integrity holds across prune/reorg/pop because resolution is by exact `(amount,index)` key (a desync yields a
MISSING index → fail-closed reject, never wrong-data) (A52); no fail-open error channel - every accept-path error nets to
REJECT (A53); the HF16 version/type whitelist admits exactly one new-tx construction (v2/BP+), every weaker/legacy type
rejected by a hf-gate (A54).

**8b.5 Audit self-checks.** (a) **M4 conservation model (A48):** a pure-Python finite model proves each of the 8 modelled
load-bearing checks is NECESSARY (dropping any one yields an inflation counterexample) AND the full set admits zero
inflation - a negative control that bit (it caught a flaw in its own first metric before certifying). (b) **M6 blind
red-team (A49):** two clean-context subagents, starved of all findings, independently enumerated ~34 inflation angles from
crypto and consensus vantages; the Opus novelty-diff found ZERO angles outside the existing coverage A1-A48 (the two
"high-confidence" crypto angles were red-teamer errors resolved by cofactor-clearing). Strong anti-anchor confirmation.

**8b.6 Track B (faithful real-verifier confirmation) - written, HUMAN-gated.** A standalone C++ driver
(`experiments/trackB/trackb_driver.cpp`) feeds the exact aa19 adversarial inputs to the REAL `verRctSemanticsSimple` /
`verRctNonSemanticsSimple` / `bulletproof_plus_VERIFY`, with a `BUILD-RUNBOOK.md` (the build is the charter hard-limit, so
it is human-run). Running it converts the pure-Python A35-A39 into faithful-binary confirmation. Not yet run.

**Non-inflation observations added in Phase 5/6:** HN7 (in-RAM HardFork-version skew on a commit-failure - fault-induced,
hf-independent invariants → not remotely reachable), HN8 (v2 input `amount` field not zero-enforced - dead-weight, never
compared), HN9 (`remove_spent_key` silently no-ops on a missing key image - fails deflationary, blocks a spend, never a
double-spend). All non-inflation; detail in `audit/hardening-notes.md` / the ledger residual columns.

**Frontier status after Phase 6: the autonomous in-charter audit is COMPLETE.** No unblocked autonomous work remains; the
only open items are the human-gated Track B build (+ M2 deser-fuzzing, which needs that build) and the periodic M7
master-differential watch (re-runs only when upstream master advances past `8e3e85fda` with consensus-touching commits).

---

## 9. Conclusion

Across 57 cycles (Phase 1: 1-15; Phase 2: 16-36; Phase 4: 37-47; Phase 5/6: 48-57) and four systematic lenses plus the
cryptographic core (BP+ range proofs and CLSAG ring signatures) - reading-based in Phases 1-2, INDEPENDENTLY COMPUTED +
present-day-differential'd in Phase 4, then extended in Phase 5/6 to the DB/persistence + parallel-execution layers, a
conservation-necessity model, and an anti-anchor blind red-team - **no inflation, counterfeiting, or
double-spend vulnerability was found** in the pinned Monero consensus code - ~40 distinct inflation/
double-spend shapes (hypotheses H1-H34 + H41/H42/H46, ledger A1-A54) investigated and closed, plus 4 assurance re-walks
(AA24-27) and 2 audit self-checks (M4 necessity/sufficiency, M6 anti-anchor), 0 live bugs, 0 refutations, and every
anti-inflation invariant cell (I1-I8, B1-B6) positively confirmed. The two
pillars of supply integrity - the range proof (no out-of-range / negative amounts)
and the balance equation (outputs + fee = inputs), together with key-image uniqueness + prime-order
enforcement (no double-spend) and the block-level emission cap - are each affirmatively sound on the live
path, and the spec-vs-code differential found the binding the soundness proofs require is actually present
(notably: the BP+ Fiat-Shamir transcript binds `V` before the challenges; CLSAG binds the full ring, both
key images, the pseudo-output, and the transaction message every round).

This is the expected outcome for a mature, audited protocol, and it is a *positive* result for the audit:
the affirmative-soundness map (§2), the closed-hypothesis ledger (§3), the Phase-2 axiom-layer sweep (§7), and
the Phase-4 empirical re-derivation + present-day differential + composition map (§8), and the Phase-5/6 DB-faithfulness
audit + conservation-necessity model + blind red-team (§8b) constitute a reusable basis for future, deeper, or more
capable re-audits - with the standalone scripts (`experiments/aa19*/`, `experiments/M4-conservation-model/`) re-runnable
as executable evidence and the Track B driver (`experiments/trackB/`) ready for faithful-binary confirmation. The
artifacts worth sending upstream are the defense-in-depth hardening notes (HN1-HN9); three regression-watches (A33
alt-add, A40 relay-weight, A51 fast-path-trusts-compiled-hashes) are recorded for internal future-refactor vigilance.
The autonomous in-charter inflation/double-spend frontier is exhausted clean negative and every invariant cell is
confirmed; the two remaining steps are both outside the autonomous loop - the human-run Track B build (faithful-binary
confirmation of A35-A39) and the periodic M7 present-day differential as upstream master advances.
