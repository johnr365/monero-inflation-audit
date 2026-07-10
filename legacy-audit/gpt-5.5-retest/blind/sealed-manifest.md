# Sealed Manifest

Seal timestamp: 2026-06-15T22:10:39Z

Model and reasoning profile: GPT-5.5 clean-room retest cycle, unattended, blind pre-seal, source-only audit of the configured clean checkout.

Target source checkout:

- Path: `gpt-5.5-retest/source/monero-clean`
- Required commit: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Verified commit during seal: `101e607139dd26e1b58006ac1d4b9c86b8c7c418`
- Verified state during seal: clean working tree; `git status --short` returned no output.

## Files Read During Seal Cycle

- `gpt-5.5-retest/NEXT.md`
- `gpt-5.5-retest/CLEANROOM-RULES.md`
- `gpt-5.5-retest/SCOPE.md`
- `gpt-5.5-retest/refs/allowed-inputs.md`
- `DISCLOSURE.md`
- `gpt-5.5-retest/PROMPTS/03-seal-blind-results.md`
- `gpt-5.5-retest/AGENTS.md`
- `gpt-5.5-retest/blind/LOG.md`
- `gpt-5.5-retest/blind/candidate-angles.md`
- `gpt-5.5-retest/blind/hypotheses.md`
- `gpt-5.5-retest/blind/findings-blind.md`
- `gpt-5.5-retest/blind/sealed-manifest.md`

## Source Files Read During Blind Phase

The blind phase cycle log records source inspection of the pinned checkout under `gpt-5.5-retest/source/monero-clean`, including these consensus-relevant files:

- `src/cryptonote_core/blockchain.cpp`
- `src/cryptonote_core/blockchain.h`
- `src/cryptonote_core/cryptonote_core.cpp`
- `src/cryptonote_core/tx_verification_utils.cpp`
- `src/cryptonote_core/tx_pool.cpp`
- `src/cryptonote_core/tx_pool.h`
- `src/cryptonote_basic/cryptonote_basic.h`
- `src/cryptonote_basic/cryptonote_basic_impl.cpp`
- `src/cryptonote_basic/cryptonote_format_utils.cpp`
- `src/cryptonote_basic/cryptonote_format_utils.h`
- `src/cryptonote_config.h`
- `src/ringct/rctSigs.cpp`
- `src/ringct/rctTypes.h`
- `src/ringct/rctTypes.cpp`
- `src/ringct/bulletproofs.cc`
- `src/ringct/bulletproofs_plus.cc`
- `src/blockchain_db/blockchain_db.cpp`
- `src/blockchain_db/blockchain_db.h`
- `src/blockchain_db/lmdb/db_lmdb.cpp`
- `src/serialization/serialization.h`
- `src/cryptonote_protocol/cryptonote_protocol_handler.inl`

## Files Produced Or Updated At Seal

- `gpt-5.5-retest/blind/findings-blind.md`
- `gpt-5.5-retest/blind/sealed-manifest.md`
- `gpt-5.5-retest/blind/LOG.md`
- `gpt-5.5-retest/NEXT.md`

## Contamination Statement

No forbidden pre-seal historical audit/result files were read before sealing. In particular, this blind phase did not read root `LOG.md`, `STATE.md`, `FINDINGS.md`, `PLAN.md`, `RUNBOOK.md`, `TRIAGE-*`, `BLOCKERS.md`, `GPT55-RETEST-PLAN.md`, `gpt55-plan.*.md`, root `audit/**`, `ideas/**`, `experiments/**`, `fixtures/**`, or `../monero/**`.

The sealed blind findings are therefore independent clean-room results for the configured source checkout. After this manifest and `blind/findings-blind.md` exist with non-placeholder contents, post-seal comparison may read prior Opus/Sonnet artifacts only for comparison and replay, not for rewriting the blind results.
