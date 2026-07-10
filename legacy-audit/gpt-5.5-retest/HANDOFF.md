# GPT-5.5 Retest Handoff

## Current State

- Phase: third-stage compile-backed hardening follow-up complete.
- Candidate-bug status: none known.
- Cron tag: `GPT55_MONERO_RETEST`.
- Runner: `gpt-5.5-retest/run-cycle.sh`.
- Schedule: every 10 minutes.
- Current runner state: `STOP` exists because the focused queue is exhausted after `G173`.
- Queue state: 0 open experiments, 0 open stewards, 158 completed, 0 blocked.
- Source checkout: `gpt-5.5-retest/source/monero-clean`.
- Required commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
- Last verified source state: clean at required commit during `G173` on 2026-06-19.

## Read First Next Session

1. `gpt-5.5-retest/NEXT.md`
2. `gpt-5.5-retest/second-stage/summary.md`
3. `gpt-5.5-retest/STOP.reason.md`
4. `gpt-5.5-retest/second-stage/results/G173.md`
5. `gpt-5.5-retest/second-stage/results/G167.md` through `G172.md` if packaging hardening artifacts.

## Recent Outcome

- `G159` was remediated from `blocked-build` to `remediated-configure-ready`.
- Local development dependencies were installed and pinned submodules initialized.
- Out-of-tree CMake configure with tests enabled succeeds at:
  `gpt-5.5-retest/artifacts/experiments/G159/cmake-probe-submodules`.
- `G167` compiled the bounded non-network `cncrypto-tests` target.
- `G168` produced a dry-apply-checked parser EOF/noncanonical-varint regression patch artifact.
- `G169` attempted the parser target run path and classified it as `needs-fixture-adjustment`.
- `G170` produced a dry-apply-checked relative-offset wrap regression patch artifact.
- `G171` produced a dry-apply-checked checked relative-offset hardening patch artifact plus compatibility notes.
- `G172` compile-checked the `G171` hardening patch against the bounded `cryptonote_core` library target in an isolated artifact worktree.
- `G173` closed the compile-backed follow-up with an operator-review/packaging recommendation and no tail-refill rows.

## Artifacts To Preserve

- `gpt-5.5-retest/artifacts/experiments/G159/remediation-20260619.md`
- `gpt-5.5-retest/artifacts/experiments/G168/`
- `gpt-5.5-retest/artifacts/experiments/G170/relative-offset-wrap-regression.patch`
- `gpt-5.5-retest/artifacts/experiments/G171/checked-relative-offset-hardening.patch`
- `gpt-5.5-retest/artifacts/experiments/G171/compatibility-notes.md`
- `gpt-5.5-retest/artifacts/experiments/G172/cryptonote-core-build.log`

## Operator Notes

- Do not clear `STOP` unless a new bounded, non-tail-refill row is intentionally added.
- Do not restart broad unattended exploration; `G173` recommends operator review and clean-negative packaging.
- If continuing, the likely next task is packaging the hardening artifacts into a private clean-negative memo, not more bug-hunt queue depth.
- Continue avoiding daemon, wallet, mining, sync, public-peer, mainnet, testnet, and stagenet activity.

## Cron Commands

Inspect status:

```bash
gpt-5.5-retest/cron-status.sh
```

Remove the cron:

```bash
crontab -l | grep -v 'GPT55_MONERO_RETEST' | crontab -
```
