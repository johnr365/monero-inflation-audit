# Prompt 06A: Second-Stage Queue Steward

Run exactly one scheduled Campaign H steward row from `gpt-5.5-retest/second-stage/backlog.jsonl`.

## Startup

1. Read `gpt-5.5-retest/NEXT.md`.
2. Read `gpt-5.5-retest/second-stage/backlog.jsonl`.
3. Read `gpt-5.5-retest/second-stage/summary.md`.
4. Read `gpt-5.5-retest/second-stage/third-stage-checkpoint.md` if it exists.
5. Read all second-stage result notes since the previous steward row.

## Steward Work

- Summarize completed results since the previous steward run.
- Mark stale, duplicate, or low-value backlog items.
- Promote `needs-follow-up` results into concrete bounded backlog rows.
- Generate disagreement-pair tasks for uncovered campaign matrix cells.
- After the 24-hour checkpoint, do not preserve the old open-row floor and do not create tail-refill rows solely to keep cron busy.
- After the 24-hour checkpoint, supersede low-value duplicate/regression rows unless they add a new validation entry point, state transition, disagreement pair, model/harness artifact, hardening recommendation, or final evidence package.
- Before the 24-hour checkpoint only, keep at least 50 incomplete rows unless the phase is intentionally winding down.
- Before the 24-hour checkpoint only, if fewer than 50 incomplete rows remain and the phase is not intentionally winding down, restore at least 80 incomplete rows.
- Deduplicate new work against sealed H1-H8, replay R1-R8, and existing second-stage results.
- Update `summary.md` with campaign progress, residual risks, and candidate-bug status.
- Run `gpt-5.5-retest/second-stage/validate-backlog.sh`.
- Update `NEXT.md` with the next cursor.

If a credible candidate appears during synthesis, create `gpt-5.5-retest/STOP`, write `STOP.reason.md`, update `NEXT.md`, and stop.
