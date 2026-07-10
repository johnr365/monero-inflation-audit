# attack-angles.md - the inflation/double-spend attack-surface backlog

Pinned commit `101e6071…`. **Purpose:** the breadth map. Phase-1 work (H1-H13, ledger A1-A22) closed the
*enumerated per-mechanism* consensus surface (range, balance both-sides, CLSAG equation, key-image subgroup,
version routing, block-money, caching). The META-LEARNING from that phase: every per-mechanism *check* passed;
the real residual risk lives one layer down - in the **primitives, encodings, and interactions I treated as
axioms**. This doc enumerates that next layer as a prioritized backlog so the loop can work it systematically.

**How the loop consumes this:** work Tier 1 top-down; promote each angle to a falsifiable hypothesis in
`hypotheses.md` (with disagreement-pair + reachability + kill criteria), run the standard cycle, record in the
ledger, then mark the angle `closed`/`partial` here. Tier 2 = deeper adversarial edges of already-closed areas.
Tier 3 = axiom-layer / out-of-charter, mapped so they are NOT re-investigated as fresh leads.

**Status legend:** `unmined` (no cycle yet) | `partial` (touched, deeper edges remain) | `closed` (ledger-cited).
**Each angle:** mechanism (HOW it would inflate/double-spend) · invariant · status · priority · suggested recon.

---

## TIER 1 - unmined frontier, direct inflation/double-spend relevance

### AA-UMBRELLA - Consensus object canonicalization before identity/indexing  [I1/I8 · CLOSED (C23, A23) for the inventoried sites · P1]
> **CLOSED Cycle 23 (ledger A23):** inventory done. Key images = canonical (AA1). Other decode-then-byte-identity
> sites are NOT byte-canonicality-vulnerable for inflation: ring members are INTEGER-indexed (key_offsets -> DB
> pubkeys, not attacker bytes); tx_hash is over CANONICAL re-serialization of the parsed struct (not the blob);
> balance `equalKeys` compares RE-ENCODED sums (`addKeys`->`ge_p3_tobytes`); output one-time-key non-uniqueness is
> the known wallet-layer burning bug (A17, out of consensus-supply scope). FORWARD-FLAG -> H15/AA3: tx_hash over
> re-serialization means two distinct wire blobs could map to one txid -> the deserializer-strictness question.
- **The general pattern (human-named, Cycle 21):** wherever consensus DECODES a point/hash/object in one place
  but BYTE-COMPARES or STORES it as an identity/index key elsewhere, a non-canonical encoding (two byte strings
  for one logical object) breaks a uniqueness/identity assumption. AA1 (key images) is the sharpest instance;
  do NOT scope the audit to "only key images." Check every site that treats raw received bytes as identity:
  - key images in `spent_keys` / the per-block dup `scan_table` / `m_spent_key_images` (AA1)
  - output references / key offsets (integer-indexed? or byte-keyed?)
  - transaction hashes vs the parsed object (is tx_hash over canonical re-serialization or the received blob?)
  - commitments / public keys decoded in one place and byte-compared or stored in another (e.g. `equalKeys`)
- This umbrella is the lens for H14 (run the AA1 deep sweep AND a breadth inventory of the other sites).

### AA1 - Key-image byte non-canonicality -> double-spend  [I1/I2 · CLOSED (C23, A23) · P1]
> **CLOSED Cycle 23 (ledger A23, Opus crypto-judged):** key-image encoding is canonical. `ge_frombytes_vartime`
> rejects all 3 non-canonicality sources - y>=p (`crypto-ops.c`:1362-1366, the 19 values), x==0 negative-sign
> (:1415-1416), and torsion is rejected by the A6 subgroup check (KI vs KI+T are distinct points). Every accepted
> KI point has exactly one valid 32-byte encoding, so the raw-byte-keyed spent-set is a faithful identity index;
> no two-encodings-one-point double-spend. Decode gate is hit by both the domain subgroup check and the CLSAG
> precomp, both mandatory for any accepted tx (A8 coverage).
- **Mechanism:** the double-spend set is a BYTE-keyed lookup on the 32-byte key image. If `ge_frombytes_vartime`
  tolerates a non-canonical encoding (`y >= p` reduced mod p; sign-bit ambiguity at x==0; high-bit masking), one
  key-image POINT has two distinct byte strings, both passing the subgroup check (same point) but landing as two
  entries in `spent_keys` -> same output spent twice. (Classic ed25519 non-canonical issue; ref `fe_frombytes`
  historically does not reject `y >= p`.)
- **Recon:** does the consensus path enforce canonical key-image encoding (reject `y >= p` / round-trip re-encode)
  BEFORE `have_tx_keyimg_as_spent` and the subgroup check? `crypto-ops.c::ge_frombytes_vartime`; key-image decode
  in `check_tx_inputs` / `expand_transaction`; any `check_key`/canonical round-trip.

### AA2 - Scalar non-canonicality (s >= l, c1) -> signature/proof malleability  [I3/I8 · CLOSED (C30, A29) · P2]
> **FULLY CLOSED Cycle 30 (ledger A29, Opus crypto-judged):** CLSAG verify applies `sc_check` to EVERY `sig.s[i]`
> AND `sig.c1` (`rctSigs.cpp`:884-886), rejecting any scalar >= l - so the `s` vs `s+l` second-signature
> malleability is REJECTED at verify, not merely benign. The double-spend identity (key image) is a wire field
> independent of every signature scalar (`sig.I` is copied FROM `k_image`; the tx_verification memcmp is
> tautological), so scalar manipulation cannot evade the spent-set. No consensus byte-compare gates on a scalar
> (only on points: balance commitment sums, key images). Parse reads raw 32 bytes (no canonicality) but verify's
> sc_check catches it. Triple-closed. NON-inflation nuance: `c1==0` not explicitly rejected but RO-infeasible.
- **Mechanism:** CLSAG `s_i`/`c1` and BP+ response scalars are prover-supplied. If not reduced/range-checked,
  `s` and `s+l` give identical group ops (l·G=identity) -> a second valid signature with identical key image.
  In Monero double-spend keys on the KEY IMAGE not the txid, so this is primarily *txid malleability* (lower
  direct inflation) - BUT flag any consensus check that byte-compares a scalar, or where a non-reduced scalar
  changes an equation/serialization outcome, or feeds a hash inconsistently.
- **Recon:** `sc_check`/`sc_reduce32` presence on `sig.s`/`c1` in `verRctCLSAGSimple`; BP+ scalar canonicality;
  whether the serializer rejects non-canonical scalars.

### AA3 - Deserialization strictness / canonical blob  [I8 · CLOSED (C24 core A24 + C26 residuals A25) · P1]
> **FULLY CLOSED: core Cycle 24 (A24) + residuals Cycle 26 (A25), Opus-judged.** Core: overlong varints
> rejected (`varint.h`:107), trailing bytes rejected (`serialization.h` eof), malformed RCT-type bytes rejected
> (`rctTypes.h`:339/437); shared deterministic parser admits only canonical blobs (no accept-vs-reject split);
> parse injective (no two-blobs-one-txid malleability). RESIDUALS now RESOLVED (A25): (a) an unknown/out-of-range
> boost::variant TAG for `txin_v`/`txout_target_v` is REJECTED at parse (`variant.h`:96-100 terminal `set_fail`;
> tag = raw 1-byte, regs `cryptonote_basic.h`:641-648) - the analog of the RCT-type whitelist, plus a post-parse
> typeid guard (`blockchain.cpp`:3482, `check_output_types`:961-991); (b) the lax overloads are split-safe -
> `_prefix_from_blob` is txpool-maintenance-only, and `_base_from_blob` parses block/pruned txs UNIFORMLY across
> nodes (deterministic, canonical txid) so trailing-byte tolerance is at most benign relay malleability, not a
> fork (-> NON-inflation note HN3). I8 substantially grounded.
- **Mechanism:** if the tx/block deserializer accepts non-canonical varints (overlong), trailing bytes, duplicate
  or out-of-order fields, or permits type confusion between RCT types, then (a) two byte-blobs encode the "same"
  tx with different txids (malleability) OR (b) a field is parsed differently than what the verifier checks
  (parse-vs-verify), OR (c) one node accepts and another rejects -> consensus split (see AA4) -> double-spend.
- **Recon:** Lens B serialization section - the `BEGIN_SERIALIZE`/`do_serialize` strictness, varint canonical
  decode, trailing-byte rejection, `parse_and_validate_*` round-trip, RCT-type dispatch on a malformed type byte.

### AA4 - Consensus non-determinism -> chain split -> double-spend  [I1 · CLOSED (C27 core A26 + C28 residuals A27) · P1]
> **FULLY CLOSED:** core swept C27 (A26) + 3 residuals closed C28 (A27, Opus-judged, with AA10). Core-path
> non-determinism candidates all non-verdict-affecting or fail CLOSED (mining-template-only sorts; warning-only
> rate check; keyed lookups not iteration; deterministic block-weight median; parallel verRct/ring-sig verifiers
> AND-combine default-false slots -> conservative reject). Future-time rule is the standard self-healing one.
> RESIDUALS now closed (A27): (a) output-key resolution is exact-keyed `MDB_GET_BOTH` + scan_table keyed-access-
> only + offset-ordered vectors + amount-partitioned parallel fetch behind a barrier => pure fn of (tx, DB); (b)
> hf-version is a pure fn of chain history (mainnet thresholds all 0 => height-scheduled; only time() use is the
> non-consensus get_state warning); (c) reorg weight/coins state recomputed from DB per block, A8 set-site moot
> (mempool-only, lock-guarded). NO inflation/non-determinism vector. Divergence sources are all compile-time/
> nettype, not honest-node-on-same-chain.
- **Mechanism:** if two honest nodes can disagree on a block/tx validity, the chain forks; an attacker spends an
  output on each fork (or spends, gets goods from an exchange, then forces a reorg). A persistent split is
  de-facto double-spend/theft. Sources: signed-overflow/UB, uninitialized reads, unordered-container iteration
  affecting outcome, floating point, locale/encoding, platform int width, compiler-dependent evaluation order.
- **Recon:** grep consensus path for `unordered_map/set` whose iteration affects validation; floating point;
  `int`/`size_t` width assumptions; UB-prone arithmetic; any validation depending on node-local non-deterministic
  state. Lens D-adjacent. (Hard to fully close; aim to enumerate candidates + reason about reachability.)

### AA5 - Ring-member / referenced-output validity  [I3 · CLOSED (C29, A28) · P2]
> **FULLY CLOSED Cycle 29 (ledger A28, Opus crypto-judged):** ring-member (pubkey, commitment) pairs are
> DB-sourced atomically (`output_data_t` one row) and `mixRing` is rebuilt from the DB then asserted equal to any
> wire ring (`tx_verification_utils.cpp`:61) - no attacker-supplied commitment. The `output_amounts` DB partition
> by amount makes pre-RCT/RCT type confusion impossible; the `vin.amount!=0` legacy-output spend is sound
> (`zeroCommit(V)` pins the input's value to exactly V via CLSAG commitment-to-zero; known mask cannot move the
> value). Existence hard-fails (size-mismatch reject), count-match prevents uninitialized ring slots, coinbase
> maturity is enforced per ring member. Double-spend = I1. NO inflation vector. Non-inflation residue: HN5 (offset
> prefix-sum overflow), min-age-uses-last-member-height, no cross-input decoy dedup - all privacy/policy/neutral.
- **Mechanism:** can a tx reference (a) a non-existent / not-yet-unlocked output, (b) the same output twice as its
  own decoy, (c) an output of an incompatible amount/type (pre-RCT vs RCT), (d) the commitment of one output
  paired with the key of another? Any gap lets a spend be "proven" against something the signer doesn't own, or
  bypass the amount commitment.
- **Recon:** `scan_outputkeys_for_indexes` / output-existence + maturity; how `mixRing` is assembled from
  key-offsets in `expand_transaction`; dup-output-in-ring handling; amount/type compatibility of ring members.

---

## TIER 2 - deeper adversarial edges of already-closed areas

### AA6 - Mempool-vs-block validation divergence  [I1/I7 · CLOSED (C31, A30) · P2]
> **FULLY CLOSED Cycle 31 (ledger A30, Opus-judged):** the adversarial re-walk of both verification caches found
> no wrongful skip. verID = H(tx_hash ‖ resolved mixring), set only post-ring-sig-verify; a hit skips ONLY the
> ring-sig math - the against-chain double-spend check (`have_tx_keyimg_as_spent` :3488) runs BEFORE the skip
> (:3528) unconditionally, and a reorg re-resolving the ring changes the verID -> re-verify. NIC cache is
> hf_version-keyed (chain-state-independent rules) + HF-invalidated via validate(). Fluffy-completed txs run full
> ver_non_input_consensus + check_tx_inputs at block-add; kept_by_block relaxes only RELAY/POLICY (the one
> consensus skip :3039 is the compiled-checkpoint shortcut A8/A11/A20). NO inflation/double-spend. Non-inflation
> pool-hygiene residue -> HN6 (kept_by_block pool-KI skip + failed-input forgiveness; block-add re-validates).
- **Mechanism:** a tx accepted to the mempool under one check-set but included in a block via a weaker path (or
  vice versa); adversarial construction of a tx that earns a cache-positive it should not. We closed the cache
  "binds the right things"; the deeper question is whether any (tx, chain-state) pair yields a wrongful skip.
- **Recon:** re-walk every set-site of `nic_verified_hf_version` / `input_verification_id` under adversarial tx
  shapes; fluffy-block missing-tx completion; `kept_by_block` relay-method effects.

### AA7 - Cross-mechanism arithmetic interaction at extremes  [I6/I9 · CLOSED (C32, A31) · P3]
> **FULLY CLOSED Cycle 32 (ledger A31, Opus-judged):** the reward/penalty/fee composition and the RingCT balance
> sum stay sound at every boundary. Penalty is a scaled PRODUCT (no underflow); coinbase bounded exact `==
> base_reward+fee` at HF16 with check_outs_overflow first; partial_block_reward legacy-unreachable. The un-guarded
> `base_reward+fee` / `fee_summary+=fee` adds wrap only if a block's fees≈total supply, and the wrap direction is
> always DEFLATIONARY (smaller bound -> under-claim/reject), never mint (sharpens HN1). The balance sum is EC-point
> addition (no integer overflow); value-conservation mod l~2^252 with outputs capped 16 + inputs weight-bounded =>
> ~180-bit margin, no mod-l wrap; txnFee is unbounded-but-balance-bound. NO inflation. Maps to A15/A18/A21/A22.
- **Mechanism:** fee × block-weight-penalty × partial-reward boundary; max-inputs/max-outputs/max-ring extremes;
  the closed checks under valid-but-extreme inputs where two correct checks compose into a gap.
- **Recon:** boundary enumeration at the documented caps; the `partial_block_reward` (HF2-12) branch interplay.

### AA8 - Hard-fork transition window  [I7 · CLOSED (C33 A32) · P3]
> **CLOSED negative (C33, Opus-judged) -> A32.** No inflation/double-spend at any HF boundary. (1) The activation
> block is validated under the NEW rules: `HardFork::add` advances `current_fork_index` via a `height+1` lookahead
> (`hardfork.cpp`:155) so the predecessor block flips the version before the activation block at H_act is processed;
> `handle_block_to_main_chain` captures get_current_version() = new version (`blockchain.cpp`:3937). (2) Carried
> pool txs re-validated at the boundary: `validate(new_hf)` (:4376, under lock, pre-template) re-runs semantic rules;
> block-inclusion check_tx_inputs re-applies input rules unconditionally (A8/A30). (3) The inflation invariants
> (balance/range/coinbase-cap/key-image) are hf-INDEPENDENT - hf-gates only restrict allowed proof TYPE/structural
> limits, never disable value conservation; even a stale-version slip selects an older-but-sound verifier (A16).
> (4) Every mainnet boundary is checkpoint/hash-pinned and none is upcoming (A20). Residual (low, non-mainnet): the
> get_ideal-vs-get_current lag under threshold>0 = the carried A8 set-site residual, moot on mainnet.
- **Mechanism:** a tx valid under hf N included at the N->N+1 boundary block; which `hf_version` each check uses
  at the transition; a rule that changes exactly at the boundary applied to the wrong side.
- **Recon:** `get_current_version`/`get_ideal_version` at transition; check_tx_outputs/semantics gating at the
  exact activation height; the `validate(new_hf)` pool re-sweep timing.

### AA9 - Reorg / alt-chain validation asymmetry  [I1/I9 · CLOSED (C34 A33) · P3]
> **CLOSED negative (Opus-judged, A33):** the alt-block path `handle_alternative_block` (`blockchain.cpp`:1916-2180)
> DEFERS all per-tx value-conservation validation - its only loop over `b.tx_hashes` (:2090-2125) is weight-accounting,
> with no check_tx_inputs / double-spend / ring-sig / RingCT-balance / validate_miner_transaction. But the reorg
> executor `switch_to_alternative_blockchain` (:1147-1267) re-runs the IDENTICAL full gauntlet on every alt block via
> `handle_block_to_main_chain` (:1184; 2-arg overload :2903-2908 = empty pool_supplement -> full path, no suppression
> flag) and rolls back + removes the bad blocks on ANY failure (:1188-1207, Opus-verified). Alt-chain storage is not
> consensus state, so the deferral is sound: no invalid alt block becomes spendable main without full validation.
> Residuals all non-consensus or re-checked at swap: HN2 (alt already_generated_coins over-count, deflationary, capped
> at swap A27c); kept_by_block pool admission = HN6/A30; verID skip recomputed from DB rings (A30); fast_check can't
> match a novel attacker-block hash (A20). Residual = regression-watch (soundness rests on the swap re-validating).
- **Mechanism:** alt-chain code paths weaker than main-chain (we found HN2: already_generated_coins over-count).
  Are there OTHER main-vs-alt asymmetries where the alt path skips/weakens a check, so a malicious alt block that
  later wins a reorg was never fully validated?
- **Recon:** diff `handle_alternative_block` vs `handle_block_to_main_chain` check-for-check.

### AA10 - Lens D systematic control-flow sweep  [all · CLOSED (C27 core A26 + C28 residuals A27) · P2]
> **FULLY CLOSED:** core swept C27 (A26) + residuals closed alongside AA4 C28 (A27, Opus-judged). Fail-open
> candidates on the core validation path all already-closed or non-reachable: PER_BLOCK_CHECKPOINT fast_check
> skip + nic + verID caches = A8/A9/A11/A20; balance re-checked for block txs via ver_non_input_consensus(extra_block_txs)
> `blockchain.cpp`:4061; trailing-byte = A24; release-stripped asserts are OOM/overflow-only. One NON-inflation
> note HN4 (spent-KI lookup fails open on a non-NOTFOUND LMDB error - local-corruption-only). NO inflation vector.
- **Mechanism:** ignored bool returns; debug-only `assert` guarding consensus (we noted the BP+ penalty assert);
  exceptions silently -> success/default; fail-open fallbacks; off-by-one bounds; size_t underflow.
- **Recon:** systematic grep across the consensus path (not just noted spots): `assert(`, ignored returns of
  `verRct*`/`check_*`, `catch(...)` -> true, `return true` fallbacks in `default:`/legacy branches.

---

## TIER 3 - axiom-layer / different-class / out-of-charter (mapped, not re-investigated)

### AA11 - Deep primitive correctness (multiexp, field, Hp)  [I5/I3 · CLOSED (C35 A34) · P3]
> **CLOSED negative (Opus-judged, A34):** no deep-primitive defect flips a consensus accept. Multiexp (only
> straus/pippenger live; bos_coster dead) handles all adversarial edges; BP+ accept = MSM==identity over
> scalarmult8-cleared prime-order points + random batch weight (non-forgeable w/o DL); field decode rejects
> non-canonical encodings, fe_tobytes always reduces, balance equality is injective on canonical bytes;
> hash-to-point x8-cofactor-clears, H is a fixed constant, KI subgroup enforced separately (A6). The one absence
> (no prime-order check on outPk.mask/pseudoOuts) = the known H1/A2/A5 value-free-torsion result (value is in the
> prime-order H-direction, torsion orthogonal). NON-inflation: unmasked hash-to-curve top bits (x8'd), CLSAG ring
> keys not x8'd (DB-sourced A28 + A19), non-constant-time equalKeys (timing only). Trusted-vendored ref10 ed25519;
> closes the consensus-usage exposure (an upstream ed25519 bug is out-of-charter, a global-ecosystem issue).
- Straus/Pippenger edge cases (zero scalars, duplicate/identity points); field carry/reduction; `Hp` prime-order
  output. Mostly "would break honest txs if wrong," but adversarial edge inputs deserve one targeted look.

### AA12 - Signing-nonce / RNG quality  [status: parked-out-of-charter · theft not inflation · P-low]
- Batch-weight `skGen`, signing `alpha`: bias/reuse -> key recovery (theft). Out of strict inflation charter; note.

### AA13 - Difficulty / timestamp / median-time manipulation  [status: parked-out-of-charter · different class (chain-stability/timing) · re-target only]
- Emission is height/supply-bounded, so timing manipulation accelerates toward the same cap, not mint-from-nothing.
  Chain-stability/selfish-mining class. A *re-target* candidate, not core inflation.

### AA14 - Wallet / exchange layer  [OUT OF CHARTER · closed-map A17]
- Burning bug (dup stealth addr), multiple-counting (tx_extra dup), multisig theft. Consensus-supply unaffected.
  Mapped here so they are not re-opened as inflation leads. See ledger A17.

---

## CONFIRMED loop queue (human-approved, Cycle 21) + run-mode
**Run-mode: controlled breadth** - ONE judged hypothesis per cycle (Opus promotes/kills), but allow up to TWO
independent narrow recon sweeps per cycle when they don't depend on each other. Preserve the durable ledger
style; don't serialize obvious grep/recon.

**Queue (work top-down; each becomes a hypothesis H14+):**
1. **H14 / AA1** (+ AA-UMBRELLA): key-image byte canonicality before BOTH the subgroup check AND spent-key
   indexing; plus the umbrella inventory of other decode-then-byte-identity sites. [2 sweeps: deep + breadth]
2. **H15 / AA3**: strict tx/block/RCT deserialization - overlong varints, trailing bytes, malformed RCT type,
   parse-vs-hash. [malleability + consensus-split]
3. **H16 / AA4 + AA10**: consensus non-determinism (fork -> double-spend) PLUS the Lens-D fail-open/control-flow
   sweep (ignored returns, debug-asserts guarding consensus, exceptions->success, fail-open fallbacks). AA10 is
   pulled up from Tier 2 here per human steer: cheap, catches boring bugs that sit next to encoding bugs.
4. **H17 / AA5**: ring-member / referenced-output validity and key/commitment pairing.
5. **H18 / AA2**: scalar canonicality (mostly malleability unless it feeds a consensus identity/hash mismatch).

**Parked:** AA13 (difficulty/timestamp) stays mapped-but-parked - chain-stability/timing, NOT mint-from-nothing;
only in-scope if the charter is deliberately retargeted away from inflation/double-spend. AA12/AA14 mapped-not-worked.
Tier-2 remainder (AA6/AA7/AA8/AA9) after the queue, or pulled up if a cycle surfaces a reason.

## Notes
- AA1/AA3/AA4 share a root theme - **byte-level / encoding / determinism canonicality** - the single biggest
  unmined cluster and the natural Phase-2 spearpoint (analogue of how BP+ was the Phase-1 spearpoint).
- This backlog is the durable expansion of PLAN.md's lenses into a concrete, prioritized queue. Update status
  inline as cycles close angles; promote worked angles to `hypotheses.md` (H14+).

---

## PHASE 4 - EMPIRICAL VALIDATION TRACK (promoted 2026-06-06, human steer)

> **Why this exists.** Phase 1+2 closed the in-charter static frontier clean (26 shapes, A1-A34) but EVERY close was
> reached by *reading and reasoning*. The human chose (triage `AA19` + mode `M1`) to convert the most load-bearing
> reasoning-only closes into **independently COMPUTED** results - a different method on the same claims, not a re-audit.
> The win condition of this phase is a computed REFUTATION (promote to a live hypothesis at once); the expected
> outcome is each close hardening from "reasoned safe" to "computed safe."
>
> **Scope discipline (matches STATE CURSOR scope-steer):** the work here is pure-Python / standalone re-implementation
> of the consensus arithmetic. That is UNBLOCKED read-only audit work - interpreted, builds nothing, no network, no
> exploit. The build-dependent confirmation (link the REAL `bulletproof_plus_VERIFY` / `verRctSemanticsSimple`, run an
> isolated-net node) is **Track B**, charter+toolchain BLOCKED (no cmake; `BLOCKERS.md` 2026-06-06b) - log-and-skip.
>
> **Per-cycle corpus discipline (PLAN Phase 4):** each cycle drops its script in `experiments/<id>/`, a
> control+mutation+target fixture in `fixtures/`, an A-number note in the ledger, and updates the relevant status line.

### AA19 - Torsion-value-free axiom: empirical deepening  [I5/I6 · COMPLETE - all 5 sub-items CLOSED-CONFIRMED (AA19a A35, AA19b A36, AA19c A37, AA19d A38, AA19e A39); 0 refutations · P2 · re-validated A2/A5/A23/A24/A29/A13/A14/A34]
> **TRACK B FAITHFUL-BINARY CONFIRMATION DONE (2026-06-07, ledger A55):** the build-gated real-verifier checks noted on the sub-items below have now been RUN. aa19a/aa19b/aa19d/aa19e were driven through the REAL monero verifiers (verRctSemanticsSimple / verRctNonSemanticsSimple / bulletproof_plus_VERIFY) - 6/6 verdicts match the pure-Python predictions, 0 disagreements (one apparent disagreement on aa19b was a driver-bug, sc_add reduces mod l; corrected -> agrees). aa19c (A37) stays covered by the A24 serialization unit tests (deserializer property, not an rct call). See experiments/trackB/B2-RESULTS.md.
- **Mechanism (what we are trying to break):** the single most load-bearing crypto result and the ONE place a
  consensus check is intentionally absent - there is no prime-order check on `outPk.mask` / `pseudoOuts`. The balance
  equation decodes these via `ge_frombytes_vartime` (which ACCEPTS order-8 torsion). The close (A2/A5/A34) is an
  *orthogonality argument*: value lives in the prime-order H-direction, torsion is an orthogonal order-8 component
  with zero H-coefficient. Never computed. The attack we test: can a torsion component leak into a value-affecting
  computation - handled differently in the balance sum vs the BP+ aggregation - and shift the effective H-coefficient?
- **Status: ACTIVE.** Sub-items below are the QUEUE (mirrored in STATE.md). AA19b is now the lead (AA19a done).
- **AA19a: CLOSED-CONFIRMED (Cycle 37, ledger A35).** Pure-Python ed25519 (`experiments/aa19a-torsion/`) computed
  the torsion-value-free close: 18/18 predictions confirmed - uncancelled torsion -> REJECT (no free value),
  cancelled torsion -> passes but value bit-identical, `8*(C+T)==8*C`, and ZERO DOF in the H-coefficient (the entire
  torsion delta lives in `G_8`; value lives in `G_l`; they never trade). NOT a refutation. Faithful linked-verifier
  confirmation = Track B (build-gated). Fixtures: `fixtures/aa19a-torsion.json` (control/mutation/target).
- **AA19a (lead, H24) - torsion vs value, pure-Python ed25519.** (i) confirm `rct::H` (const bytes
  `8b655970…1f94`) is prime-order: `l*H == O`; (ii) construct a genuine order-8 torsion point `T` (`8*T==O`,
  `4*T!=O`, `l*T!=O`); (iii) reproduce the EXACT consensus balance test - `sum(pseudoOuts) == sum(outPk) + fee*H`
  compared as **re-encoded bytes** (`addKeys` then `ge_p3_tobytes`, the `equalKeys` path) - and show: uncancelled
  torsion -> byte-inequality -> REJECT (no free value); cancelled torsion (same `T` added to one input and one output)
  -> passes, but the prime-order value component is bit-identical; (iv) show BP+'s `scalarmult8` clears torsion so the
  range-proof input is torsion-independent: `8*(C+T) == 8*C`; (v) attempt a torsion-based value shift and demonstrate
  ZERO degrees of freedom in the H-coefficient. **Decisive.**
- **AA19b: CLOSED-CONFIRMED (Cycle 38, ledger A36).** Pure-Python structurally-faithful CLSAG (`experiments/aa19b-clsag-scalar/`)
  computed A29: 14/14 - the `s->s+l` malleability is real (`s·G==(s+l)·G`), sc_check is the exact gate that rejects it,
  and the key image `I=x·Hp(P)` is independent of every signature scalar (2 independent sigs share one `I`; tweaking a
  scalar breaks verify but never changes `I`). NOT a refutation. Fixtures: `fixtures/aa19b-clsag-scalar.json`. Faithful
  linked-verifier (keccak transcript) = Track B (build-gated).
- **AA19c: CLOSED-CONFIRMED (Cycle 39, ledger A37).** Pure-Python decode+varint+tx-(de)serialize (`experiments/aa19c-canonical-encode/`)
  computed A23/A24: 15/15 - point encoding bijective + all 19 `y>=p` reps and `x==0`-neg rejected (lax decoder maps the
  twin `y+p` to one point, so the reject is the gate); overlong varints + trailing bytes rejected; every accepted blob
  is a round-trip fixpoint so distinct objects give distinct txids and no non-canonical alternate joins the accepted set
  (two-blobs-one-txid impossible). NOT a refutation. Fixtures: `fixtures/aa19c-canonical-encode.json`. Faithful
  keccak-txid / real-parser confirmation = Track B (build-gated).
- **AA19d: CLOSED-CONFIRMED (REDUCED-FORM) (Cycle 40, ledger A38).** Pure-Python random-weight/Schwartz-Zippel sweep
  (`experiments/aa19d-bpp-batch/`) computed the batch-combination half of A13/A14: 9/9 over 200k weight draws. Via the
  exact prime-order reduction (`sum w_j·E_j==O` <=> `sum w_j·e_j≡0 mod l`, verified group<=>scalar): valid batch always
  accepts; lone/fixed-masking/full-random invalid all give ZERO false-accepts (bound `<=1/l`); the COUNTERFACTUAL shows
  a predictable weight=1 lets `[a,-a]` cancel (false-accept) while random `skGen()` never does -> local randomness is
  the load-bearing defense; the masking error is verify-time-determined (DL target, proof committed first). NOT a
  refutation. REDUCED-FORM: faithful per-proof `bulletproof_plus_VERIFY` = Track B (build-gated). Fixtures:
  `fixtures/aa19d-bpp-batch.json`.
- **AA19e: CLOSED-CONFIRMED (Cycle 41, ledger A39).** Three INDEPENDENT multiexp algorithms (naive / Straus bitwise /
  Pippenger bucket) in `experiments/aa19e-multiexp-edge/` agree on every edge: 11/11 - empty/zero-scalar/identity-point
  /duplicate/non-reduced-scalar all correct; the `MSM==identity` accept test is faithful (zero-sum->ACCEPT,
  perturbation->REJECT, no algo-specific wrong-accept); field decode rejects non-canonical `y>=p`. NOT a refutation.
  Fixtures: `fixtures/aa19e-multiexp-edge.json`. Faithful ref10 `multiexp.cc` confirmation = Track B (build-gated).
- **AA19 TRACK COMPLETE (Cycle 41):** all 5 empirical items (a-e) computed-confirmed, 0 refutations. The load-bearing
  reasoning-only closes (A2/A5 torsion-value-free, A29 CLSAG scalar, A23/A24 canonical encoding, A13/A14 BP+ batch,
  A34 multiexp/field) are now INDEPENDENTLY COMPUTED (A35-A39). The one remaining empirical gap is the build-gated
  faithful-verifier confirmation (Track B), pre-logged non-stalling. Queue advances to the in-charter CONTINUATION
  (AA22/H29 ..).
- **Suggested recon anchors:** `rctSigs.cpp` balance (`equalKeys`/`addKeys`), `rctOps.cpp` `H`/`scalarmult8`/`hash_to_p3`,
  `crypto-ops.c` `ge_frombytes_vartime`/`sc_check`/`fe_tobytes`, `bulletproofs_plus.cc` MSM==identity (:1097). Cross-ref
  MRL-0005 + Zero-to-Monero balance derivation in `research/papers/`.

### M1 (mode) - empirical Phase 4, applied across AA19a-e  [status: mode-not-angle · method for AA19a-e (all closed)]
- The operating mode for this whole track: build a standalone check, feed it the adversarial inputs the static audit
  *reasoned about* (torsion commitments, `s+l` scalars, non-canonical encodings), confirm the predicted rejection,
  and keep a control+mutation+target fixture. Track A (pure-Python) here; Track B (real verifier + isolated net) is
  charter-blocked (BLOCKERS.md 2026-06-06b).

---

## PHASE 4+ - CONTINUATION QUEUE (in-charter audit residuals, promoted 2026-06-06 to keep the loop fed)

> These are STATIC audit angles promoted from `TRIAGE-new-angles.md` so the loop has work after the AA19a-e empirical
> track. They are genuine un-mined in-charter residuals (cross-checked against the ledger), NOT re-treads of closed
> A-numbers. Each runs as a normal Phase-2-style cycle (Opus judges, Sonnet recon). Work them after AA19a-e, top-down.
> **Before promoting each:** grep `audit/assumption-ledger.md` + `audit/checks-coverage.md` to confirm still unmined.

### AA22 - Raw blob length vs canonical parsed tx weight  [I7/I8 · CLOSED negative (Cycle 42, A40) · P2 · residual of HN3/A24]
- **CLOSED (Cycle 42, ledger A40, Opus over 2 Sonnet sweeps).** No raw-vs-canonical weight discrepancy reaches a
  consensus accept inflationarily: every consensus weight is strict-parsed (raw==canonical, trailing bytes rejected) or
  canonically recomputed; the lax `_base_from_blob` path never sets `blob_size`; under-counting is impossible and the
  reward penalty is deflationary-only; the lone raw-length compare (`check_incoming_block_size`) is a conservative
  pre-parse bound; fee/weight is relay-only. REGRESSION-WATCH: relay-tx pool weight is canonical only because the relay
  parse is strict.
- **Mechanism:** HN3 records block/pruned tx ingest can be trailing-byte tolerant while txid/block hash are computed
  from canonical re-serialization. If ANY consensus-relevant size/weight/fee decision uses the RAW wire blob length
  while validation/hash uses the canonical parsed tx, a padded blob could create accept-vs-reject or fee/weight
  accounting divergence without changing the logical tx. This targets the exact "future raw-length dependency" smell
  HN3 left open - not the generic lax-overload question (that is closed A24/A25).
- **Recon:** tx/block weight calc sources; fee-per-byte admission vs block-add weight; pruned wire-blob accounting;
  fluffy-block reconstruction; any consensus branch using blob size BEFORE canonical reconstruction.

### AA23 - Miner-tx `extra` / merge-mining / nonce consensus coupling  [I8/I9 · CLOSED negative (Cycle 43, A41) · P2 · concrete delta]
- **CLOSED (Cycle 43, ledger A41, Opus over 2 Sonnet sweeps).** No extra/merge-mining/nonce value feeds money: every
  consensus extra-consumer feeds IDENTITY or PoW (zero money); `validate_miner_transaction` reads nothing from extra;
  extra is opaque `std::vector<uint8_t>` via `FIELD(extra)` so the hash is over raw bytes (no parse-split) and
  `parse_tx_extra` is never on the validation path; the MM tag is never verified in consensus (write-only RPC template,
  PoW-only effect); the `2eed71e57` off-by-one is a construction-side helper (22 callers, all build/test). Deepens A17.
- **Mechanism:** miner-tx `extra` should affect identity/PoW commitments but NOT monetary accounting. Duplicate,
  malformed, or differently-parsed `extra` tags (incl. merge-mining / nonce tags) could make nodes derive different
  miner-tx/block semantics while agreeing on outputs, or route a miner tx through weaker structural checks.
- **Why concrete:** `audit/recent-deltas.md` row 9 (`2eed71e57`, off-by-one in `add_extra_nonce_to_tx_extra` length)
  is explicitly logged as un-audited fresh code - exactly Lens E's "audit recent deltas first" premise.
- **Recon:** miner-tx `extra` parsing, duplicate tags, merge-mining tags, tx-pubkey expectations, ignored-vs-rejected
  malformed fields, and whether any parsed `extra` value feeds reward/accounting/validation rather than only identity/PoW.

### AA18 - Coinbase / miner-tx structural edges  [I9 · CLOSED negative (Cycle 44, A42) · P2]
- **CLOSED (Cycle 44, ledger A42, Opus over 2 Sonnet sweeps).** No structural edge routes around the cleartext-output
  accounting or the A18 total bound: output value is always in the outer `tx_out.amount` and summed type-independently
  (no variant hides value); overflow is per-step guarded; RingCT/committed coinbase outputs forbidden (RCTTypeNull);
  no real spending input (vin==1/txin_gen); output types whitelisted (txout_to_tagged_key at HF16); unlock_time + reward
  are EXACT. HF<12 RCT-skip is dead/unreachable. The extra sub-edge is A41. Completes A18/B1 for the structural surface.
- **Mechanism:** A18 bounds the coinbase TOTAL and B1 confirms "no extra coinbase outputs." Surviving structural
  edges: miner-tx output TYPE, `extra`/merge-mining fields, unlock semantics, and whether any coinbase-specific shape
  routes around the normal cleartext-output accounting. (Pairs with AA23 on the `extra` sub-edge.)
- **Recon:** `validate_miner_transaction` / `construct_miner_tx` output structure; coinbase output count + type checks;
  `get_outs_money_amount` over miner_tx; coinbase `unlock_time`.

### AA16 - Deserialization entry-point breadth  [I8/I1 · CLOSED negative (Cycle 45, A43) · P2 · completeness check]
- **CLOSED (Cycle 45, ledger A43, Opus over 2 double-cover Sonnet sweeps).** Breadth complete + split-safe: every
  consensus-feeding decode path is STRICT-before-commit (new tx/block) or NON-GATING lax (scan-table prefetch,
  pruned-sync supplement bound to block tx_hashes, alt-weight re-validated at swap); lax confined to re-parse of
  already-accepted data + pruned-historical sync (A20-gated); no hand-rolled binary_archive / JSON path ingests a
  consensus tx/block (RPC is hex-blob -> strict parse). Extends A24/A25/HN3 to the full surface; pairs with A40.
- **Mechanism:** A24/A25 closed the canonical parser + the lax-overload residual (HN3). Completeness question: does
  EVERY consensus-feeding decode path (P2P relay, `get_blocks.bin` sync, RPC tx submission, txpool load, pruned-block
  reconstruction) either funnel through strict parse OR match HN3's uniform-lax split-safe argument? A path that was
  not mapped, or a raw-blob dependency that makes laxness matter, is the target. Pairs with AA22.
- **Recon:** enumerate all `parse_and_validate_*` / `*_from_blob` call sites; map each to its decode overload; confirm
  any consensus-affecting lax use is deterministic, canonicalized, and does not feed raw blob length/bytes to validation.

### M3 (mode) - Differential vs current master (advance the pin)  [CLOSED negative (Cycle 46, A44) · distinct mode · new point-in-time result]
- **CLOSED (Cycle 46, ledger A44, Opus-run fetch + diff).** Correction to the premise below: the pin `101e60713` is
  NOT 2022-era - it is dated 2026-06-05, i.e. current-master-minus-7-commits (the workspace was set up at recent
  master, version-string v0.18.0.0-1809). The pin..master differential is therefore SMALL: 7 commits to master
  `8e3e85fda` (2026-06-06), ALL non-consensus (DNS UB fix, p2p shutdown ordering, idempotent stop, fish completions,
  tests; only contrib/epee/net + src/p2p + tests + utils/fish touched; consensus-keyword scan = 0 hits). No post-pin
  inflation regression; pin is consensus-equivalent to master. Pin-advance = human decision (BLOCKERS.md 2026-06-06c).
  M3 stays the natural RE-RUN angle as master accrues new commits (re-fetch + diff from 8e3e85fda on a later fire).
- **Mechanism:** the pin was originally assumed to be 2022-era `v0.18.0.0` (corrected above: it is a 2026-06-05
  master snapshot). Diff it against current `master` for consensus-relevant changes; a
  regression introduced AFTER the pin is a live present-day finding the frozen audit structurally cannot see. The only
  queued item that can surface a today-bug.
- **Discipline:** this is a NEW point-in-time result, NOT a re-verification of the pinned audit - state it explicitly
  in LOG/STATE per two-pin discipline. First step is a benign `git -C monero fetch` + `git log/diff` (a normal repo
  read, NOT the forbidden live Monero P2P network); do NOT advance the operational pin without a human note.
- **Recon:** diff `src/ringct/`, `src/cryptonote_core/`, `src/cryptonote_basic/` consensus paths pin..master; triage
  each consensus-relevant delta the way `audit/recent-deltas.md` did for the pre-pin window.

### PHASE 5 - Track B + assurance re-walks (PROMOTED 2026-06-06e, human steer; STATE.md QUEUE H35-H40)
- **TRACK B / H35** [B1 WRITTEN C53 / B2 human-gated build] - B1 done: experiments/trackB/trackb_driver.cpp + BUILD-RUNBOOK.md written (gtest driver calls the real verRctSemanticsSimple/verRctNonSemanticsSimple/bulletproof_plus_VERIFY on the aa19 adversarial inputs; runbook = exact build+run steps + expected-verdict table). HUMAN runs the runbook -> B2 pins the verdicts (A51+). Original spec: build + link the REAL monero verifier and run the
  Phase-4 `fixtures/aa19*.json` adversarial inputs through it to confirm the standalone pure-Python results (A35-A39)
  match the real binary byte-for-byte. B1 = write the C++ driver + fixtures + BUILD-RUNBOOK (loop, write-only); B2 =
  cmake install + build + run (human, BLOCKERS 2026-06-06b/e). Win = a real-vs-Python disagreement; expected = agreement.
- **M2 / H36** [DONE 2026-06-07 -> CLOSED, ledger A56] - differential deserializer fuzzing (pairs with AA16/AA22). Faithful-binary: 6/6 m2.* cases pass against the REAL parse_and_validate_tx_from_blob - canonical round-trip fixed-point + stable txid; overlong-varint/trailing-byte/truncation REJECTED; 20k-iter byte-mutation fuzz found 0 injectivity violations (every accepted blob satisfies tx_to_blob(parse(b))==b). Confirms A23/A24/A37 on the binary. Bounded to a v1 tx shape; v2/RingCT + block blobs left to the static argument. See experiments/M2/M2-RESULTS.md.
- **AA24 / H37, AA25 / H38, AA26 / H39, AA27 / H40** [UNBLOCKED, static, ASSURANCE re-walks] - promoted from reserve as
  productive fill while the Track B build waits on the human; each EXPECTED to confirm pinned results (A8/A11/A20/A30;
  A28/A33; A26/A27/HN4; A16/A25), a computed refutation would be the win. Grep ledger+checks-coverage first per cycle.

### Further reserve (mapped, promote on demand if the loop burns through the above)
- **AA20** [CLOSED negative, Cycle 47, A45] spec-vs-code composition differential - the conservation theorem's 7 clauses
  all map to pinned A-numbers, no unmapped seam (assurance consolidation; covered piecewise by A5/A13/A14/A19/A21/A28/A31/A35);
  **AA26** consensus-critical error-code taxonomy (fail-open in error channels, beyond AA10's idiom sweep) - **CLOSED negative (Cycle 56, A53): no fail-open channel - every accept-path validator's error/exception/missing-data nets to REJECT (check_tx_inputs 0 catches+exceptions propagate, handle_block_to_main_chain 2 catches both reject, scan_outputkeys 6 catches all reject, HN4 DB-error fail-closed); the 3 return-true ACCEPT rows reduce to A51/A30/A47**;
  **AA25** DB-sourced ring-member integrity across prune/reorg/pop (storage lifecycle behind A28) - **CLOSED negative (Cycle 55, A52): ring resolution is exact-key (amount,amount_index) dupsort -> a desync yields a MISSING index (fail-closed reject), never wrong data at a valid index; add/remove exact inverses, pop atomic (1 txn), prune leaves output tables untouched; folds in AA32 + AA30; HN9 (remove_spent_key silent-skip, deflationary)**;
  **AA24** checkpoint/compiled-hash fast-path suppression boundary (assurance re-walk of A8/A11/A20/A30) - **CLOSED negative (Cycle 54, A51): all fast_check suppressions are compiled-hash-gated (attacker-unreachable for a novel block); coinbase cap + KI-dedup run unconditionally; no fresh vector**;
  **AA27** legacy-tx-type residual at HF16 (exception-path audit of version routing) - **CLOSED negative (Cycle 57, A54): the HF16 tip whitelist admits exactly ONE new-tx construction (v2/BP+); every weaker type rejected by a check_tx_outputs hf-gate (even CLSAG by the v16 forbid-BP gate); the 2 exception paths are 2 hash-pinned historical MLSAG txids (fully verified, not a new-tx vector) + the n_unmixable v1 path (= B4/A50). LAST assurance re-walk**;
  **M2** differential deserializer fuzzing (pairs with AA16/AA22, needs Track-B build for the real parser).
  All in `TRIAGE-new-angles.md`. (FCMP++ / Seraphis are fully OUT OF SCOPE - not candidates, not parked.)

## PHASE 6 - DB-FAITHFULNESS cluster + audit self-checks (PROMOTED 2026-06-06, human steer; from TRIAGE-new-angles-v2.md)
**Rationale (the gap this phase targets):** A1-A45 audited the VALIDATION LOGIC (checks run before accept). The one
load-bearing surface only ASSUMED, not audited, is the DB/persistence layer - A28 establishes DB-sourced
`(pubkey, commitment)` pairs are *trusted at verify time*, but never that the database faithfully STORES, COMMITS, and
RETURNS exactly what was validated. Phase 6 audits that assumption directly. These are FRESH in-charter inflation
seams (NOT assurance re-walks); they take priority over the Phase-5 AA24-27 re-walks. Normal Phase-2-style cycles
(Opus judges, Sonnet/Explore recon; grep ledger+checks-coverage first to confirm still-unmined).

### AA28 - Chain-state atomicity at the main-chain commit point  [I1/I3/I9 · CLOSED negative (Cycle 48, A46) · P2 · DB-faithfulness cluster lead]
**STATUS: CLOSED negative (C48, A46).** Block commit is ONE LMDB write txn (`batch_start`->single `batch_stop` commit); `bi_coins`=already_generated_coins is in the SAME txn as outputs+spent-KIs; mid-block throw aborts the whole txn (copy-on-write all-or-nothing). Resolves seed B6. Residual HN7 (in-RAM HardFork skew on commit-failure) = non-inflation, regression-watch.
- **Mechanism:** at block-add the side-effects - output insertion, spent-key-image insertion, tx/block records, and the
  `already_generated_coins` update - must commit as ONE atomic unit. If a crash/exception between sub-writes can leave a
  partial state (outputs/coins credited without the matching spent-KI marker, or vice versa), later validation sees money
  created without a spend = de-facto inflation. A28/A33 reason about the LOGIC; this targets the TRANSACTIONALITY of the
  commit-side-effect set.
- **Why not already closed:** A28/A33 = DB-sourced pairs + reorg re-validation logic; HN4 = LMDB error taxonomy. None
  audits whether the commit boundary wraps ALL side-effects in one mdb txn and ABORTS (not partial-commits) on exception.
- **Recon:** `BlockchainLMDB::add_block` / `add_transaction_data` / output-index writes / spent-KI writes;
  `blockchain.cpp::handle_block_to_main_chain` around `m_db->add_block`; mdb_txn begin/commit/abort scoping; batch-txn
  boundaries; exception/rollback paths. Expected outcome: LMDB single-txn atomicity holds - the WIN is any side-effect
  written outside the block's txn, or an exception path that commits partial.
- **Decision:** PROMOTED 2026-06-06 (lead, Phase 6).

### AA38 - DB-stored consensus object codec vs wire codec  [I8/I3 · CLOSED negative (Cycle 48, A46) · P3 · DB-faithfulness cluster]
**STATUS: CLOSED negative (C48, A46).** Blocks + miner_tx stored RE-SERIALIZED, normal txs as original wire bytes; read-back trusted (no re-hash). SAFE because it reduces to the canonical-strict + injective parse->serialize bijection A24/A37 (migrate_1_2 memcmp guard corroborates). Residual: the GENERAL bijection beyond the A37 sample (mitigated by A24 reject-at-parse).
- **Mechanism:** wire parsing is strict (A43), but LMDB serialization/deserialization can use a different codec/version.
  If a tx/block/output STORED in LMDB rehydrates to a DIFFERENT consensus object than the one originally validated, later
  ring-member resolution, key-image checks, or reorg validation operate on changed meaning - a validated-then-mutated
  output is an inflation seam.
- **Why not already closed:** A43 = network/RPC decode breadth; A28 = DB-sourced pairs trusted at verify time. Neither
  audits the PERSISTENCE codec or the "validated object -> stored -> later re-read as consensus source" round-trip.
- **Recon:** `BlockchainDB`/`BlockchainLMDB` tx/output/block (de)serialization; DB version migrations; re-read-after-add;
  whether the stored hash is recomputed from stored bytes vs trusted; immutability of stored tx blobs. Pairs with AA28.
- **Decision:** PROMOTED 2026-06-06 (DB-faithfulness cluster, runs with AA28).

### AA35 - Duplicate transaction identity across block / pool / DB indices  [I1/I8 · CLOSED negative (Cycle 48, A46) · P3 · DB-faithfulness sharpener]
**STATUS: CLOSED negative (C48, A46).** No in-mem txid dedup set (the tx_exists loop only catches already-committed txids), but a within-block duplicate is blocked by 3 independent DB-layer throws that each abort the atomic txn: TX_EXISTS, KEY_IMAGE_EXISTS, MDB_KEYEXIST on tx_outputs. Resolves seed B5.
- **Mechanism:** double-spend defense is key-image based, but tx IDENTITY still controls cache hits, block tx lookup,
  pool eviction, and output-index insertion. A duplicate tx hash inside a block, or a logical tx indexed twice, could
  insert a tx's outputs into the output index TWICE = extra spendable outputs = inflation (a path KI-uniqueness does not
  guard).
- **Why not already closed:** A23/A24/A37/A43 close parse/hash INJECTIVITY; I1 key images are the spend defense. This
  targets block-level duplicate-tx identity + DB/pool INDEXING side-effects, not canonical encoding.
- **Recon:** duplicate-tx-hash check in a block; tx-existence check before add; miner_tx hash vs normal tx_hashes;
  output-index insertion idempotency; cache keys that use tx hash without KI state. Sharpener for the AA28 cycle.
- **Decision:** PROMOTED 2026-06-06 (folded into the AA28 cluster cycle).

### AA29 - Batch-validation failure aggregation across worker threads  [I1/I5/I6 · CLOSED negative (Cycle 49, A47) · P2 · standalone]
**STATUS: CLOSED negative (C49, A47).** Parallel per-proof verification is FAIL-CLOSED everywhere: results containers default to `false` (unwritten = failed), reduction is a strict AND, and both threadpool exception paths (worker `set_error()` + inline-throw caught at function level) force REJECT. `output_scan_worker` swallows its own catch but is fail-closed via the check_tx_input DB-fallback. Conditional on per-proof verifier correctness (separately closed A19/A29/A13/A14/A34/A38).
- **Mechanism:** per-tx semantic/range/input verifications are parallelized. Does EVERY worker failure reliably
  propagate to the final block verdict - including thrown-and-swallowed exceptions, default `valid[i]` slots, early exit,
  partial-batch failure? A `bool valid=true` default or a lost worker exception lets a bad range-proof/signature slip
  into an accepted block = inflation. Classic validation bug-magnet sitting BELOW the broad A26/A30 non-determinism pass.
- **Why not already closed:** A26 (non-determinism) / A30 (cache binding) are broad; the specific FAILURE-AGGREGATION
  pattern in the parallel verify was never isolated as a cycle.
- **Recon:** `tools::threadpool` / parallel-for call sites in block tx validation; result-vector init values; catch
  blocks in worker bodies; `std::future`/promise handling; the post-`wait()` reduction; any `valid[i]` default.
- **Decision:** PROMOTED 2026-06-06 (standalone Phase 6, P2).

### M4 (mode) - Small-model conservation checker  [mode · CLOSED PASS (Cycle 50, A48) · audit self-check, pure-Python]
**STATUS: CLOSED PASS (C50, A48).** Finite model over `Z_L x Z_8`: all 8 modelled load-bearing checks shown NECESSARY (dropping any one yields an inflation counterexample) AND the full check-set admits ZERO inflation across all 8 attacks. Validates A6/A7/A13/A14/A18/A19/A24/A28/A30/A31/A34/A37/A46. Control bit: the first conservation metric missed double-spend (counted input value by live lookup); fixed with ground-truth consumed_oids - the control caught a flaw in itself. Abstraction, complements (not replaces) Track B.
- Build a standalone finite-model/property checker for the conservation theorem (outputs, spends, pseudoOuts, key
  images, coinbase, reorg, cache skips as abstract state transitions). Mutate ONE load-bearing assumption at a time
  (drop KI subgroup check; stale ring DB row; raw/canonical mismatch; non-atomic commit) and REQUIRE the model to
  produce a counterexample. Validates that the ledger's claimed load-bearing assumptions are actually NECESSARY - a
  negative-control on the audit itself. Complements Track B (Track B = real binary on real fixtures; M4 = model proves
  the assumptions bite). In-charter, builds nothing, no network. **Decision:** PROMOTED 2026-06-06 (mode).

### M6 (mode) - Fresh-model blind red-team  [mode · CLOSED negative (Cycle 51, A49) · anti-anchor, delegated clean-context]
**STATUS: CLOSED negative (C51, A49).** 2 blind clean-context Sonnet red-teamers (charter+pin+DISCLOSURE only, starved of all findings), crypto + consensus vantages, ~34 angles. Opus novelty-diff vs A1-A48: ZERO novel angles - all map to existing coverage (crypto -> A2/A5/A13/A14/A19/A24/A28/A29/A34/A35; consensus -> A8/A16/A18/A20/A30/A31/A33/A41/A43/A46 + HN1/HN2/HN6); 2 crypto "high" angles were red-teamer errors (scalarmult8 cofactor-clearing). Residual: invariant-map B4 (legacy cleartext input summation) still a seed - not tip-reachable (A16), queued for low-yield assurance close.
- A separate session/subagent gets ONLY `DISCLOSURE.md` + the pin + a short charter - NOT FINDINGS/ledger/attack-angles
  - and independently produces a top-20 inflation-angle list. Then diff against A1-A45 and promote ONLY genuinely novel
  misses. The value is anti-anchor independent idea generation (every finding so far is one reasoning lineage); the best
  defense against shared blind spots. Run as a delegated agent with a deliberately starved context. **Decision:**
  PROMOTED 2026-06-06 (mode; run once the DB-faithfulness cluster is underway).

### M7 (mode) - Periodic M3 watcher  [mode · ESTABLISHED (Cycle 52), ongoing · the present-day bug finder]
**STATUS: ESTABLISHED (C52).** Steady-state mode: each fire does a benign `git -C monero fetch origin master`, compares to the last-known master tip, opens a full differential cycle ONLY if new commits touch consensus paths. C52 tick: master == 8e3e85fda (0 new commits since A44/C46), no consensus delta, no cycle. Re-runs on later fires as master advances. Pin 101e60713 stays consensus-equivalent to master (A44).
- Lightweight recurring check: fetch `origin/master`, open a FULL cycle only if new commits touch consensus-relevant
  paths/keywords (else log "no consensus delta" and skip). The highest-yield ONGOING present-day-bug finder once the
  pinned frontier is exhausted - generalizes the one-shot M3/A44 into the loop's steady-state warm mode. Benign repo
  read (NOT live Monero P2P). **Decision:** PROMOTED 2026-06-06 (mode; steady-state after Phase 6).

### Phase-6 triage residue (NOT promoted - folded, thin, or out-of-charter)
- **AA32** (output-index lifecycle) -> FOLDED into AA25/H38 (already queued) - the same prune/reorg/pop family.
- **AA30** (txpool persisted-metadata restart) -> THIN: A30 has block-add re-validate regardless of pool metadata; carry
  only as an AA25/AA28 sub-question, not a separate cycle.
- **AA31** (block-template vs block-add) -> LOW YIELD: block-add is authoritative; fold the constant-checks into AA33.
- **AA33** (consensus constant coherence) / **AA34** (coinbase/input dispatch) / **AA36** (historical-sync inherited
  state) -> cheap P3 ASSURANCE; run only if Phase 6 + Phase 5 cycles go idle.
- **M5** (coverage-normalizer) / **M8** (replay-corpus split) -> housekeeping, zero direct bug yield; later.
- **AA37 / R2 / R3 / R5** -> OUT OF CHARTER for mainnet inflation (nettype drift / chain-stability / wallet-RPC /
  FCMP++-Seraphis). **R4** (compiler/UB consensus split) -> only as a Track-B adjunct if the build exposes a runtime
  disagreement. Full reasoning in `TRIAGE-new-angles-v2.md`.
