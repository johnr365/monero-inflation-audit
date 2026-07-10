# T-OXIDE-SOUND — FCMP++ proof-system soundness (divisor dlog / GBP / shared-i_blind)

**Verdict: PARTIAL KILL — Phase-A static.** The two *integration* strands are **REFUTED**: (b) the
key-image shared-dlog binding cannot decouple (the verifier clones one `i_blind` dlog into both
claims), and (c) the `layers`/tree/length surface is pinned (verifier builds the tape deterministically
from caller-pinned `layers`; C++ pins `n_tree_layers`, tree root, key images; commitment counts are
transcripted; GBP verifiers are fail-closed). The third strand (a) — the **per-proof cryptographic
soundness of the divisor-dlog gadget + generalized-Bulletproofs + IPA** — is the irreducible core that
every other verdict assumes; it **cannot be established by source reading** and is logged as
`B-OXIDE-SOUND-CORE` (needs an MRL/academic soundness cite or the pending formal audit). **No bug
found**; this is a documented residual, the deepest in the audit.

Pins: monero-oxide `0e438aed`.

---

## Risk hypothesis (three strands, from the plan)

(a) divisor-based dlog gadget unsound → membership forgery → spend of a non-existent output =
inflation; (b) the I-blind shared-dlog binding decouples → key image forged independent of proven
`I=Hp(O)` → double-spend; (c) `layers` trusted + commitment lengths not transcripted → proof over a
forged sub-tree verifies → membership bypass. Kill criterion: establish/cite soundness of the
divisor-dlog + GBP + IPA for the exact statement, AND confirm the C++ caller pins
`layers`/`tree`/`key_images`. Partial kills acceptable per strand.

## Strand (b) — shared i_blind dlog: REFUTED (construction-level)

`Fcmp::verify` builds the input openings so that the V-side claim reuses the U-side dlog **by value**:
`i_blind_v_claim = PointWithDlog { dlog: i_blind_u_claim.dlog.clone(), divisor: i_blind_v_divisor,
point: i_blind_V }` (`crypto/fcmps/src/lib.rs:834-839`). The circuit then asserts the two are the same
variable set (`circuit.rs:131-134`, `assert_eq!(i_blind_u.dlog, i_blind_v.dlog)`) and uses one
`i_blind` for both `incomplete_add_pub(I_tilde, i_blind_u, I)` and the `R` term
(`circuit.rs:136-142`). So the key image (`I~`) and the proven `I=Hp(O)` are bound to the **same**
`i_blind`; there is no second variable to malleate. The dlog gadget's documented guarantee —
"reuse won't enable re-interpretation as a distinct discrete logarithm" (`dlog.rs:357-362`) — is what
makes "same variable ⇒ same scalar" hold, which folds the residual of (b) into strand (a).

## Strand (c) — layers / tree / lengths: REFUTED (integration-level)

- The verifier **constructs** the expected tape structure itself from `(inputs.len(), layers)`
  (`lib.rs:776-811`): branch counts, `ipa_rows` padding, and root placement are all derived, not
  taken from the prover. A differently-shaped (forged) sub-tree would need a different `layers`.
- `layers` is caller-pinned: C++ sets it from the DB (`tx_verification_utils.cpp:436`,
  `n_tree_layers == tree_root_for_block_index.second`) and `tree` is the consensus root from
  `get_fcmp_tx_tree_root` (DB-sourced, ref-block-in-chain enforced). A forged sub-tree ⇒ root ≠ pinned
  consensus root ⇒ block-header root binding rejects (this is the already-refuted **T-CURVETREE-DB**).
- Commitment **counts** are transcripted (`generalized-bulletproofs/src/transcript.rs`
  `read_commitments` feeds `digest.update(u64(C))` and `u64(V)`); only the redundant byte-lengths are
  not, and those are fixed by the pinned `layers`/`inputs.len()`. The C++ proof-length check
  (`fcmp_pp_proof_len(n_inputs, n_tree_layers)`, T2 residual c) locks the serialized size.
- The GBP statement builder and verifier are **fail-closed**: `Result<_, AcStatementError>` on
  malformed constraints (`arithmetic_circuit_proof.rs:123-141`) and `Result<(), AcVerifyError>` on
  verification (`:633-638`); errors propagate up through `Fcmp::verify` → `FcmpPlusPlus::verify` →
  C++ reject.

## Strand (a) — divisor-dlog + GBP + IPA soundness: IRREDUCIBLE (not refuted, no bug)

The dlog gadget proves a point's discrete log via Eagen's divisor argument with the dlog "bits"
**deliberately not range-constrained** to `{0,1}` (`dlog.rs:536-537`: "We call this `bit` yet it's
not constrained to being a bit … may be malleated"); soundness instead rests on the divisor
evaluation identity `lhs_eval == rhs_eval` (`dlog.rs:529-554`) over Fiat-Shamir challenge points,
composed with the generalized-Bulletproofs arithmetic-circuit proof and its inner-product argument.

Whether a malicious prover can satisfy that identity for a point that is **not** a true discrete log
(a membership/spend forgery) is the soundness of the published FCMP++ construction (kayabaNerve's
GBP over Eagen divisors). This is a research-level cryptographic question; static source reading can
confirm the gadgets are *wired as intended* (it does — see strands b/c and the consistent-dlog
guarantee) but **cannot** establish or refute soundness. The plan's own kill criterion concedes this:
"Phase-B — N/A for soundness (cannot be tested; reason or cite)."

→ Logged as **`B-OXIDE-SOUND-CORE`** in `BLOCKERS.md` (missing-input / out-of-scope): final
sign-off needs a citation to an MRL/academic soundness proof for the exact statement and/or
completion of the pending FCMP++ cryptography audit (cf. the `torsion_check_vartime` "needs academic
review" item from T-ISOG). **Not** a `safety-gate` — no candidate bug was found; this is the boundary
of what static analysis can close.

### Soundness-literature status (deep-research pass, 2026-06-22 — `research/oxide-soundness-literature.md`)

The blocker is now **pinned**, not fully open. Per strand:
- **Base Bulletproofs (IPA + arithmetic circuit):** formally established + peer-reviewed (Bünz et al.,
  ePrint **2017/1066**, CRYPTO/IEEE S&P 2018; computational WEE/soundness under DL). Citable.
- **Generalized Bulletproofs (the FCMP++ circuit system):** formally argued but **not peer-reviewed**
  (Cypher Stack, Jan 2025) — and that effort *found + fixed a real CWEE provability defect*
  (non-vanishing H-component; generators G,H→G,H,H). So GBP soundness is established only at the level
  of a self-disclaimed community note.
- **Divisor-dlog gadget (strand a core):** construction is Eagen ePrint **2022/596**
  (un-peer-reviewed, honest-verifier soundness only, no special-soundness theorem). A special-soundness
  proof was later supplied (Bassa/Veridise, `13kq/(#E)²`-special-sound) — **but** Cypher Stack's
  **Mar-2025 review (MoneroResearch.info id=258)** found "both minor and **MAJOR** issues … nontrivial
  challenges to validity … address before on-chain deployment." Resolution by beta.2.0/mid-2026 is
  **UNCONFIRMED**.
- **End-to-end composition soundness** (curve-trees + dlog + GBP + SAL, incl. key-image binding): was a
  *funded, uncompleted* CCS milestone (MR !449, Apr 2024); no confirmed completed proof.
- **Audit:** Veridise **VAR_Monero_250407** (Jun 2025) covers crypto components; full findings + any
  in-progress mid-2026 follow-up not pinned.

**Net:** the per-proof soundness this target assumes was, at the last pinned snapshot, a **live
reviewer-flagged concern** (major issues in the divisor-dlog proof) — confirming `B-OXIDE-SOUND-CORE`
is a genuine residual, not a formality. No inflation bug is implied (the gadgets are wired correctly,
strands b/c hold); the open question is the cryptographic soundness of the published construction,
to be discharged by confirming the Mar-2025 issues were resolved + the audit finalized against the
release/RC tag. See `research/oxide-soundness-literature.md` for citations and caveats.

## Conclusion

At the integration layer the proof system is correctly bound (key-image to a single i_blind; tree/
layers/lengths pinned by C++ and the verifier's own deterministic tape; fail-closed verifiers). The
sole un-closed item is the irreducible per-proof ZK soundness, which is assumed by every other
verdict and must be discharged by citation/formal audit rather than code reading. Partial kill: (b)
and (c) refuted; (a) is the documented residual `B-OXIDE-SOUND-CORE`.

## Anchors

- `crypto/fcmps/ec-gadgets/src/dlog.rs:340-376` (dlog gadget contract / consistent-dlog guarantee),
  `:525-554` (divisor identity; bits-not-constrained).
- `crypto/fcmps/src/lib.rs:762-811` (verifier builds tape from pinned `layers`), `:818-854`
  (shared i_blind clone; input openings).
- `crypto/fcmps/src/circuit.rs:131-142` (assert_eq shared dlog; i_blind/key-image binding).
- `crypto/generalized-bulletproofs/src/arithmetic_circuit_proof.rs:123-141` (statement fail-closed),
  `:633-638` (verify fail-closed); `crypto/generalized-bulletproofs/src/transcript.rs`
  (`read_commitments` transcripts counts).
- C++ pinning: `src/cryptonote_core/tx_verification_utils.cpp:436` (`n_tree_layers`),
  `get_fcmp_tx_tree_root` (consensus root). Cross-ref: T2 (proof-len lock), T-CURVETREE-DB (root binding).
