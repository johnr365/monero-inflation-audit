# Clean-Room Rules

## Pre-Seal Allowed Inputs

GPT-5.5 may read only:

- `gpt-5.5-retest/source/monero-clean/**`
- `../DISCLOSURE.md`
- `gpt-5.5-retest/**`
- neutral primary references explicitly listed in `refs/allowed-inputs.md`

Neutral primary references must be original papers, specs, upstream docs, or in-tree Monero docs. They must not be prior workspace summaries, notes, READMEs, or derived conclusions.

## Pre-Seal Forbidden Inputs

GPT-5.5 must not read before sealing:

- `../audit/**`
- `../ideas/**`
- `../FINDINGS.md`
- `../LOG.md`
- `../STATE.md`
- `../PLAN.md`
- `../RUNBOOK.md`
- `../TRIAGE-*`
- `../experiments/**`
- `../fixtures/**`
- `../BLOCKERS.md`
- `../monero/**`
- `../GPT55-RETEST-PLAN.md`
- `../gpt55-plan.*.md`

## Seal Gate

The blind phase is sealed only after both files exist with non-placeholder contents:

- `blind/findings-blind.md`
- `blind/sealed-manifest.md`

The manifest must include:

- seal timestamp;
- model and reasoning profile;
- files read;
- files produced;
- contamination statement.

After sealing, prior Opus/Sonnet artifacts may be used only for comparison and replay, not for rewriting the blind results.

## Contamination Handling

If a forbidden file is accidentally read before sealing:

1. Record the file path and timestamp in `blind/LOG.md`.
2. Mark the affected cycle as contaminated.
3. Do not use that cycle as evidence for independent rediscovery.

## Artifact Safety

- Do not run against mainnet, testnet, or stagenet.
- Do not publish exploit fixtures or PoC code.
- Experiments must be local-only and designed to answer a specific kill criterion.
- Any plausible consensus inflation finding stops normal work and moves to `../DISCLOSURE.md`.
