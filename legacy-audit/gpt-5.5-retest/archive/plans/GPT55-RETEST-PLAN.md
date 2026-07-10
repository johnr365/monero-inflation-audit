# GPT-5.5 Clean-Room Retest Folder Plan

## Summary

Set up a new root subfolder named `gpt-5.5-retest/` that contains an independent GPT-5.5 audit harness. Difficulty is **moderate but very manageable**: mostly documentation, prompt design, folder scaffolding, and process discipline. The main risk is not technical setup; it is **contamination** from prior Opus results.

Use a **strict blind first pass**:
- GPT-5.5 may read `../monero`, `../DISCLOSURE.md`, neutral primary specs, and files inside `gpt-5.5-retest/`.
- GPT-5.5 must not read `../audit/`, `../ideas/`, `../FINDINGS.md`, `../LOG.md`, `../STATE.md`, `../TRIAGE-*`, or prior experiment outputs until after it writes a sealed blind report.
- All GPT-5.5 outputs go under `gpt-5.5-retest/`; no edits to existing Opus artifacts.

## Key Changes

Create this tree:

```text
gpt-5.5-retest/
  README.md
  CLEANROOM-RULES.md
  SCOPE.md
  PROMPTS/
    00-bootstrap-blind.md
    01-blind-angle-generation.md
    02-blind-deep-audit-cycle.md
    03-seal-blind-results.md
    04-compare-against-opus.md
    05-replay-prior-claims.md
  blind/
    LOG.md
    candidate-angles.md
    hypotheses.md
    findings-blind.md
    sealed-manifest.md
  replay/
    replay-queue.md
    cross-model-review.md
    a-entry-retests/
  artifacts/
    experiments/
    fixtures/
    results/
  refs/
    allowed-inputs.md
    source-map.md
```

Folder purpose:
- `README.md`: operator entrypoint, explains phases and commands.
- `CLEANROOM-RULES.md`: strict anti-contamination policy and allowed/forbidden reads.
- `SCOPE.md`: neutral charter: find Monero inflation/double-spend bugs on pinned `monero` source.
- `PROMPTS/`: copy-paste prompts for each GPT-5.5 step.
- `blind/`: GPT-5.5's initial independent work, before seeing Opus results.
- `replay/`: post-blind comparison and A1-A56 retesting.
- `artifacts/`: GPT-5.5-only scripts, fixtures, and outputs.
- `refs/`: neutral maps of allowed source inputs, not Opus conclusions.

## Workflow

1. **Bootstrap**
   - Create `gpt-5.5-retest/` and the scaffold above.
   - Include only neutral context: pinned commit, disclosure posture, current branch scope, and source path.
   - Do not copy Opus findings, A-number summaries, invariant conclusions, or triage verdicts into the blind materials.

2. **Blind Angle Generation**
   - Run GPT-5.5 with `PROMPTS/00-bootstrap-blind.md`.
   - GPT-5.5 reads only allowed inputs and produces `blind/candidate-angles.md`.
   - Goal: independently generate likely inflation/double-spend angles without seeing what Opus closed.

3. **Blind Deep Audit**
   - GPT-5.5 works its own top-ranked angles using `PROMPTS/02-blind-deep-audit-cycle.md`.
   - Each cycle writes only to `blind/LOG.md`, `blind/hypotheses.md`, and optional `artifacts/`.
   - Each hypothesis must include reachability, disagreement pair, evidence, kill criteria, and verdict.

4. **Seal Blind Results**
   - Before revealing Opus work, GPT-5.5 writes `blind/findings-blind.md`.
   - Write `blind/sealed-manifest.md` with timestamp, files produced, and a statement that forbidden files were not used.
   - After this point, the blind phase is immutable except typo fixes clearly marked as post-seal.

5. **Compare Against Opus**
   - GPT-5.5 may now read Opus artifacts: `audit/assumption-ledger.md`, `ideas/hypotheses.md`, `ideas/attack-angles.md`, `FINDINGS.md`, `LOG.md`.
   - Produce `replay/cross-model-review.md`:
     - blind angles that match Opus coverage;
     - blind angles that are genuinely novel;
     - Opus claims GPT-5.5 disputes;
     - Opus claims GPT-5.5 wants to retest empirically.

6. **Replay Prior Claims**
   - Create `replay/replay-queue.md`, ranked from highest risk to lowest:
     - balance/range binding;
     - key-image uniqueness/subgroup;
     - CLSAG scalar and commitment binding;
     - BP+ transcript and batch soundness;
     - parse/canonicality;
     - DB atomicity and output-index lifecycle;
     - block money and coinbase rules;
     - version routing and fast paths.
   - Retest A1-A56 in batches, writing one file per retested claim under `replay/a-entry-retests/`.
   - Each retest must say `confirm`, `dispute`, or `refine`, with source anchors and whether it was blind-derived or Opus-guided.

## Anti-Contamination Rules

- Blind prompts must explicitly forbid reading prior result files.
- The allowed pre-seal inputs are:
  - `../monero/`
  - `../DISCLOSURE.md`
  - `gpt-5.5-retest/**`
  - primary papers only if copied/listed neutrally in `refs/allowed-inputs.md`
- Forbidden pre-seal inputs:
  - `../audit/**`
  - `../ideas/**`
  - `../FINDINGS.md`
  - `../LOG.md`
  - `../STATE.md`
  - `../TRIAGE-*`
  - `../experiments/**`
  - `../fixtures/**`
- Any accidental exposure must be logged in `blind/LOG.md`, and that cycle should be marked contaminated.
- The first comparison with Opus happens only after `blind/sealed-manifest.md` exists.

## Test / Acceptance Plan

- Verify the scaffold exists and all prompts point outputs only inside `gpt-5.5-retest/`.
- Dry-read `PROMPTS/00-bootstrap-blind.md` to ensure it does not reveal Opus conclusions.
- Confirm no blind-phase file includes A-number verdicts or Opus result summaries.
- After the blind phase, check `blind/sealed-manifest.md` exists before opening comparison phase.
- Final success criteria:
  - GPT-5.5 produces an independent blind angle list;
  - GPT-5.5 produces at least one sealed blind findings file;
  - post-seal comparison maps GPT-5.5 results against A1-A56;
  - any novel or disputed angle is clearly promotable into the main project without editing Opus artifacts.

## Assumptions

- Folder name: `gpt-5.5-retest/`.
- First objective: **find blind spots**, not fastest replay.
- Blindness level: **strict blind** until sealed results are written.
- The existing `monero/` checkout remains the shared source target.
- Existing Opus files remain read-only during GPT-5.5 retesting.

