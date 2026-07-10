# monero-inflation-audit

**An open, AI-continuable audit harness for Monero consensus — plus a
point-in-time negative result.**

This is **not** a vulnerability report and **not** a security clearance for
Monero. It is a defensive-research artifact: a component risk-map, a ledger of
anti-inflation invariants and the assumptions checked and refuted so far, and a
runnable, cross-model audit loop. It found **no** inflation or double-spend bug.
The result is a *point-in-time clean negative for the audited surface at the
pinned commits* — nothing more. It is published so other operators (and their
newer AI models) get a running start instead of a cold one, and so the reasoning
can be independently verified.

The whole audit was carried out **100% by AI models** under human direction
(scope/priorities only). It is structured to be read, executed, and continued by
AI — including future, more capable ones.

## Disclosure posture (read first)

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
  ledger A44
  verified it consensus-equivalent to master `8e3e85fda` (2026-06-06) at audit
  close, so staleness accrues from 2026-06-05 onward.
- **FCMP++ delta audit** → the `seraphis-migration/monero` fork `8ed2f782…`
  (`v0.19.0.0-beta.2.0`) + `monero-oxide 0e438aed…` (a *movable* Cargo rev; beta
  consensus is **not** frozen).

This is **not** a standing all-clear for current Monero. The FCMP++ result is
explicitly **qualified/incomplete**: one item stays open — `B-OXIDE-SOUND-CORE`,
the per-proof ZK soundness of the divisor-dlog gadget + Generalized Bulletproofs.
That is a **missing external proof** (a known-open MRL/community item), **not a
bug** we found and not something source-reading can settle. See
[`fcmp-audit/FINAL-STATUS.md`](fcmp-audit/FINAL-STATUS.md).

## "Here is our reasoning — verify it," not "Monero is safe"

The negative result is a weaker, decaying asset than the harness. Treat it as a
claim to check, not a conclusion to trust. [`legacy-audit/FINDINGS.md`](legacy-audit/FINDINGS.md)
keeps its own hedge up front: the audit is a point-in-time clean negative, not a
proof of correctness. The single source of truth for evidence is the
**assumption-ledger** (`legacy-audit/audit/assumption-ledger.md`), not the prose
synthesis.

## Get started

```sh
scripts/bootstrap.sh legacy      # clone monero @ the legacy pin into ./monero (gitignored)
scripts/prepublish-check.sh      # the safety gate (a fork should run it before pushing too)
```

**Non-Claude operators: start from [`PORTING.md`](PORTING.md), not `loop-prompt.txt`.**
The `loop-prompt.txt` files are the *historical Claude Code operator prompts*; a
Codex/GPT fork that runs them will try to execute Claude-only mechanics (`/loop`,
session cron, `Agent`/`model:"sonnet"`). `PORTING.md` restates the loop in
runtime-neutral terms with a Claude→Codex substitution table.

### Per-phase entrypoint map

| To read… | Start at |
|---|---|
| The legacy inflation audit | `legacy-audit/STATE.md` (resume capsule) → `legacy-audit/LOG.md` tail + `legacy-audit/audit/invariant-map.md` |
| The codebase component map | `handbook/README.md` + `handbook/index.md` |
| The FCMP++ delta | `handbook-fcmp-delta/README.md` + `handbook-fcmp-delta/inflation-inspection-plan.md` → `fcmp-audit/FINAL-STATUS.md` |
| A blind clean-room re-run | `legacy-audit/gpt-5.5-retest/README.md` |
| Running it under a non-Claude model | `PORTING.md` |
| The machine-readable claim index | `audit-index.json` (schema: `audit-index.schema.json`) |

## Methodology, briefly

The audit runs a disciplined loop: a `STATE.md` resume capsule (so any cycle can
be dropped and resumed from disk), `PLAN.md` for cycle discipline, an
**assumption-ledger** + **invariant-map** as the belief-state, an attack-angle
backlog (`legacy-audit/ideas/attack-angles.md`, every entry status-tagged), and
**one judged hypothesis per cycle**. The highest-value artifact is not the "no bug
found" headline — it is the invariant/kill-criterion ledger: deriving the right
invariants ("what must hold for no inflation, and where it is enforced") is the
bulk of a consensus audit, and it doubles as a coverage map of what is genuinely
unexplored versus already-plowed.

Role split (stated portably): a **strong judging model** over **cheaper read-only
recon workers**, with per-claim model tags recording the runtime actually used.
The original run was "Opus judge / Sonnet recon" — that is provenance, not the
universal method; a Codex/GPT fork fills those roles with different models (see
`PORTING.md`).

## Three ways to use this (continuation is optional)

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
`git diff baseline-2026-07..HEAD` to isolate exactly what a second model changed).
Citation metadata: [`CITATION.cff`](CITATION.cff). Licensed MIT
([`LICENSE`](LICENSE)) — covers the audit artifacts only.
