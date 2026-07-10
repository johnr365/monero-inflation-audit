# replay-queue.md - ranked verify-mode queue for a second (non-original) model

**Purpose.** If you are re-running this audit in **verify mode** (re-deriving the
closed assumptions from source rather than continuing the frontier), do these
first. They are the **load-bearing** closes - the ones where a false "safe" is
worst, because the whole negative result rests on them. A second,
architecturally-different model re-deriving the same negative here is the
scientific point of a fork; blind continuation is not.

**How to use.** Pick the top unclaimed item. Re-derive it from the pinned source
`monero 101e607139…` (run `scripts/bootstrap.sh legacy` first). Do **not** read
the ledger's answer until you have formed your own; then diff. Record
confirm / dispute / refine in `cross-model-review.md` with a `[judge: <model>]`
tag - never overwrite the original ledger row. Stay on the pin (verify mode must
not advance it).

The canonical evidence for each item is `assumption-ledger.md` (by A-number) and
`invariant-map.md` (by invariant). Anchors below are into the pinned monero tree.

| # | What to re-derive | Invariant | Ledger | Primary source anchor (monero@101e607139) | Why load-bearing |
|---|---|---|---|---|---|
| 1 | **Balance / commitment sum**: `sum(pseudoOuts) == sum(outPk) + fee·H`, and that torsion on the commitments is value-free | I6 | A5, A31, A34 | `src/ringct/rctSigs.cpp::verRctSemanticsSimple` :1403-1419 | If the balance equation can be unbalanced, that is direct inflation. The torsion-is-value-free argument (A5) is a pure-reasoning close - highest re-derivation value. |
| 2 | **Key-image uniqueness + prime-order** (no double-spend): the KI subgroup check runs on every input on every tip block | I1, I2 | A6, A7, A8 | `src/cryptonote_core/cryptonote_core.cpp::check_tx_inputs_keyimages_domain` :1065-1077; coverage set at `src/cryptonote_core/tx_verification_utils.cpp` :489 | The ring signature does NOT self-enforce prime-order (A7), so A6's explicit check is a single load-bearing point; A8's coverage claim is the kind of "does it ALWAYS run" gap where a real bug hides. |
| 3 | **RCT type / version routing**: only v2 + BP+ is admitted at HF16; no weaker/legacy construction routes around I1-I6 | I7 | A16, A54 | `src/cryptonote_core/blockchain.cpp::check_tx_outputs` hf-gates (5) | A version-routing gap re-admits a weaker proof type past the invariants - a classic Monero bug shape (cf. the 2018 disclosures). |
| 4 | **HF-transition backstops**: the activation block is validated under the NEW rules; carried pool txs are re-validated at the boundary | I7 (+I1 via A8) | A8, A32 | `src/cryptonote_basic/hardfork.cpp::HardFork::add` (height+1 lookahead) :155; pool re-validate `src/cryptonote_core/blockchain.cpp` :721-725 / :4367-4377 | The N→N+1 boundary is where a weaker construction could ride across; the backstop reasoning is subtle and worth an independent check. |
| 5 | **Range-proof soundness (BP+)**: FS transcript binds V before the challenges (Frozen-Heart), batch is Schwartz-Zippel sound, M-padding tight | I5 | A13, A14, A15 | `src/ringct/bulletproofs_plus.cc` transcript :840-865, decode :931-939, weight :922 | A transcript that omits a bound value forges an in-range proof for an out-of-range V. High-value crypto re-derivation (needs the 2020/735 paper - see `../research/papers/`). |
| 6 | **Serialization injectivity**: parse==verified; the accepted set is exactly the canonical encoding (no malleable second blob) | I8 | A23, A24, A37, A56 | `src/cryptonote_basic/cryptonote_format_utils.cpp::expand_transaction_1` :128/:167-170 | Two-blobs-one-txid, or a parsed object differing from the verified one, breaks the base of every other close. |

Below the load-bearing set, the rest of the frontier is legible in
`../ideas/attack-angles.md` (every entry status-tagged) and the STATE.md QUEUE.
Expand mode pushes into the `open` / `parked` angles there; see `PORTING.md`.
