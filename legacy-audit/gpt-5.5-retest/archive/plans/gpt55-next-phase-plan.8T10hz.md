# Next Phase: Cron-Ready GPT-5.5 Retest Control

## Summary

Take the project from "scaffold exists" to "unattended GPT-5.5 loop can safely resume from disk." Add a small control document that the cron prompt reads every run, plus durable agent instructions that preserve clean-room rules without contaminating the blind phase.

Yes, create `AGENTS.md`, but keep it procedural and non-contaminating. It should describe safety, clean-room boundaries, and which control documents to read, not summarize Opus/Sonnet findings.

## Key Changes

- Add `gpt-5.5-retest/NEXT.md` as the cron source of truth:
  - current phase and cursor;
  - required startup reads;
  - ordered queue;
  - source checkout status;
  - current blocker: the existing `../monero` checkout is at the right commit but dirty;
  - completion criteria for each phase;
  - rule that blocked tasks are logged and skipped, not guessed through.
- Add `gpt-5.5-retest/loop-prompt.txt` for the cron:
  - read `NEXT.md` first;
  - obey `CLEANROOM-RULES.md`;
  - work exactly one queue item per fire, where a queue item is one bootstrap, one angle-generation pass, one hypothesis audit, one seal-readiness check, one post-seal comparison batch, or one replay batch;
  - update `blind/LOG.md` and `NEXT.md`;
  - stop if a candidate bug appears;
  - never read forbidden prior artifacts before seal.
- Add a root `AGENTS.md` with repo-level operating rules:
  - this is defensive Monero inflation research;
  - preserve existing research artifacts;
  - GPT-5.5 blind work lives under `gpt-5.5-retest/`;
  - route GPT-5.5 retest work to the nested `gpt-5.5-retest/AGENTS.md`;
  - do not expose blind runs to historical audit/result files;
  - never run against live networks;
  - do not use destructive cleanup.
- Add a required `gpt-5.5-retest/AGENTS.md` for subtree-specific rules:
  - read `NEXT.md` before work;
  - pre-seal allowed/forbidden inputs;
  - structured hypothesis and verdict requirements;
  - post-seal comparison gate.
- Add or configure a clean GPT-5.5 source checkout rather than cleaning the dirty existing `../monero` checkout:
  - recommended path: `gpt-5.5-retest/source/monero-clean` or another path recorded in `NEXT.md`;
  - checkout must be at `101e607139dd26e1b58006ac1d4b9c86b8c7c418`;
  - checkout must be clean before blind audit starts;
  - do not revert, delete, or move existing `../monero` changes without explicit approval.

## Cron Workflow

- First cron fire:
  - read `gpt-5.5-retest/NEXT.md`;
  - verify the configured source checkout commit and cleanliness;
  - if the configured source checkout is missing, dirty, or at the wrong commit, write the blocker to `gpt-5.5-retest/blind/LOG.md` and stop.
- After the clean-source blocker is resolved:
  - run bootstrap using `PROMPTS/00-bootstrap-blind.md`;
  - update `refs/source-map.md`, `blind/LOG.md`, and `NEXT.md`.
- Next fires:
  - generate candidate angles with `PROMPTS/01-blind-angle-generation.md`;
  - work one hypothesis per cycle with `PROMPTS/02-blind-deep-audit-cycle.md`;
  - keep `NEXT.md` as the cursor and queue state.
- Once explicit seal readiness criteria are met:
  - seal with `PROMPTS/03-seal-blind-results.md`;
  - only then allow `PROMPTS/04` and `05`.

Seal readiness criteria:

- `blind/candidate-angles.md` contains a non-placeholder ranked angle list.
- `blind/hypotheses.md` contains verdicts for the top ranked blind hypotheses selected in `NEXT.md`.
- No `candidate bug` is unresolved; any candidate bug has already stopped the loop for disclosure handling.
- No `promising` hypothesis remains without either a next queued audit step or an explicit residual-risk note.
- `blind/LOG.md` records the cycles used to reach the seal decision.

## Document Shape

- `NEXT.md` should be the operational state file, not a narrative report.
- Suggested sections:
  - `Status`
  - `Configured Source Checkout`
  - `Startup Reads`
  - `Hard Stops`
  - `Current Blockers`
  - `Queue`
  - `Phase Completion Criteria`
  - `Last Completed Step`
  - `Next Step`
- Every cron run should leave `NEXT.md` accurate enough for a fresh model to continue without reading chat history.

## Test Plan

- Verify `NEXT.md` names only allowed blind-phase inputs before seal.
- Verify `loop-prompt.txt` cannot accidentally read `audit/`, `ideas/`, `FINDINGS.md`, root `../LOG.md`, or old experiments before seal; `gpt-5.5-retest/blind/LOG.md` remains required.
- Verify root `AGENTS.md` and nested `gpt-5.5-retest/AGENTS.md` contain no A-number summaries, model-specific verdicts, or prior findings that would contaminate a blind run.
- Dry-run the startup checklist manually: it should stop if the configured clean source checkout is missing, dirty, or at the wrong commit.
- After the clean-source checkout is configured, the first cron fire should be able to bootstrap without needing chat context.

## Assumptions

- The immediate next artifact should be `gpt-5.5-retest/NEXT.md`.
- A cron loop should operate from disk state only, not conversation memory.
- Root `AGENTS.md` is useful, but must stay procedural, generic, and clean-room-safe.
- The existing dirty `../monero` working tree should be preserved; the blind audit should use a separate clean source checkout unless the user explicitly approves cleaning `../monero`.
