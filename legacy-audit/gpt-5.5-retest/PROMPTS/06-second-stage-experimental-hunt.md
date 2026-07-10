# Prompt 06: Second-Stage Experimental Hunt

Run exactly one open Campaign A-G backlog item from `gpt-5.5-retest/second-stage/backlog.jsonl`.

## Startup

1. Read `gpt-5.5-retest/NEXT.md`.
2. Read `gpt-5.5-retest/second-stage/campaigns.md`.
3. Read `gpt-5.5-retest/second-stage/summary.md`.
4. Read `gpt-5.5-retest/second-stage/third-stage-checkpoint.md` if it exists.
5. Read the selected backlog row from `gpt-5.5-retest/second-stage/backlog.jsonl`.
6. Verify the clean source checkout at `gpt-5.5-retest/source/monero-clean` is at commit `101e607139dd26e1b58006ac1d4b9c86b8c7c418` with an empty working tree.

## Read Contract

This is post-seal work. You may read sealed blind outputs, replay outputs, root `audit/**`, root `ideas/**`, `FINDINGS.md`, `LOG.md`, and other prior artifacts when relevant to the selected item. Do not rewrite sealed blind findings or claim independent rediscovery. Use only the clean pinned source checkout for source truth, not the dirty `../monero` checkout.

## Work Rules

- Do exactly one backlog item.
- Stay within the item's allowed work and stop condition.
- After the 24-hour checkpoint, do not add tail-refill rows solely to preserve queue depth. Add follow-up rows only for a new validation entry point, state transition, disagreement pair, model/harness artifact, hardening recommendation, or final evidence package.
- Do not use mainnet, testnet, stagenet, public seed nodes, wallets, mining, or network sync.
- Keep generated artifacts under `gpt-5.5-retest/artifacts/`.
- Do not publish exploit-capable artifacts or instructions.
- If a credible consensus inflation or de-facto double-spend candidate appears, create `gpt-5.5-retest/STOP`, write `gpt-5.5-retest/STOP.reason.md`, update `NEXT.md`, and stop.

## Output

Write exactly one result note at the backlog row's `Expected output` path with:

- batch ID and campaign;
- exact question tested;
- source commit and cleanliness check;
- files inspected;
- commands run, if any;
- artifacts produced;
- result classification;
- follow-up items proposed, if any;
- candidate-bug status.

Use one classification: `killed`, `refined`, `needs-follow-up`, `blocked-build`, `candidate-bug`, `out-of-scope`, or `duplicate`.

Then atomically update `backlog.jsonl`, `summary.md`, and `NEXT.md`. Mark the item `completed` unless the result is an environmental build blocker, in which case use `blocked`. Run `gpt-5.5-retest/second-stage/validate-backlog.sh` before exiting.
