# T2 — Mixed-tx balance / commitment binding (pseudoOut ↔ C̃)

**Verdict: REFUTED (killed) — Phase-A static.** No commitment-desync path: the exact bytes the
C++ balance check sums are the exact bytes the monero-oxide circuit constrains to a tree-member
commitment with a G-axis-only (blinding) rerandomization offset, so the amount (H) axis of every
summed pseudoOut equals that of a real in-tree commitment. Inflation via commitment desync is
impossible on every reachable verify path. Residual soundness of the underlying divisor-dlog /
incomplete-add gadgets is explicitly **deferred to T-OXIDE-SOUND** (not a T2 binding gap).

Pins: FORK `8ed2f78` (beta.2.0), monero-oxide `0e438aed`. Worktrees as in HANDOFF.md.

---

## Claim under attack

An attacker balances a tx with one commitment (the pseudoOut the C++ `equalKeys` sums) while
proving curve-tree membership of a *different* commitment (the C̃ fed to the circuit) → an
unbalanced/forged output value = inflation. The hypothesis rests on SAL imposing no algebraic
constraint on C̃ (`sal/mod.rs` only transcripts it).

The kill criterion: prove that for every reachable verify path the bytes summed by `equalKeys`
**are** the bytes constrained to a tree member with only a G-axis offset (H/amount component of
every summed pseudoOut == that of a real in-tree commitment).

## The one-source-of-truth chain (traced end-to-end, no transform but rct2pt/memcpy/read)

1. **Balance sums `rv.p.pseudoOuts`.** `rctSigs.cpp:1427` selects `pseudoOuts = rv.p.pseudoOuts`
   for FCMP++ (`is_rct_bulletproof_plus`); `:1438` `sumPseudoOuts = addKeys(pseudoOuts)`; `:1442`
   `equalKeys(sumPseudoOuts, sumOutpks)` where `sumOutpks = Σ outPk.mask + fee·H`. Runs
   unconditionally for FCMP++.
2. **Same vector → FFI, only transform is a reinterpret.** `tx_verification_utils.cpp:457-461`:
   `const auto &pseudoOuts = rv.p.pseudoOuts; … pseudo_outs.emplace_back(rct::rct2pt(po));` and
   `rct2pt` is `rctTypes.h:785` `static inline const crypto::ec_point &rct2pt(const rct::key &k)
   { return (const crypto::ec_point&)k; }` — a pure cast, **zero arithmetic, zero byte change**.
   `pseudo_outs` is handed to `fcmp_pp_verify_input_new` at `:463-469`.
3. **C̃ injected from those exact bytes.** Two equivalent injection sites, both byte-copies:
   `fcmp_pp_types.cpp:315` (`memcpy(&…C_tilde, &pseudo_outs.at(i), 32)`) and, on the live FFI path,
   Rust `lib.rs:208-217` `FcmpPlusPlus::read(pseudo_outs, …)` → `Input::read_partial(*pseudo_out,
   reader)` which stores `C_tilde` directly from the passed-in pseudo-out (`lib.rs:117-123`); O~,
   I~, R come from the proof reader, **C̃ never does**.
4. **Same C̃ → circuit input.** `verify` (`fcmp++/src/lib.rs:255-263`) decompresses
   `C_tilde = Ed25519::read_G(input.C_tilde)` (validates canonical curve point; non-canonical →
   reject) and builds `fcmps::Input::new(O~,I~,R,C̃)`; `Input::new` (`fcmps/src/lib.rs:112-123`)
   rejects the **identity** point for C̃ (`FcmpError::IdentityPoint`) and stores `G::to_xy(C̃)` — so
   the (x,y) entering the circuit is exactly the decompressed pseudoOut point.
5. **Circuit binds C̃ to a tree member with a G-only offset.** `circuit.rs:144-148`:
   `C = on_curve(C)` (a real leaf/branch commitment); `c_blind = discrete_log(curve, c_blind,
   challenge, challenged_G)`; `incomplete_add_pub(C̃, c_blind, C)`; then `tuple_member_of_list(…, C
   …)`. So **C = C̃ + c_blind·G** with C constrained to be a list member.

## Why the offset cannot touch the amount (H) axis — residual (a)+(b)

- **The offset generator is the blinding G, not the amount H.** `challenged_G` is derived from
  `params.G_table` (passed as the 4th generator at `fcmps/src/lib.rs:388`), and `FCMP_PARAMS`
  (`fcmp++/src/lib.rs:82-94`) constructs `FcmpParams::new(…, /* G,T,U,V */
  <Ed25519 as Ciphersuite>::generator(), *T, U, V)`. So G = the **Ed25519 basepoint** — exactly the
  generator the Monero Pedersen commitment uses for the *blinding factor* (`C = amount·H + mask·G`);
  the amount rides the independent NUMS generator H. Adding `c_blind·G` shifts only the mask/G axis;
  the amount/H coefficient of C̃ is identical to that of the in-tree C. This makes residual (a)
  moot on the verifier side regardless of `prove.cpp`: the *verifier circuit* forces the offset onto
  G, so a malicious prover cannot inject an H-component no matter what it does.
- **`incomplete_add_fixed` soundly forces the real EC sum, with the degenerate case excluded.**
  `ec-gadgets/src/lib.rs:90-131`: it first asserts `b.x ≠ a.0` via `inequality`
  (`circuit-abstraction/src/gadgets.rs:34-38`, which constrains a multiplicative inverse of the
  difference to exist — a genuine constraint, proving distinct x), then the three slope equations
  (`slope·(x1-x0)=y1-y0`, `slope·(x2-x0)=-y2-y0`, `slope²=x0+x1+x2`) uniquely determine (x2,y2) as
  the true short-Weierstrass sum of two on-curve, distinct-x points. There is no equal-x escape
  (rejected) and no second solution (unique). Hence C is *the* EC sum C̃ + c_blind·G and the
  binding cannot be loosened to absorb an H component.

## No size-desync slot — residual (c)

Both reachable verify paths run the size guard: single-tx `verRctNonSemanticsSimple` and the
batch path (`tx_verification_utils.cpp:705-712` and `:883`) both call
`collect_fcmp_pp_tx_verify_input` → `expand_fcmp_pp_tx` (`:449`) → `check_fcmp_pp_expanded_tx`
(`:195`), which asserts `rv.p.pseudoOuts.size() == tx.vin.size() == fcmp_ver_helper_data
.key_images.size()` (`:72-74`) and `rv.pseudoOuts.empty()` (no legacy slot, `:66`). The Rust side
independently derives `n_inputs` from `pseudo_outs.len()` and rejects
`inputs.len() != key_images.len()` (`fcmp++/src/lib.rs:245-247`). No summed-but-unbound slot.

## Adversarial corners checked (all closed)

- Second C̃ source? SAL `verify` is handed the same `input` (`fcmp++/src/lib.rs:252`) and only
  transcripts C̃ — it never substitutes a different C̃. No divergent source.
- Identity / non-canonical pseudoOut? Rejected at `read_G` (canonical) and `Input::new` (identity).
- `rct2pt` arithmetic? None — reinterpret cast only.

## Residual genuinely left open (→ other targets / re-validation)

- **Deferred to T-OXIDE-SOUND:** the soundness of `discrete_log` (that it truly binds `c_blind` to a
  pure G-multiple via the divisor argument) and of the GBP arithmetic-circuit backbone. T2 assumes
  the per-proof verifier returns false on a bad proof; the *structural* binding above is what T2
  establishes. If the dlog/divisor gadget were unsound, the G-only guarantee would weaken — that is
  the T-OXIDE-SOUND core, not a T2 desync.
- **Re-validation caveat (HANDOFF):** beta.2.0 consensus is not frozen and monero-oxide is a movable
  Cargo rev. Re-run this trace against the release/RC tag when it exists.

## Anchors (file:line, FORK + monero-oxide @ pins)

- `src/ringct/rctSigs.cpp:1427,1438,1442` — pseudoOuts selection + balance `equalKeys`.
- `src/ringct/rctTypes.h:785` — `rct2pt` reinterpret cast.
- `src/cryptonote_core/tx_verification_utils.cpp:53,66,72-74,195,449,457-469,705-712,883` —
  size guard + pseudoOuts→FFI on both verify paths.
- `src/fcmp_pp/fcmp_pp_types.cpp:258-259,315` — C̃ omitted from proof bytes / memcpy'd from pseudoOut.
- `monero-oxide/ringct/fcmp++/src/lib.rs:82-94,117-123,208-217,245-247,252,255-263` — params/G,
  read_partial, verify, Input build.
- `crypto/fcmps/src/lib.rs:112-123,388` — Input::new identity reject; G_table wiring.
- `crypto/fcmps/src/circuit.rs:144-148` — `incomplete_add_pub(C̃,c_blind,C)` + member-of-list.
- `crypto/fcmps/ec-gadgets/src/lib.rs:90-131` — incomplete_add_fixed (distinct-x + unique sum).
- `crypto/fcmps/circuit-abstraction/src/gadgets.rs:34-38` — inequality (inverse-exists) constraint.

**Phase-B (optional, not required to kill T2):** a local-only unit harness over
`incomplete_add_fixed` + the rerandomization on crafted points would re-confirm amount-axis
isolation empirically; static is dispositive for the binding. No network, ever.
