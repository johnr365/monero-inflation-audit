# research/papers/ - reference corpus + how to USE it

Added Cycle 4 (2026-06-05). These are not for passive reading - they exist to enable one
specific technique the audit was otherwise not running:

> **Lens F - spec-vs-implementation differential.** The highest-yield crypto bugs are places
> where the code fails to bind something the soundness *proof* assumes is bound (the
> "Frozen-Heart" class: a Fiat-Shamir transcript that omits a value the proof requires). You
> can only run that check with the paper's exact transcript / soundness construction in hand
> to diff against the verifier code. See PLAN.md "Lens F".

**How a cycle uses these:** when auditing a primitive, point a Sonnet/Explore subagent at the
named paper section to extract the EXACT construction (transcript inputs, challenge derivation,
verification equation, stated soundness assumptions), then Opus diffs that against the code
symbol and asks: *does the implementation bind every element the proof assumes? does it skip a
check the proof needs? is anything hashed in a different order / different encoding than the
proof's transcript?* A mismatch is a spec-vs-code disagreement (top-tier disagreement pair).

The disclosure writeups serve a different purpose: they teach the **idiom** of real Monero
consensus bugs (what actually shipped and broke), so we hunt the right *shape*, not just the
textbook list.

## Manifest

| File | What it is | Use it for (hypothesis / check) |
|------|-----------|----------------------------------|
| `zero-to-monero-2.pdf` | Zero-to-Monero 2.0 (Koe, Alonso, Noether). The consolidated protocol spec; notation closest to the code. | **Primary reference.** Whole-protocol map: balance eq, CLSAG, key images, commitments. Anchor for I1-I8. |
| `bulletproofs-plus-2020-735.pdf` | Bulletproofs+ paper (eprint 2020/735) | **H3/H4 + Lens F:** exact BP+ transcript + soundness assumptions to diff against `bulletproofs_plus.cc::bulletproof_plus_VERIFY`. Check FS transcript binds every point; weighted-batch (MSM) soundness. |
| `bulletproofs-plus-audit.pdf` | BP+ implementation audit report | What the auditors already checked / flagged in the BP+ impl - avoid re-deriving; mine residual concerns. |
| `bulletproofs-2017-1066.pdf` | Bulletproofs (Bunz et al, 2017/1066) | Legacy BP path (RCTTypeBulletproof/2) for Lens E historical-diff + H5 version routing. |
| `clsag-2019-654.pdf` | CLSAG paper (Goodell, Noether, RandomRun, 2019/654) | **H7/H8 + Lens F:** CLSAG verification equation + what it does/doesn't bind re key image; confirm ring-sig does NOT enforce KI prime-order (matches Cycle 4 finding). |
| `clsag-audit.pdf` | CLSAG audit (Aumasson & Vennard, OSTIF/Teserakt) | Known CLSAG findings; the assumptions the audit relied on (esp. key-image subgroup as an *external* assumption -> ties directly to H8). |
| `ringct-mrl-0005.pdf` | MRL-0005 Ring Confidential Transactions (Shen Noether) | Original RingCT balance + commitment model; I4/I6 grounding; legacy RCTTypeFull/Simple. |
| `disclosure-2017-keyimage.html` | 2017 disclosure: key-image / CryptoNote bug | **Bug idiom.** The historical key-image inflation class that motivated the subgroup check (H7/H8 context). |
| `disclosure-2018-burning-bug.html` | 2018 "burning bug" post-mortem | Bug idiom: same-key-image / output-collision economic attack. Mempool-vs-chain accounting. |
| `disclosure-2018-0.13-bugs.html` | 2018 "multiple counting" bug post-mortem (the 0.13 inflation class) | **Bug idiom: closest analog to our goal** - an actual accounting/inflation bug. Study the shape. |

## Sources (the PDFs/HTML are a gitignored local cache - refetch from here)

Every binary above is excluded from the repo (see `.gitignore`); reproduce the cache from these
canonical sources. URLs verified 2026-07-10.

| File | Source |
|------|--------|
| `zero-to-monero-2.pdf` | https://www.getmonero.org/library/Zero-to-Monero-2-0-0.pdf |
| `bulletproofs-plus-2020-735.pdf` | https://eprint.iacr.org/2020/735 |
| `bulletproofs-plus-audit.pdf` | https://suyash67.github.io/homepage/assets/pdfs/bulletproofs_plus_audit_report_v1.1.pdf (ZenGo X / Suyash Bagchi, v1.1, 2021-02-15) |
| `bulletproofs-2017-1066.pdf` | https://eprint.iacr.org/2017/1066 |
| `clsag-2019-654.pdf` | https://eprint.iacr.org/2019/654 |
| `clsag-audit.pdf` | https://www.getmonero.org/resources/research-lab/audits/clsag.pdf (OSTIF / Teserakt; Aumasson & Vennard, 2020) |
| `ringct-mrl-0005.pdf` | https://www.getmonero.org/resources/research-lab/pubs/MRL-0005.pdf (also eprint https://eprint.iacr.org/2015/1098) |
| `disclosure-2017-keyimage.html` | https://web.getmonero.org/2017/05/17/disclosure-of-a-major-bug-in-cryptonote-based-currencies.html |
| `disclosure-2018-burning-bug.html` | https://web.getmonero.org/2018/09/25/a-post-mortum-of-the-burning-bug.html |
| `disclosure-2018-0.13-bugs.html` | https://web.getmonero.org/2018/09/05/a-post-mortum-of-the-multiple-counting-bug-2018-09-05.html |

## Standing TODO (do not lose - recovered each cycle via PLAN.md Lens F)
- [x] **BP+ transcript diff (DONE Cycle 10 - ledger A13/A14):** verifier FS transcript is SOUND against Frozen-Heart. V is bound via `hash_to_scalar(proof.V)` at `bulletproofs_plus.cc`:841 BEFORE the y challenge (:842, absorbs A); `z=keccak(y)` (:844) transitively binds V,A; each round absorbs L[j],R[j] before its challenge; e absorbs A1,B. Prover==verifier (:584/:600). Torsion neutralized by `scalarmult8` cofactor-clear (:931-939) - same as A5. Batch weights per-proof independent random `skGen()` (:922) => Schwartz-Zippel sound (closes H3). Closed old H1 transcript residual + H3. Residual micro-check (low): A-hat/V coefficient :961 vs paper Eq.12 (structurally matches; covered by BP+ impl audit).
- [ ] **CLSAG key-image assumption:** confirm in `clsag-2019-654.pdf` / `clsag-audit.pdf` that KI prime-order membership is an *external* assumption the proof does not self-enforce -> validates why `check_tx_inputs_keyimages_domain` is load-bearing (H8).
- [ ] **Disclosure-shape pass:** read the 3 disclosure writeups for the *idiom* of shipped Monero inflation/double-count bugs; map each to which of our invariants (I1-I8) it broke; look for an analog not yet covered.
