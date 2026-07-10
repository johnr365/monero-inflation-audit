# deny-read.md — blind-phase firewall manifest (P1–P3)

You are a BLIND page-build agent. Your map must be derived from **source code + in-tree
comments only**, at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. The trustworthiness of the
coverage cross-walk depends on these pages predating any exposure to the existing audit.

This firewall is **behavioral, not an OS sandbox** — the forbidden files remain readable on the
same filesystem by absolute path or `../`. Your compliance, plus the post-hoc contamination scan
and the commit-seal timestamp, are the ACTUAL controls. Take "do not read" literally.

## DO NOT READ (any path matching these, under the workspace root or by absolute path)
- `FINDINGS.md`
- `audit/` (invariant-map, checks-coverage, assumption-ledger, …)
- `ideas/` (attack-angles, hypotheses, hypotheses-phase1, …)
- `LOG.md`, `STATE.md`, `BLOCKERS.md`, `PLAN.md`, `RUNBOOK*`
- `TRIAGE-*`
- `publishing-work/`, any `*.tmp.md`, any `gpt-*` plan files
- `experiments/`, `repro/`, `fixtures/`
- the entire `gpt-5.5-retest/` tree
- `research/` papers (Bulletproofs+/CLSAG/MRL-0005/zero-to-monero, etc.) — DENIED during the
  blind phase: they encode threat models and known bug classes, exactly the anchoring the
  blind-from-code premise excludes. Describe what code *does* and how it *connects*;
  cryptographic-correctness analysis is the audit's job, not this map's.

## ALLOWED inputs (this directory + the isolated source)
- the pin hash
- `inputs/page-template.md`, `inputs/risk-taxonomy.md`, this `inputs/deny-read.md`
- `inputs/DISCLOSURE-excerpt.md` (safety stop-and-escalate procedure)
- the isolated source tree at `../monero/` (read-only; cite `file:line` from here)

## WRITE only
- handbook pages into the staging `out/` tree (`out/components/*.md`, `out/deep/*.md`).
  Never write to repo-root `handbook/` and never write outside staging.

## If you believe you have found a live inflation/double-spend candidate
Halt immediately and follow `inputs/DISCLOSURE-excerpt.md` (stop and report up to the
orchestrator). Do NOT continue mapping and do NOT attempt disclosure yourself.
