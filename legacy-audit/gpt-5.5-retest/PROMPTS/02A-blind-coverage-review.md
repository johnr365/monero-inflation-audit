# Prompt 02A - Blind Coverage Review

Run a clean-room coverage review of the blind hypothesis set.

Inputs allowed before seal:

- `gpt-5.5-retest/source/monero-clean/**`
- `../DISCLOSURE.md`
- `gpt-5.5-retest/**`
- neutral primary references listed in `refs/allowed-inputs.md`

Forbidden before seal:

- prior Opus/Sonnet audit artifacts listed in `CLEANROOM-RULES.md`

Task:

1. Do not compare against prior workspace findings or historical audit artifacts.
2. Review `SCOPE.md`, `refs/source-map.md`, `blind/candidate-angles.md`, and `blind/hypotheses.md`.
3. Build a coverage matrix over consensus inflation and de-facto double-spend surfaces:
   - parsed bytes vs hashed bytes vs verified object;
   - pruned vs unpruned transaction representations;
   - block validation vs mempool validation differences that can affect block acceptance;
   - RingCT amount conservation and range-proof verification;
   - CLSAG/MLSAG input authorization and key-image checks;
   - hard-fork/version/type routing and grandfathering;
   - miner transaction, fees, emission, unlock, and maturity rules;
   - database commit/index/detach/reorg behavior;
   - output/key-image lookup and persistence boundaries;
   - parser/serialization canonicality and error handling.
4. Identify surfaces that are not represented by existing hypotheses, or are represented only weakly.
5. For each missing or weak surface, either:
   - add a new structured hypothesis to `blind/candidate-angles.md`; or
   - add a short residual-risk note explaining why the existing hypotheses already cover it.
6. If new hypotheses are added, rank them relative to the existing open/killed hypotheses and update the next audit cursor in `NEXT.md`.
7. Append the cycle to `blind/LOG.md` with:
   - files inspected;
   - coverage matrix summary;
   - hypotheses added or explicitly not added;
   - contamination status;
   - next action.

This is a breadth checkpoint, not a deep audit. Do not mark a hypothesis killed, promising, or candidate bug unless the coverage review unexpectedly finds decisive evidence. If a credible `candidate bug` appears, stop normal work and follow `../DISCLOSURE.md`.
