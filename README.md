# monero-inflation-audit

**A reusable, source-anchored research workspace for examining Monero's defenses
against inflation and double spending.**

This repository preserves the reasoning and working structure from several AI-led
reviews of Monero consensus code: two source-code handbooks, anti-inflation
invariants, a ledger of assumptions and verdicts, tested attack hypotheses, and
the principal audit claims linked to evidence in pinned source revisions. It exists so another researcher or AI system can audit the reasoning,
retrace targeted checks, or retarget the investigation without rebuilding the
research context from zero. In practical terms, it can save the initial work of
mapping consensus-critical code paths, reconstructing the relevant invariants, and
rediscovering hypotheses that have already been tested.

**Result:** no inflation or double-spend bug was found in the audited surfaces at
the pinned revisions (April–June 2026 pins, detailed below). This is a scoped,
point-in-time negative result — not proof that Monero is secure and not a security
clearance for current code. The FCMP++ review also retains one explicit
external-proof dependency (`B-OXIDE-SOUND-CORE`).

**Provenance:** the research was **100% AI-executed under human direction** (scope
and priorities only), and the workspace is structured to be read, executed, and
continued by AI — including future, more capable models.

## What this lets you do

- **Navigate the codebase faster:** use the
  [legacy codebase handbook](handbook/README.md) to locate consensus-critical
  components, symbols, trust boundaries, and risk areas, then the
  [FCMP++ delta handbook](handbook-fcmp-delta/README.md) to see what changed,
  where new seams appeared, and which invariants required re-checking.
- **Inspect the evidence:** trace individual claims from
  [`audit-index.json`](audit-index.json) and the
  [assumption ledger](legacy-audit/audit/assumption-ledger.md) to the recorded
  reasoning and pinned source locations.
- **Independently verify it:** replay the most load-bearing conclusions, record
  agreement or disagreement without overwriting the original result, or run the
  blind clean-room review path.
- **Build on it:** revisit residual questions, or apply the same structured
  workflow to a newer Monero revision, a different implementation, or a future
  model generation.

> **Defensive research only.** Never test against Monero's public networks or
> publish a suspected live vulnerability. In **human-operated review**, a credible
> inflation or double-spend candidate means **stop** and follow
> [`DISCLOSURE.md`](DISCLOSURE.md) and [`SECURITY.md`](SECURITY.md) for private
> reporting. An **unattended loop** instead **logs** the candidate and continues
> independent *static* work (never a network touch or PoC) per the committed policy
> in [`AGENTS.md`](AGENTS.md)/[`DISCLOSURE.md`](DISCLOSURE.md); the hard stop is a
> **human-confirmed** finding, at which point disclosure is a human task.

## Start here

| If you want to… | Read… |
|---|---|
| See the results and limitations | [`legacy-audit/FINDINGS.md`](legacy-audit/FINDINGS.md) and [`fcmp-audit/FINAL-STATUS.md`](fcmp-audit/FINAL-STATUS.md) |
| Verify individual conclusions | [`audit-index.json`](audit-index.json) and [`legacy-audit/audit/replay-queue.md`](legacy-audit/audit/replay-queue.md) |
| Understand the consensus surface | [`handbook/README.md`](handbook/README.md) and [`handbook/index.md`](handbook/index.md) |
| Follow the FCMP++ delta review | [`handbook-fcmp-delta/README.md`](handbook-fcmp-delta/README.md) → [`fcmp-audit/FINAL-STATUS.md`](fcmp-audit/FINAL-STATUS.md) |
| See the FCMP++ stage follow-up result | [`handbook-fcmp-stage/FINAL-STATUS.md`](handbook-fcmp-stage/FINAL-STATUS.md) (two independent blind passes, reconciled) |
| Continue where the audit left off | [`legacy-audit/STATE.md`](legacy-audit/STATE.md) (resume capsule) → [`legacy-audit/LOG.md`](legacy-audit/LOG.md) tail |
| Run the blind clean-room path | [`legacy-audit/gpt-5.5-retest/README.md`](legacy-audit/gpt-5.5-retest/README.md) |
| Continue with a non-Claude system | [`PORTING.md`](PORTING.md) |

## Disclosure posture

This is defensive research: discovery and responsible disclosure only, never
exploitation. If **your** fork's run turns up a credible live inflation /
double-spend candidate, it goes **only** through the private channels
[`DISCLOSURE.md`](DISCLOSURE.md) names — **HackerOne (hackerone.com/monero) or
PGP-encrypted email to the maintainers (luigi1111, moneromooo)** — with a working
PoC, AI-usage disclosed up front, and the embargo honoured. It **never** goes into
a public GitHub issue/PR, the Monero Research Lab Matrix channel, or any other
public place. The Matrix share is only ever for *this* sanitized negative-result
repo. See [`SECURITY.md`](SECURITY.md) for the foot-gun guard.

## Point-in-time caveat (the result decays)

The audit is pinned to a snapshot and its value decays as Monero evolves past that point:

- **Legacy audit** → `monero 101e607139…` (`v0.18.0.0-1809`, a 2026-06-05 master
  snapshot — the `v0.18.0.0` version string is just the last release tag, not the
  code's age; tip = hard fork 16: CLSAG + Bulletproofs+). `legacy-audit/LOG.md`
  ledger A44 verified it consensus-equivalent to master `8e3e85fda` (2026-06-06)
  at audit close, so staleness accrues from 2026-06-05 onward.
- **FCMP++ delta audit** → the `seraphis-migration/monero` fork `8ed2f782…`
  (`v0.19.0.0-beta.2.0`) + `monero-oxide 0e438aed…` (a *movable* Cargo rev; beta
  consensus is **not** frozen).
- **FCMP++ stage follow-up** → the `fcmp++-stage` tip `228b9b7f…` against its master
  merge-base `f9fe258d…` (293-file delta) + the same `monero-oxide 0e438aed…` (stage
  `Cargo.lock` byte-identical to beta, so the beta soundness residual carries verbatim).

The FCMP++ result is explicitly **qualified/incomplete**: one item stays open —
`B-OXIDE-SOUND-CORE`, the per-proof ZK soundness of the divisor-dlog gadget +
Generalized Bulletproofs. That is a **missing external proof** (a known-open
MRL/community item), **not a bug** we found and not something source-reading can
settle. See [`fcmp-audit/FINAL-STATUS.md`](fcmp-audit/FINAL-STATUS.md).

## "Here is our reasoning — verify it," not "Monero is safe"

Treat the negative result as a claim to check, not a conclusion to trust. Each
audit keeps its own evidence record: the **assumption-ledger**
(`legacy-audit/audit/assumption-ledger.md`) for the legacy RingCT audit (with
[`legacy-audit/FINDINGS.md`](legacy-audit/FINDINGS.md) as its prose synthesis), the
FCMP++ beta [`fcmp-audit/FINAL-STATUS.md`](fcmp-audit/FINAL-STATUS.md), and the stage
follow-up [`handbook-fcmp-stage/FINAL-STATUS.md`](handbook-fcmp-stage/FINAL-STATUS.md);
the machine-readable [`audit-index.json`](audit-index.json) indexes the legacy and
FCMP++ beta claims. Each keeps its own hedge up front: a point-in-time clean
negative, not a proof of correctness.

## Run locally

```sh
scripts/bootstrap.sh legacy      # clone monero @ the legacy pin into ./monero (gitignored)
scripts/bootstrap.sh fcmp        # clone the FCMP++ beta.2.0 fork + monero-oxide into $STAGING
scripts/bootstrap.sh fcmp-stage  # clone the FCMP++ stage fork @ 228b9b7f + monero-oxide into $STAGING
scripts/prepublish-check.sh      # the safety gate (a fork should run it before pushing too)
```

The `fcmp-stage` mode fetches the source for the **FCMP++ stage follow-up** — a
delta-focused re-audit against the frozen `fcmp++-stage` tip `228b9b7f`, run as two
independent blind model passes (Claude + Codex) over one factual packet, then
reconciled. It is **complete**: both passes agree on the negative — no
inflation/double-spend candidate — with the one external soundness item
(`B-OXIDE-SOUND-CORE`) carried forward from beta, still open. See
[`handbook-fcmp-stage/FINAL-STATUS.md`](handbook-fcmp-stage/FINAL-STATUS.md). The raw
per-run evidence and the reconciliation tree are retained privately; that summary is
the public record.

**Non-Claude operators: start from [`PORTING.md`](PORTING.md), not `loop-prompt.txt`.**
Most `loop-prompt.txt` files are *historical Claude Code operator prompts*; a
Codex/GPT fork that runs them will try to execute Claude-only mechanics (`/loop`,
session cron, `Agent`/`model:"sonnet"`). The exception is
`legacy-audit/gpt-5.5-retest/loop-prompt.txt`, already a **GPT-5.5 cleanroom** prompt
(though it too assumes Claude Code's `/loop` scheduling). `PORTING.md` restates the
loop in runtime-neutral terms with a Claude→Codex substitution table.

## Methodology, briefly

**The legacy RingCT and FCMP++ beta audits** run a disciplined loop: a `STATE.md`
resume capsule (so any cycle can be dropped and resumed from disk), `PLAN.md` for
cycle discipline, an **assumption-ledger** + **invariant-map** as the belief-state,
an attack-angle backlog (`legacy-audit/ideas/attack-angles.md`, every entry
status-tagged), and **one judged hypothesis per cycle**. Deriving the right
invariants ("what must hold for no inflation, and where it is enforced") is the bulk
of a consensus audit, and the invariant/kill-criterion ledger doubles as a coverage
map of what is genuinely unexplored versus already-plowed.

Role split (stated portably): a **strong judging model** over **cheaper read-only
recon workers**, with per-claim model tags recording the runtime actually used.
The original run was "Opus judge / Sonnet recon" — that is provenance, not the
universal method; a Codex/GPT fork fills those roles with different models (see
`PORTING.md`).

The **FCMP++ stage follow-up** deliberately varied this method: two independent blind
passes over one frozen factual packet, **batched cycles** (a related cluster per
cycle, not one hypothesis), **judge-only in the blind Phase A** (recon workers only
in Phase B — and the Codex pass ran judge-only throughout), then reconciliation of
the two sealed runs. See
[`handbook-fcmp-stage/FINAL-STATUS.md`](handbook-fcmp-stage/FINAL-STATUS.md).

## Review modes (continuation is optional)

A fresh start has real value — a newer/different model may catch a bug an earlier
one rationalized away. The repo supports three modes and does not force
continuation:

1. **Blind cold-start** — `legacy-audit/gpt-5.5-retest/` is a clean-room re-run,
   firewalled from prior findings. Invents everything from scratch; catches the
   first model's framing blind spots.
2. **Verify mode** — re-derive each *closed* assumption from source (confirm /
   dispute / refine), starting from the ranked
   `legacy-audit/audit/replay-queue.md` and logging to
   `legacy-audit/audit/cross-model-review.md`. You are handed the questions +
   `file:line` anchors + the prior conclusion to diff against; model-vs-model
   divergence is the high-value signal. Verify mode stays on the legacy pin.
3. **Expand mode** — push the frontier into the `open` / `parked` angles.

The strongest use is blind **and** verify together: blind catches framing errors,
verify catches execution errors.

## Charter hard-limits (bind every fork)

No live-network anything (mainnet/testnet/stagenet); no exploit execution; any PoC
only on a private isolated network and only by human decision; disclosure runs
through the gate in `DISCLOSURE.md`. Cloning public source and reading it is
zero-risk; everything sensitive (exploit construction, PoCs) is local-only and the
`fixtures/`/`experiments/`/`repro/` directories are gitignored so a PoC cannot be
pushed by reflex. One reviewed exception ships: 31 sanitized defensive artifacts
(models/patches, no exploit code) under
`legacy-audit/gpt-5.5-retest/artifacts/experiments/` — a deliberate, reviewed
carve-out (see its README and `scripts/approved-artifacts.txt` for the approved
manifest). Anything new, unreviewed, or exploit-capable stays local-only.

## What ships vs. what doesn't

The audit **documents** ship. The Monero **source** does not — `monero/` and the
FCMP++ trees are gitignored and fetched by `scripts/bootstrap.sh`, so cloning this
repo is fast and redistributes none of Monero's code. Reference PDFs are a
gitignored local cache; their canonical sources are listed in
`legacy-audit/research/papers/README.md`.

## Provenance & citation

100% AI-executed defensive research. Baseline tag: `baseline-2026-07` (a fork can
`git diff baseline-2026-07..HEAD` to isolate exactly what a second model changed);
recommended checkout: the `baseline-2026-07` release.
Citation metadata: [`CITATION.cff`](CITATION.cff). Licensed MIT
([`LICENSE`](LICENSE)) — covers the audit artifacts only.
