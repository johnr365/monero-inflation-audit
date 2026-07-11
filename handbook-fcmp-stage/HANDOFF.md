# handbook-fcmp-stage — HANDOFF

**Phase:** factual substrate generated + hashed. The two independent model runs consume it
from `fcmp-stage-audit/runs/{claude,codex}/`; reconciliation merges them privately.

**Entry points**
- Design + safety of record: `~/fcmp-stage-audit-plan.md`.
- Pins: `pins.md`. Reproduce packets: `input/GENERATION.md` → `input/tools/regen-check.sh`.
- Blind phase reads `input/phase-a/` only; `input/phase-b/` is introduced after the Phase-A
  checkpoint (identity + time recorded in the run seal).

**State**
- Substrate: generated deterministically, both packet `MANIFEST.json` hashed, regen-check OK.
- Read-only source exports at `hb-staging/exports/{stage,beta,stage-base,beta-base}`
  (gitignored; canonical inventory hashes in `input/GENERATION.md`).
- Blinding on this host: **procedural-only** (object-level sanitized repo + procedural
  filesystem deny-read; no unprivileged sandbox), operator-approved, recorded per run.

**Next:** stand up the sanitized Phase-A base + independent run clones, then the Claude
run (Phase A → Phase B → seal), then the Codex run, then reconciliation.
