# GPT-5.5 Monero Inflation Retest

Fresh clean-room workspace for an independent GPT-5.5 search for a Monero consensus inflation, counterfeiting, or de-facto double-spend bug.

## Target

- Source tree: `gpt-5.5-retest/source/monero-clean`
- Required commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Handling policy: `../DISCLOSURE.md`

Before starting the blind audit, confirm `gpt-5.5-retest/source/monero-clean` is at the required commit and has a clean working tree. If it is missing, dirty, or at a different commit, record the mismatch and stop before audit. Do not clean or revert `../monero`.

## Workflow

1. Read `CLEANROOM-RULES.md`, `SCOPE.md`, and `refs/allowed-inputs.md`.
2. Bootstrap the blind run with `PROMPTS/00-bootstrap-blind.md`.
3. Generate independent candidate angles with `PROMPTS/01-blind-angle-generation.md`.
4. Work one hypothesis per cycle with `PROMPTS/02-blind-deep-audit-cycle.md`.
5. Seal the blind phase with `PROMPTS/03-seal-blind-results.md`.
6. Only after the seal exists, compare against prior work with `PROMPTS/04-compare-against-opus.md`.
7. Retest prior claims with `PROMPTS/05-replay-prior-claims.md`.

## Output Rules

- Blind-phase outputs go under `blind/` and `artifacts/`.
- Post-seal comparison and replay outputs go under `replay/`.
- Do not edit existing Opus/Sonnet artifacts outside this folder.
- If a credible candidate bug is found, stop normal work and follow `../DISCLOSURE.md`.
