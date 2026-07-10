# Prompt 02 - Blind Deep Audit Cycle

Work exactly one top-ranked blind hypothesis.

Inputs allowed before seal:

- `gpt-5.5-retest/source/monero-clean/**`
- `../DISCLOSURE.md`
- `gpt-5.5-retest/**`
- neutral primary references listed in `refs/allowed-inputs.md`

Task:

1. Select the highest-value open hypothesis from `blind/candidate-angles.md` or `blind/hypotheses.md`.
2. Establish reachability:
   - current hard-fork/version path;
   - transaction or block entry point;
   - whether the attacker controls the relevant bytes/fields;
   - whether checkpoints, compiled hashes, or historical-only paths make the case unreachable.
3. Trace the disagreement pair end to end from input bytes to final accept/reject, citing functions or files rather than relying on line numbers alone.
4. Try to kill the hypothesis with source evidence first:
   - a strict parse before commit;
   - an unconditional validation check;
   - a fail-closed error path;
   - a single canonical object used by both components;
   - an atomic DB transaction;
   - a hard-fork/type gate that makes the path unreachable.
5. If source evidence is insufficient, design the smallest safe contained experiment under `artifacts/` that answers the kill criterion. It must be local-only, must not touch mainnet/testnet/stagenet, and should produce a control case, one mutation case, expected result, actual result, and explanation.
6. Update `blind/hypotheses.md` with the verdict and replayable evidence package: source anchors, reachability status, kill criterion tested, why it did or did not fire, and any experiment path/results used.
7. Append the cycle to `blind/LOG.md`.

Verdicts:

- `killed`: the kill criterion was met.
- `open`: still plausible but missing decisive evidence.
- `promising`: concrete path remains after initial checks.
- `candidate bug`: reachable path appears able to create spendable value or admit a double spend.
- `out of scope`: not a consensus inflation/double-spend issue.

If the verdict is `candidate bug`, stop normal work and follow `../DISCLOSURE.md`.
