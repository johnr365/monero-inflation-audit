# PORTING.md - running this audit under a non-Claude model

**Read this instead of `loop-prompt.txt` if you are not running Claude Code.**
The bulk of this audit was executed by Opus-in-Claude-Code, and those Claude-only
files (`legacy-audit/RUNBOOK.md`, the various `loop-prompt.txt`) stay valid for
continuing the original run. This file restates the loop in **runtime-neutral**
terms so a different model (first target: Codex / GPT-5.5) can fork and re-run it.
The value of a second, architecturally-different model is an **independent
re-derivation of the negative** - and a shot at blind spots one architecture
cannot see in itself.

Model IDs below are a point-in-time snapshot (**as of 2026-07-10**); they age
faster than the harness. The durable part is the *capability roles*. Re-check
current model/Codex docs and pick today's tier-equivalents.

## 0. The one binding constraint

`DISCLOSURE.md` binds any fork **in full**, and its blast radius is *worse* on a
public fork: a PoC committed to a public fork is an instant public disclosure. If
your run finds a credible live inflation/double-spend candidate: **stop, keep the
fork clean, log a `safety-gate` blocker, and disclose privately** (HackerOne or
PGP to the maintainers - see `SECURITY.md`). Never a public issue/PR, never the
Matrix channel. No exploit execution, no live network (mainnet/testnet/stagenet)
ever; PoC only on a private isolated net, and only a human decides to run it.

## 1. Bootstrap + entrypoints

1. `scripts/bootstrap.sh legacy` - clones `monero @ 101e607139…` into `monero/`
   (gitignored). This is the runnable path. (`scripts/bootstrap.sh fcmp` fetches
   the heavier FCMP++ trees for the read-the-docs `fcmp-audit/` evidence.)
2. Per-phase entrypoints (there is no single root `STATE.md`):
   - Legacy inflation audit → `legacy-audit/STATE.md` (resume capsule), then
     `tail -n 120 legacy-audit/LOG.md` + `legacy-audit/audit/invariant-map.md`.
   - Codebase component map → `handbook/README.md` + `handbook/index.md`.
   - FCMP++ delta → `handbook-fcmp-delta/README.md` +
     `handbook-fcmp-delta/inflation-inspection-plan.md`, then `fcmp-audit/FINAL-STATUS.md`.
   - Blind clean-room re-run → `legacy-audit/gpt-5.5-retest/README.md`.

## 2. The per-cycle contract (runtime-neutral)

One judged hypothesis per cycle. Each cycle:
1. **Boot** reads the capsule set (STATE.md + LOG tail + invariant-map.md).
2. **STARTUP RECONCILE**: cross-check the CURSOR against the LOG tail; trust the
   newest logged COMPLETED cycle if they disagree.
3. Work **one** hypothesis with **≤2** recon sweeps.
4. **Persist** ledger/log/cursor; **commit** locally (never push). Disk is the
   only source of truth - the conversation is disposable.

## 3. Role split as *capabilities*, not products

The audit uses a **strong judging model** over **cheaper read-only recon workers**:

- **Judge** owns all judgment: hypothesis promote/kill, any "invariant is safe /
  close it" verdict, cryptographic reasoning, every completeness/absence verdict.
- **Recon** does mechanical work only: locate symbols/call-sites, inventory every
  check in a function, build coverage grids, summarize a function. It returns
  evidence with a coverage proof; it never closes a security question.
- Completeness tasks ("list EVERY check / ALL call sites / ANY bypass") are where
  misses are silent and where an inflation bug lives (the missing check, the
  unhandled version branch). Give those the extra discipline: the judge defines
  the grid axes, recon fills cells with `file:line` + quoted anchors, and for the
  load-bearing enumerations double-cover with two differently-briefed recon runs.

If your runtime has no sub-agent mechanism, one model plays both roles serially -
the completeness discipline still applies.

## 4. Claude → Codex substitution table (as of 2026-07-10)

| Claude Code (original run) | Codex / GPT equivalent |
|---|---|
| `/loop 20m …` skill | Codex thread automation every ~20 min |
| session cron | Codex app automation, or a CLI wrapper around `codex exec resume` |
| `Agent` w/ `model:"sonnet"` subagents | Codex custom agents in `.codex/agents/*.toml` |
| Sonnet recon worker | `gpt-5.4-mini` read-only explorer (low/med effort) → `.codex/agents/explorer-mini.toml` |
| Opus judge | `gpt-5.5` main thread / verifier (high effort) → `.codex/agents/verifier.toml` |
| `CronList` / `CronDelete` | Codex automations pane, or explicit shell process mgmt for CLI loops |
| `/clear` + relaunch | Codex `resume` / thread automation + the disk-first boot capsule |

**Recon tiers, honestly.** `gpt-5.4-mini` (low/med effort) is the default low-cost
recon worker for mechanical greps / call-site inventory / summaries. For
**completeness-sensitive** sweeps ("find EVERY check / ALL call sites / ANY
bypass"), escalate to `gpt-5.4` (medium) OR double-cover with two differently-
briefed `gpt-5.4-mini` agents. Require `gpt-5.5` (high effort) judgment before any
invariant is closed. `gpt-5.4-mini` is **role-comparable** to the original run's
Sonnet recon tier, not capability-equivalent - do not assume otherwise.

The two agent files (`.codex/agents/explorer-mini.toml`, `verifier.toml`) are
starting configs; field names differ across Codex versions - adapt them to your
`codex` build.

## 5. Verify vs. expand mode

- **Verify mode** (the scientific point of a second model): re-derive a *closed*
  assumption from the pinned source and record confirm / dispute / refine - do NOT
  take the ledger on trust. Start from `legacy-audit/audit/replay-queue.md` (ranked
  load-bearing closes) and log to `legacy-audit/audit/cross-model-review.md`
  (append-only; never overwrite the ledger). Set `MODE: verify` in STATE.md.
  **Verify mode MUST stay on the pin `101e607139…`** for an apples-to-apples replay.
- **Expand mode**: push the frontier into the `open` / `parked` angles in
  `legacy-audit/ideas/attack-angles.md` (every entry is status-tagged). Only expand
  mode may advance the pin - and if it does, that is a **new** point-in-time result,
  not a re-verification of the old one. Say so in LOG/STATE.
- **Blind cold-start** is a third path, already built at
  `legacy-audit/gpt-5.5-retest/` (clean-room, firewalled from prior findings).

## 6. Provenance tag + cross-model disclosure

Tag the **judging** model on every closed/disputed claim: `[judge: gpt-5.5]` /
`[judge: opus-4.8]`. Once a fork runs, the ledger/log/invariant-map hold claims
from more than one author model; without the tag you cannot tell one model's belief
from another's, or locate divergence. Use it from cycle 1.

`DISCLOSURE.md` section 3's mandatory AI-usage disclosure now spans **≥2 models**:
any report from the fork must disclose **all** contributing models - the original
Opus run **and** every reviewing model - at every stage.
