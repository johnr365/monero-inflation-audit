# handbook-fcmp-stage — FCMP++ stage follow-up: factual input packets

This directory holds the **immutable factual substrate** for the FCMP++ stage follow-up
audit: a delta-focused re-audit of Monero's `fcmp++-stage` at frozen commit `228b9b7f`,
run as **two independent model passes** (Claude, then Codex/GPT) over one shared factual
packet, then reconciled. The authoritative design + safety rules live in
`~/fcmp-stage-audit-plan.md`; the private evidence/runs live in `fcmp-stage-audit/`
(never pushed).

## What's here

```
pins.md                     frozen commit pins (cite the object, not the branch)
input/GENERATION.md         how the packets were generated + how to reproduce
input/tools/                committed, deterministic generators + regen check
input/phase-a/              OPAQUE packet — shared with the blind Phase A
input/phase-b/              WITHHELD semantic packet — introduced only after Phase-A checkpoint
```

- **`input/phase-a/`** — mechanical, reproducible facts only (pins, Comparison-A diffs,
  `range-diff`, commit lists, patch-ids, opaque `COV-####` symbol inventory). No beta
  reasoning, target names, or verdicts. This is the only material the blind fresh-review
  phase may read.
- **`input/phase-b/`** — the beta reasoning the blind phase must not see: the
  coverage-owner crosswalk (candidate owners; per-run judgment authoritative) and a sealed
  snapshot of the nine beta target verdicts + `FINAL-STATUS` + the delta handbook.

## Determinism

Every artifact is hashed in its packet `MANIFEST.json` with a path-neutral generating
command; `input/tools/regen-check.sh` reproduces every phase-a hash byte-for-byte under
the pinned environment (`git 2.43.0`, `LC_ALL=C`, `Python 3.12.3`). See
`input/GENERATION.md`.

## Blinding note (procedural-only on this host)

The blind phase runs with **object-level sanitization** (a sanitized Phase-A repo carrying
no beta-reasoning git objects) plus **procedural filesystem deny-read discipline** — a
true filesystem sandbox was not available unprivileged on this host (recorded, with
operator approval, in each run manifest). This is honestly weaker than a sandboxed run and
is never presented as equivalent in reconciliation or publication.
