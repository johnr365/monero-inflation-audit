# input/GENERATION.md — how the FCMP++ stage factual packets were generated

This is the human-readable generation log for the two immutable input packets under
`input/`. Both packets are **deterministic**: re-running the committed generators in
the documented environment reproduces byte-identical artifacts (proven by
`input/tools/regen-check.sh`).

## Data-class boundary (the whole point)

- **`input/phase-a/` — opaque, shared with the blind phase.** Mechanical, reproducible
  facts only: pins, Comparison-A (`--name-status` / file list / `--stat`), the retained
  `range-diff` (Comparison-B first-pass correspondence), beta/stage commit lists with
  metadata, stable patch-ids, and an **opaque** symbol inventory carrying only `COV-####`
  tokens + a mechanical `covered` bit. It contains **no** security-relevance,
  classification, provenance resolution, equivalence, ownership decision, disposition,
  hypothesis, verdict, semantic target name/slug, or any beta reasoning.
- **`input/phase-b/` — withheld semantic packet.** Introduced to a run only **after** its
  Phase-A checkpoint is committed. Carries the `coverage-owner-crosswalk.json` (COV →
  *candidate* beta target owners, per-run judgment authoritative) and a sealed snapshot of
  the nine beta target verdicts + `FINAL-STATUS` + the delta handbook.

The `covered` bit in phase-a is the **mechanical proxy** "symbol present as a whole word
in the beta source export" — it is *not* the semantic target-coverage map. Authoritative
`COV → target` ownership is resolved as **per-run Phase-B judgment** against the phase-b
material, never inherited silently from beta framing.

## Pins (frozen)

| role | commit |
|---|---|
| TARGET (stage tip, frozen) | `228b9b7f51c3bb2a16c4c38dbaf847e95db01f81` |
| stage base = merge-base(stage, origin/master) | `f9fe258d117c3c43f2ad6828218a3cf4e88a0edf` |
| beta pin | `8ed2f782517db08bd6069517b7dcc2959b816e69` |
| beta base | `230de379498039b5ca229ab80d4dd04812bb33cd` |
| monero-oxide (unchanged vs beta) | `0e438aed2cce5c0ab8a935916c1a89bb0077f97f` |
| crypto-bigint (unchanged vs beta) | `78352771313f1e9b8e48abe5ce30d50d6bdd291d` |

Comparison-A = `f9fe258d..228b9b7f` (the whole stage feature surface over its base).
Comparison-B = `230de379..8ed2f782` **vs** `f9fe258d..228b9b7f` (evolution since beta).

## Environment assumptions (for reproducibility)

- `git version 2.43.0`, `Python 3.12.3`.
- `LC_ALL=C`, `TZ=UTC`; full (non-abbreviated) 40-hex commit / 64-hex sha256; LF newlines.
- Read-only source exports (no `.git` indirection) produced by `git archive` at each pin,
  hashed by `input/tools/canonical-inventory.sh`. Canonical inventory hashes:
  - stage `3cab01ccd9b8af861ea5fd2fd22d0aa7b62ee437545af48a571ce4135ed49468`
  - beta `d1c5bbc7cd217f274c36084ad65714479153b00ba0326c10a7c55b8186764184`
  - stage-base `25452736d2797a7d4fe783b935eddfdfddab2928a1bdf43cffc811290b4f4b57`
  - beta-base `211f26115d23376c516db5221bf49d26a405ef239987365c1b3e165d3d5251a6`
- `range-diff` output is git-version sensitive; the pinned version above is the reference.

## Caller-inventory caveat

The symbol inventory is **mechanically extracted and incomplete** — textual extraction
misses macros, templates, callbacks, virtual dispatch, function pointers, generated
bindings, and FFI edges. It is a **lead, not proof**; each run manually validates
load-bearing call paths before relying on it as evidence.

## Metadata sanitization

Phase-A artifacts carry no absolute/sensitive paths, generator logs, or git messages that
name a semantic target slug, hypothesis, or verdict. Per-artifact `command` fields in
`phase-a/MANIFEST.json` are **path-neutral** (`bash input/tools/gen-phase-a.sh`); the exact
invocation lives in this file, not in the shared packet.

## Regenerate + verify

```sh
export HB=<repo>/handbook-fcmp-stage
export REPO_MONERO=<repo>/monero
export EXPORTS=<repo>/hb-staging/exports      # read-only git-archive exports
bash "$HB/input/tools/gen-phase-a.sh"          # OUT defaults handled by regen-check
bash "$HB/input/tools/regen-check.sh"          # (A) integrity + (B) reproducibility -> OK
```

`regen-check.sh` re-runs the phase-a generator into a scratch dir and confirms every
artifact hash in `phase-a/MANIFEST.json` reproduces byte-for-byte.
