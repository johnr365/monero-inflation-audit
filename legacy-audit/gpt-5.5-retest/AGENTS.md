# GPT-5.5 Retest Instructions

This subtree is a clean-room workspace for an independent GPT-5.5 Monero inflation and de-facto double-spend audit.

## Startup

- Read `NEXT.md` first.
- Obey `CLEANROOM-RULES.md`.
- Use the configured clean source checkout recorded in `NEXT.md`.
- Do not use conversation memory as state; disk files are the source of truth.

## Pre-Seal Rules

- Before `blind/findings-blind.md` and `blind/sealed-manifest.md` have non-placeholder contents, read only the inputs allowed by `CLEANROOM-RULES.md`.
- Root `../LOG.md` is forbidden pre-seal; `blind/LOG.md` is required.
- Do not read historical audit/result files before the seal.
- Do not copy prior findings, A-number summaries, or model-specific verdicts into blind files.

## Work Discipline

- Work exactly one queue item from `NEXT.md` per unattended cycle.
- Queue item size is one bootstrap, one angle-generation pass, one hypothesis audit, one seal-readiness check, one post-seal comparison batch, or one replay batch.
- For hypotheses, record invariant at risk, disagreement pair, reachability, source anchors, kill criteria, verdict, and replayable evidence.
- Experiments must be local-only, must not touch mainnet/testnet/stagenet, and must answer a specific kill criterion.

## Stop Conditions

- If the configured source checkout is missing, dirty, or at the wrong commit, log the blocker in `blind/LOG.md` and stop.
- If a credible `candidate bug` appears, stop normal work and follow `../DISCLOSURE.md`.
- If a human decision is needed during unattended work, log the blocker and stop or move to the next unblocked queue item.

