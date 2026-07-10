# Prompt 05 - Replay Prior Claims

Use only after the blind seal and cross-model review.

Task:

1. Select the top item from `replay/replay-queue.md`.
2. Read the relevant prior Opus/Sonnet claim and its source anchors.
3. Re-analyze from source, not from the prior verdict.
4. Produce one retest note under `replay/a-entry-retests/`.
5. Mark the result as:
   - `confirm`;
   - `dispute`;
   - `refine`.
6. Update `replay/replay-queue.md`.

Each retest note must include:

- prior claim identifier or description;
- whether GPT-5.5 had independently found the same angle during blind phase;
- source anchors;
- reachability status;
- kill criterion tested;
- reasoning;
- result;
- follow-up if disputed or refined.

If a credible reachable bug emerges, stop normal work and follow `../DISCLOSURE.md`.

