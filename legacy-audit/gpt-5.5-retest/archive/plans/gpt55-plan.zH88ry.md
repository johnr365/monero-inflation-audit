# GPT-5.5 Clean-Room Retest Plan

## Summary

Create a fresh `gpt-5.5-retest/` subfolder for an independent GPT-5.5 Monero inflation-bug search, while preserving all existing Opus/Sonnet work untouched. The first phase will be strict blind: GPT-5.5 may inspect only the pinned Monero source, disclosure policy, and new retest folder until it seals its own findings. Existing research becomes useful only after the blind seal, as replay/comparison input.

Because a draft scaffold was accidentally created before planning was clarified, implementation should first inspect `gpt-5.5-retest/` and recreate it from this approved plan only if the folder still contains generated scaffold content. Do not use broad cleanup commands such as `git clean`.

## Key Changes

- Inspect the current untracked `gpt-5.5-retest/` scaffold with `git status --short gpt-5.5-retest/` and a file listing. Delete/recreate it only if it still contains generated scaffold files; if user-authored edits are present, stop and ask before deleting.
- Add a clean-room workspace with:
  - `README.md` as the operator entrypoint.
  - `CLEANROOM-RULES.md` with allowed and forbidden reads.
  - `SCOPE.md` with neutral inflation/double-spend charter.
  - `PROMPTS/` containing staged GPT-5.5 prompts.
  - `blind/` for independent GPT-5.5 outputs.
  - `replay/` for post-seal comparison against Opus/Sonnet.
  - `artifacts/` for GPT-5.5-only experiments, fixtures, and results.
  - `refs/` for neutral source maps and allowed primary references.
- Pre-seal allowed inputs:
  - `../monero/**`
  - `../DISCLOSURE.md`
  - `gpt-5.5-retest/**`
  - neutral primary references explicitly listed in `refs/allowed-inputs.md`; these must be original papers, specs, upstream docs, or in-tree Monero docs, not prior workspace summaries, notes, READMEs, or derived conclusions.
- Pre-seal forbidden inputs:
  - prior audit/result files such as `../audit/**`, `../ideas/**`, `../FINDINGS.md`, `../LOG.md`, `../STATE.md`, `../TRIAGE-*`, `../experiments/**`, and `../fixtures/**`.

## Workflow

- **Blind bootstrap:** GPT-5.5 confirms the pinned Monero commit, records neutral source entry points, and logs the run without reading prior research. If `../monero` is dirty or not at `101e607139dd26e1b58006ac1d4b9c86b8c7c418`, record the mismatch and stop before audit.
- **Blind angle generation:** GPT-5.5 independently generates candidate inflation/double-spend angles ranked by disagreement potential.
- **Blind deep audit:** GPT-5.5 works one hypothesis per cycle, recording reachability, source anchors, kill criteria, evidence, and verdict.
- **Blind seal:** GPT-5.5 writes non-placeholder `blind/findings-blind.md` and `blind/sealed-manifest.md`; blind results become immutable except clearly marked post-seal errata. The manifest must include timestamp, model/profile, files read, files produced, and contamination statement.
- **Post-seal comparison:** GPT-5.5 may read prior Opus/Sonnet artifacts and produce `replay/cross-model-review.md`.
- **Replay prior claims:** GPT-5.5 retests A1-A56 in ranked batches, marking each as `confirm`, `dispute`, or `refine`.

## Search Strategy

- Use a disagreement-pair strategy, not passive file reading: look for places where parsing, hashing, verification, batching, version routing, database indexing, or block accounting could interpret the same transaction differently.
- For each candidate, force a falsifiable hypothesis with broken invariant, reachable hard-fork/version path, exact source anchors, exploit preconditions, and kill criteria.
- Prioritize angles that can create spendable value or admit a double spend: balance/range binding, key-image uniqueness and subgroup checks, CLSAG binding, Bulletproofs+ transcript/batch soundness, canonical serialization, DB atomicity/output lifecycle, coinbase/fee/emission accounting, and fast-path/version exceptions.
- Prefer source-level proof first, then small contained experiments under `artifacts/` only when they resolve a concrete hypothesis. Do not build exploit-capable public artifacts or run against any live network.

## Hypothesis Generation Process

- Start each generation pass with a neutral surface inventory from the pinned source: transaction parse/hash paths, semantic validation, RingCT verification, block validation, DB commit/index paths, hard-fork gates, fast paths, and error handling.
- For each surface, enumerate expected invariants in plain terms: no extra spendable output, no duplicate spend, no unbounded hidden amount, no mismatch between verified object and committed/stored object, no fee/emission over-credit.
- Convert each invariant into disagreement questions:
  - Can parser A accept bytes that verifier B assumes impossible?
  - Can hash/ID code bind a different object than validation code checks?
  - Can batch verification accept a proof shape single verification would reject?
  - Can version or hard-fork routing skip a check required by the current tx type?
  - Can DB commit/index/pop/reorg code store or return a different spendable set than validation approved?
  - Can fee, reward, or emission accounting credit more than the transaction balance permits?
- Write each candidate as a structured hypothesis before investigating deeply:
  - `Title`
  - `Invariant at risk`
  - `Disagreement pair`
  - `Reachability path`
  - `Why inflation/double-spend could result`
  - `Source anchors to inspect`
  - `Predicted failure mode`
  - `Kill criteria`
  - `Minimum evidence needed for candidate-bug status`
- Rank hypotheses before testing by impact, reachability, novelty, source uncertainty, and how cheaply the kill criteria can be checked.
- Keep separate lists for `open`, `killed`, `promising`, `candidate bug`, and `out of scope`; do not delete killed ideas, because post-seal comparison needs the negative coverage.

## Hypothesis Testing Process

- Test one hypothesis per cycle. Do not mix multiple claims in one cycle unless one directly resolves the other.
- First establish reachability:
  - current hard-fork/version path;
  - transaction or block entry point;
  - whether the attacker controls the relevant bytes/fields;
  - whether checkpoints, compiled hashes, or historical-only paths make the case unreachable.
- Then trace the disagreement pair end to end from input bytes to final accept/reject, citing functions or files rather than relying on line numbers alone.
- Try to kill the hypothesis with source evidence first:
  - a strict parse before commit;
  - an unconditional validation check;
  - a fail-closed error path;
  - a single canonical object used by both components;
  - an atomic DB transaction;
  - a hard-fork/type gate that makes the path unreachable.
- If source evidence is insufficient, design the smallest safe contained experiment that answers the kill criterion. The experiment must be local-only, must not touch mainnet/testnet/stagenet, and should produce a control case, one mutation case, expected result, actual result, and explanation.
- Record every test result with a verdict:
  - `killed`: the kill criterion was met.
  - `open`: still plausible but missing decisive evidence.
  - `promising`: concrete path remains after initial checks.
  - `candidate bug`: reachable path appears able to create spendable value or admit a double spend.
  - `out of scope`: not a consensus inflation/double-spend issue.
- Every verdict must include a replayable evidence package: source anchors, reachability status, the kill criterion tested, why it did or did not fire, and any experiment path/results used.
- Any `candidate bug` stops normal work and switches to `../DISCLOSURE.md`; do not continue broad exploration in the same cycle.

## Test Plan

- Verify `gpt-5.5-retest/` exists with the intended tree only.
- Dry-read all pre-seal prompts to confirm they do not reveal Opus/Sonnet conclusions.
- Confirm the blind prompts require structured hypotheses with invariant, disagreement pair, reachability, kill criteria, and minimum evidence.
- Confirm the deep-audit prompt enforces one hypothesis per cycle and records a clear verdict.
- Confirm blind files contain no A-number verdicts, prior hypothesis statuses, or copied Opus summaries.
- Confirm post-seal prompts require non-placeholder `blind/findings-blind.md` and `blind/sealed-manifest.md` before reading prior artifacts.
- Confirm the seal manifest includes timestamp, model/profile, files read, files produced, and contamination statement.
- Confirm all outputs are directed inside `gpt-5.5-retest/` and no existing Opus/Sonnet files are edited.

## Assumptions

- Workspace location: `gpt-5.5-retest/` inside the current repo.
- First phase: strict blind, not guided replay.
- Existing accidental scaffold: inspect first, then remove/recreate only if it still contains generated scaffold content; user-authored edits must not be deleted without approval.
- Existing `monero/` checkout remains the source target at commit `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
- Existing Opus/Sonnet research is valuable, but only after GPT-5.5 seals an independent blind result.
