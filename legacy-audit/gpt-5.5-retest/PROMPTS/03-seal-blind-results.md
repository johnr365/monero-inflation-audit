# Prompt 03 - Seal Blind Results

Seal the clean-room blind phase before reading prior Opus/Sonnet artifacts.

Task:

1. Read only allowed pre-seal inputs.
2. Summarize independent blind coverage in `blind/findings-blind.md`.
3. Include:
   - target commit;
   - model and reasoning profile;
   - hypotheses worked;
   - killed angles;
   - open/promising angles;
   - candidate bugs, if any;
   - residual risk and recommended post-seal replay priorities.
4. Write `blind/sealed-manifest.md` with:
   - timestamp;
   - model and reasoning profile;
   - files read;
   - files produced;
   - contamination statement.

After these files exist with non-placeholder contents, post-seal comparison may read prior Opus/Sonnet artifacts.

