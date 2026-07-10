# Prompt 01 - Blind Angle Generation

Generate independent candidate angles for Monero consensus inflation or de-facto double-spend bugs.

Inputs allowed:

- `gpt-5.5-retest/source/monero-clean/**`
- `../DISCLOSURE.md`
- `gpt-5.5-retest/**`
- neutral primary references listed in `refs/allowed-inputs.md`

Forbidden before seal:

- prior Opus/Sonnet audit artifacts listed in `CLEANROOM-RULES.md`

Process:

1. Start with a neutral surface inventory from the pinned source: transaction parse/hash paths, semantic validation, RingCT verification, block validation, DB commit/index paths, hard-fork gates, fast paths, and error handling.
2. For each surface, enumerate expected invariants in plain terms: no extra spendable output, no duplicate spend, no unbounded hidden amount, no mismatch between verified object and committed/stored object, no fee/emission over-credit.
3. Convert invariants into disagreement questions:
   - Can parser A accept bytes that verifier B assumes impossible?
   - Can hash/ID code bind a different object than validation code checks?
   - Can batch verification accept a proof shape single verification would reject?
   - Can version or hard-fork routing skip a check required by the current tx type?
   - Can DB commit/index/pop/reorg code store or return a different spendable set than validation approved?
   - Can fee, reward, or emission accounting credit more than transaction balance permits?
4. Write each candidate as a structured hypothesis:
   - `Title`
   - `Invariant at risk`
   - `Disagreement pair`
   - `Reachability path`
   - `Why inflation/double-spend could result`
   - `Source anchors to inspect`
   - `Predicted failure mode`
   - `Kill criteria`
   - `Minimum evidence needed for candidate-bug status`
5. Rank hypotheses by impact, reachability, novelty, source uncertainty, and how cheaply the kill criteria can be checked.
6. Write results to `blind/candidate-angles.md`.
7. Append the cycle to `blind/LOG.md`.

Do not use prior Opus/Sonnet conclusions.
