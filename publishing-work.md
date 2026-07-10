# publishing-work.md - pre-publication checklist

> **STATUS: HISTORICAL — checklist executed; publication completed 2026-07-10 (`baseline-2026-07`).**
>
> This file is retained as a record of the publication process, not as pending work. The
> checkboxes below were deliberately left as-written rather than retro-checked. File paths
> herein reflect the pre-publication workspace layout - many have since moved, mostly under
> `legacy-audit/` (e.g. `STATE.md`, `PLAN.md`, `FINDINGS.md`, `RUNBOOK.md`,
> `ideas/attack-angles.md`, `audit/*.md`, `research/papers/README.md`). `DISCLOSURE.md` is
> the binding disclosure policy and overrides this file: wherever this file says a live
> finding "goes to MRL first," that means privately to the Monero project via HackerOne
> (`hackerone.com/monero`) or PGP-encrypted email to maintainers per `DISCLOSURE.md` -
> **never** the public MRL Matrix channel or any other public venue.

**Status: PUBLISH is gated; PREP is not.** This file is what needs doing *before* this
workspace could go public on GitHub. Split it two ways:

- **Safe to do now (while Phase 2 runs):** privacy hardening (§1), the `.gitignore` and
  `scripts/prepublish-check.sh` work, the doc scaffolds (`PORTING.md`, `.codex/agents/*`,
  `audit/cross-model-review.md`, `audit/replay-queue.md`, README draft). These prepare the
  repo without committing to anything irreversible and don't touch the live hunt. **Caveat
  on the README draft:** scaffolding it now is fine, but its final negative-result language
  (§3) must stay placeholder/guarded - e.g. "[PENDING §0: clean-negative not yet
  confirmed]" - until §0 passes; do not bake in a settled "negative result" claim while
  Phase 2 can still overturn it.
- **Hard-gated until the research is complete (§0):** the actual publish/push, the
  baseline tag, and any final negative-result claim (including un-guarding the README's
  negative-result language). These wait on the clean-negative gate and a human decision -
  never executed by the unattended loop.

Doing prep early is fine and encouraged; just don't cross from prep into publish while
Phase 2 (or any live-bug hunt) is still in progress.

The framing to publish under, when the time comes: **"an open, AI-continuable audit
harness for Monero consensus, plus a point-in-time negative result"** - NOT a
vulnerability report, NOT a security clearance for Monero.

---

## 0. Hard gate (must hold before PUBLISH - not before prep)

> Scope note: this gate blocks the **publish/push** actions and any settled negative-result
> claim (per the prep/publish split at the top). It does NOT block the safe prep in §1-§4
> (privacy hardening, scaffolds, guarded README draft), which proceed while Phase 2 runs.

- [ ] **Result is a clean negative at publish time.** If Phase 2 or a fork has found a
      live inflation/double-spend bug, STOP. That goes to the Monero Research Lab first
      under `DISCLOSURE.md` / Monero's VRP, never to a public repo. Publishing is only
      safe *because* the result is negative. Re-confirm this immediately before publishing.
- [ ] Re-read `DISCLOSURE.md` top to bottom; it is the binding constraint and overrides
      anything in this file.

## 1. Privacy / foot-gun hardening (do FIRST)

- [ ] **Add `fixtures/`, `experiments/`, AND `repro/` contents to `.gitignore`.**
      `DISCLOSURE.md` designates fixtures/experiments as local-only (exploit construction,
      inflationary-tx PoCs); `repro/` is the same category (reproduction artifacts) and is
      equally a place a PoC would land. All three are currently empty, untracked, and NOT
      ignored - so a future PoC could get pushed by reflex. Ignore the contents but keep the
      dirs (e.g. `.gitkeep` + `fixtures/*` / `experiments/*` / `repro/*`). Note: `DISCLOSURE.md`
      §2 only names fixtures/ and experiments/ explicitly - either extend its wording to
      cover repro/ too, or confirm repro/ is meant for sanitized-only output.
- [ ] Grep the whole tree for anything that demonstrates *acceptance* of an inflationary
      tx/proof (vs. sanitized control/rejection cases, which are fine to circulate per
      `DISCLOSURE.md` §2). Confirm none of it is tracked.
- [ ] Sweep for accidental secrets / local paths / personal identifiers in tracked files
      (the workspace was built for AI continuation, not public consumption, so check).
- [ ] Confirm `.gitignore` still excludes `/monero/`, `md2html/`, `.claude/`, rendered
      HTML, and cached PDFs - and that nothing private slipped in outside those.
      **Do NOT, by symmetry with `.claude/`, gitignore `.codex/`** - `.claude/` is Claude
      session state (correctly ignored), but `.codex/agents/*.toml` (§4a) are intended
      deliverables that must ship for a Codex fork to work. Same for the new scaffold docs
      (`PORTING.md`, `audit/replay-queue.md`, `audit/cross-model-review.md`): tracked, not
      ignored.
- [ ] **Make the privacy sweep a runnable artifact, not a manual ritual.** Add
      `scripts/prepublish-check.sh` (and document the command block in the README) that
      fails loudly on any of: tracked PoC/repro artifacts (`git ls-files fixtures experiments repro`
      returns anything but `.gitkeep`); operator home paths in tracked files
      (grep for `/Users/<name>` and `/home/<name>` - parameterize on `$HOME`, don't hard-code
      one operator); tracked `.claude/`, rendered `*.html`, `*.pdf`, or `monero/`; plus a
      `git status --ignored` and `git ls-files | sort` review for sensitive paths. Run it
      as the last gate before every publish/push, and have the fork run it too (a public
      fork can re-leak just as easily). Keep this checklist phrased with placeholder home
      paths only, so the sweep does not flag the plan doc itself.

## 2. Replication bootstrap (make a cold fork actually runnable)

- [ ] Add a one-line bootstrap note: clone monero at the pinned commit
      `101e607139dd26e1b58006ac1d4b9c86b8c7c418` (`v0.18.0.0-1809`) into `monero/`, then
      start from `STATE.md`. `/monero/` is gitignored, so a forker needs this or they're stuck.
- [ ] Verify the startup path works from a clean clone: `STATE.md` + `tail -n 120 LOG.md`
      + `audit/invariant-map.md` should be enough for a fresh model to resume. Test it.
- [ ] Record the reference-paper sources (already in `research/papers/README.md`) so the
      gitignored PDFs are reproducible from the manifest.

## 3. README / positioning (lead with this)

- [ ] Write a top-level README that frames the repo as an **AI-continuable audit harness +
      point-in-time negative result**.
- [ ] Lead with the **disclosure posture**: this is defensive research; if a forker's run
      finds a live bug, it goes to MRL first, never public. Link `DISCLOSURE.md`.
- [ ] State the **point-in-time caveat** loudly: audit is pinned to a 2026-06-05 master
      snapshot (`101e60713`) bearing a v0.18.0.0-derived version string, not actual 2022-era code;
      value decays as Monero evolves; this is NOT a standing all-clear for current Monero.
- [ ] Frame the negative result as **"here is our reasoning, verify it"** not "Monero is
      safe." Keep `FINDINGS.md`'s existing "PHASE-1 negative, NOT final" hedging up front.
- [ ] Explain the methodology briefly so a newcomer (and their AI) gets the loop model:
      `STATE.md` resume capsule, `PLAN.md` method, assumption-ledger + invariant-map as
      belief-state, attack-angles backlog, one-judged-hypothesis-per-cycle discipline.
      State the role split **portably**: a *strong judging model over cheaper read-only
      recon workers, with model tags recording the actual runtime used*. Mention
      "Opus judge / Sonnet recon" only as the original-run provenance, NOT as the universal
      method - a Codex/GPT forker fills those roles with different models (see §4).
- [ ] **Tell non-Claude operators NOT to start from `loop-prompt.txt`.** The README's
      "how to run" must route external operators to `PORTING.md` (§4a), and explicitly say
      `loop-prompt.txt` is the historical Claude Code operator prompt, not the entrypoint -
      otherwise a Codex/GPT fork may obediently try to execute Claude-only mechanics
      (`/loop`, session cron, `Agent`/`model:"sonnet"`).
- [ ] Add a LICENSE appropriate for an open research artifact. Scope note: `monero/` is
      gitignored, so the repo redistributes none of Monero's source - the LICENSE covers
      only the audit artifacts (docs, ledger, harness scaffolds), so Monero's own license
      terms don't constrain the choice.

## 4. Cross-model continuation (so a DIFFERENT model can fork and re-run)

Groundwork specific to handing the repo to a **non-Claude** model (e.g. GPT-5.5) on a
public fork. §2 makes a cold clone *runnable*; this section makes it runnable by a model
that is NOT Opus-in-Claude-Code, and makes its re-run scientifically meaningful
(independent verification, not blind continuation). This is the new portability pillar
the publishing prep must implement concretely - the scaffolds below are the deliverables,
not just intentions.

> **Non-negotiable: this section is ADDITIVE. It must not nerf the Claude Opus run.**
> The bulk of the work was done by Opus-in-Claude-Code and that path stays first-class and
> usable for further Opus testing after publication. The portable layer wraps adapters
> *around* the original machine; it never amputates it. Concretely:
> - Do NOT rewrite the live Claude loop into neutral prose, and do NOT strip `loop-prompt.txt`
>   of `/loop`, the Sonnet-delegation block, or the session-cron caveats. Label it
>   historical, keep it whole - stripping it is exactly what would degrade future Opus
>   continuation.
> - Claude-only mechanics (`/loop`, `Agent`/`model:"sonnet"`, `CronList`/`CronDelete`,
>   session-cron) stay in the Claude-only files. Only *truly runtime-neutral* rules
>   (disclosure, boot capsule, per-cycle discipline, provenance tags, verify/expand mode)
>   move into shared docs - and most already live in runtime-neutral files (`STATE.md`,
>   `PLAN.md`, `DISCLOSURE.md`) that both paths read unchanged.
> - **Two entrypoints, one shared core:**
>   - Claude continuation:  `RUNBOOK.md` -> `loop-prompt.txt` -> `STATE.md`
>   - Portable / Codex:      `README.md` -> `PORTING.md` -> `STATE.md` -> `audit/replay-queue.md`
>   Both converge on the same `STATE.md` capsule and ledger; neither rewrites the other's
>   front door.

### 4a. Harness-neutral operating spec (the loop is currently Claude-only)

- [ ] Write a `PORTING.md` that restates the loop in runtime-neutral terms: (1) the
      per-cycle contract (boot reads -> STARTUP RECONCILE -> one judged hypothesis + <=2
      recon sweeps -> persist ledger/log/cursor -> commit), (2) the role split as
      *capabilities not products* (one strong judging model + cheaper read-only recon
      workers; if the runtime has no sub-agent mechanism, one model plays both roles
      serially and the completeness-discipline rules still apply), (3) the concrete
      tool-substitution table below.
- [ ] **`PORTING.md#codex` - name the Codex substitutions directly** (we know the first
      target runtime, so don't leave it abstract):

      | Claude Code (original run)            | Codex / GPT equivalent                                          |
      |---------------------------------------|----------------------------------------------------------------|
      | `/loop 20m …` skill                   | Codex thread automation every 20 min                           |
      | session cron                          | Codex app automation, or a CLI wrapper around `codex exec resume` |
      | `Agent` w/ `model:"sonnet"` subagents | Codex custom agents in `.codex/agents/*.toml`                   |
      | Sonnet recon worker                   | `gpt-5.4-mini` read-only explorer (low/med effort)             |
      | Opus judge                            | `gpt-5.5` main thread / verifier (high effort)                 |
      | `CronList` / `CronDelete`             | Codex automations pane, or explicit shell process mgmt for CLI loops |
      | `/clear` + relaunch mechanics         | Codex `resume` / `/goal` / thread automation + disk-first boot capsule |

- [ ] **Map the recon tiers honestly - `gpt-5.4-mini` is role-comparable to Sonnet 4.6,
      NOT capability-equivalent.** State in `PORTING.md`: use `gpt-5.4-mini` (low/med
      effort) as the default low-cost recon worker for mechanical greps / call-site
      inventory / summaries; for **completeness-sensitive** sweeps (the "find EVERY check /
      ALL call sites / ANY bypass" tasks where silent misses live) escalate to `gpt-5.4`
      (medium) OR double-cover with two differently-briefed `gpt-5.4-mini` agents; and
      require `gpt-5.5` (high effort) judgment before any invariant is closed. Do NOT write
      `gpt-5.4-mini == Sonnet 4.6` in the public docs - that would understate the recon
      tier the audit's completeness discipline actually depends on.
- [ ] **Date-stamp the model recommendations - they age faster than the harness.** Mark the
      substitution table and tier map "as of <publication date>" and add a line telling
      operators to re-check current Codex/model docs and pick today's tier-equivalents
      rather than trusting baked-in names. The *capability roles* (strong judge / cheap
      read-only recon / completeness-escalation) are the durable part; the specific model
      IDs are a point-in-time snapshot, like the monero pin.
- [ ] **Create the actual scaffold, not just the prose** (turns §4 from intention into a
      concrete publishing diff). Add: `PORTING.md` (with the `#codex` section above);
      `.codex/agents/explorer-mini.toml` (read-only recon agent, `gpt-5.4-mini`);
      `.codex/agents/verifier.toml` (`gpt-5.5` judge/verifier); `audit/cross-model-review.md`
      (append-only divergence log, §4b/4c); `audit/replay-queue.md` (the ranked verify
      queue, §4b). These are the files a Codex fork can pick up directly.
- [ ] **Label the Claude-only files as historical, don't just strip them.**
      `loop-prompt.txt` gets a header line marking it the *historical Claude Code operator
      prompt* (not the entrypoint); `RUNBOOK.md` points external operators to `PORTING.md`;
      the README's run section (§3) tells non-Claude users not to start from
      `loop-prompt.txt`. Goal: a GPT/Codex fork never obediently tries to execute
      Claude-only mechanics.

### 4b. Independent-verification (replay) mode - the actual point of a second model

- [ ] Define a **verify** mode distinct from **expand** mode (STATE.md MODE line +
      PLAN.md). In verify mode the new model does NOT take the ledger on trust: it
      re-derives a chosen assumption (the published set, `A1..A<N>` as listed in
      `audit/assumption-ledger.md` at the baseline tag) from the pinned source and records
      confirm / dispute / refine. An architecturally-different model re-deriving the same
      negative is the scientific value of the fork; blind continuation is not.
- [ ] Publish a **ranked replay queue**: the load-bearing closes to re-test first (the
      ones where a false "safe" is worst - balance/commitment sum, key-image uniqueness,
      RCT-type routing, the HF-transition backstops). Give the forker a priority order,
      not "re-check everything."
- [ ] Add a **disagreement protocol**: an append-only `audit/cross-model-review.md`
      (per-A: reviewing model, verdict, reasoning, file:line anchor) that leaves the
      original ledger entry intact. Divergence between two models is the high-value signal;
      it must be captured, never silently overwritten.

### 4c. Provenance / attribution (>1 author model after a fork)

- [ ] Extend the model-tagging convention beyond the current Sonnet-recon-vs-Opus-judge
      split to tag the **judging** model too (e.g. `[judge: opus-4.8]` /
      `[judge: gpt-5.5]`). Once a fork runs, ledger/log/invariant-map hold claims from
      more than one author model; without a per-entry author tag you cannot tell
      Opus-belief from GPT-belief or locate divergence. Define it now and state it in
      PLAN.md so the new model uses it from cycle 1.
- [ ] Note that DISCLOSURE.md §3's mandatory AI-usage disclosure now spans >=2 models: any
      report from the fork must disclose BOTH the original Opus run and the GPT-5.5 run, at
      every stage.

### 4d. Clean baseline for divergence tracking

- [ ] Tag the published commit as the fork baseline (e.g. `git tag baseline-phase2-cN`)
      and record the tag + hash in README/STATE, so any fork can
      `git diff baseline...HEAD` to isolate exactly what the second model added / changed /
      disputed.
- [ ] State the **two-pin distinction** loudly: verify mode MUST stay on the pinned monero
      commit `101e607139…` for an apples-to-apples replay of the negative; only expand mode
      may advance the pin, and if it does it must say so - a new pin is a new
      point-in-time result, not a re-verification of the old one.

### 4e. Legible frontier for expansion

- [ ] Confirm every `ideas/attack-angles.md` entry is tagged closed (with A-number) /
      open / parked-with-reason / out-of-charter, so an expanding model knows where the
      real edges are and why parked items were parked (prevents re-treading and
      out-of-charter wandering). STATE.md QUEUE + attack-angles already carry most of this;
      audit it for completeness before publishing.
- [ ] Spell out the charter hard-limits for the fork operator in the README itself (no live
      network, no exploit execution, PoC-only-in-private-isolated-net, disclosure gate) -
      a forker may never open the loop prompt where those limits currently live.

### 4f. Disclosure foot-gun is WORSE on a public fork (raise priority)

- [ ] Re-state, in the README and the neutral spec, that DISCLOSURE.md binds the fork in
      full: a PoC committed to a *public fork* is an instant public disclosure (a worse VRP
      violation than a private slip). If the second model finds something real it goes to
      MRL first, the fork stays clean, it logs a `safety-gate` blocker and STOPS - same rule
      as §5 of DISCLOSURE.md, now with a public-repo blast radius.
- [ ] Verify the `fixtures/ experiments/ repro/` ignores from §1 are actually present in
      the published tree, so the fork inherits them and the new model cannot push a PoC by
      reflex either.

### 4g. Handoff acceptance test (prove it before declaring done)

- [ ] Run the cold-boot test as the *new* model would: from a clean clone + the neutral
      spec (NOT `loop-prompt.txt`), can it (i) reconstruct current state, (ii) name the
      current frontier, (iii) execute one verify-mode cycle on a chosen assumption
      end-to-end, (iv) record it with provenance and commit? If any step needs a Claude-only
      tool, the neutral spec is incomplete - fix and re-test. Ideally dry-run this in the
      target runtime (Codex/raw-API/whatever will host GPT-5.5), not just in Claude.
- [ ] **Dogfood from a real fresh clone using Codex.** Clone the would-be public repo into
      a brand-new directory (do NOT reuse this workspace - reusing it hides missing-file and
      gitignore bugs), follow ONLY `README` -> `PORTING.md` (no Claude session, no
      `loop-prompt.txt`), run one fresh GPT-5.5 verify-mode cycle, then confirm the
      resulting `git diff` is limited to the expected replay artifacts
      (`audit/cross-model-review.md`, the log/ledger/cursor, a provenance-tagged entry) and
      nothing leaked or broke. This is the real proof of the goal: useful enough that
      someone else with GPT-5.5 can pick it up cold.

## 5. Optional polish (nice-to-have, not blocking)

- [ ] Generalization note: the harness is not Monero-specific; point at a newer Monero
      release or a different consensus codebase and most of the rig carries over.
- [ ] Adversarial-value note for transparency: code is already public, result is negative,
      exploit artifacts are local-only, so marginal attacker value of publishing is low.
- [ ] External-operator needs go into `PORTING.md`, NOT into edits of `loop-prompt.txt` or
      the cycle scaffolding (see the §4 non-negotiable). The only edits the Claude-only
      files take are the *additive* one-liners: a "historical Claude Code operator path"
      header on `loop-prompt.txt`, and a pointer in `RUNBOOK.md` such as: "This is the
      original Claude Code operating path; it remains valid for continuing the original
      Opus/Sonnet run. Non-Claude operators should start from `PORTING.md` instead." Leave
      the live mechanics intact.

---

## Why each item exists (rationale, so a future model doesn't drop one)

- The **value of publishing is the harness/methodology**, not the (negative) findings -
  it lets other operators' AI inspect, verify, and *resume* instead of cold-starting,
  which is exactly what this workspace was built for.
- The **negative result is a weaker, decaying asset**: useful (under-published negatives
  save re-treading) but point-in-time and only as trustworthy as its rigor - hence the
  "verify, don't trust" framing.
- The **privacy hardening is the one real risk**: everything else is positioning. The
  `fixtures/`/`experiments/` ignore gap is the concrete foot-gun to close.
- **Cross-model continuation (§4) is its own pillar, not a sub-case of §2.** §2 makes a
  clone *run*; §4 makes a clone run *under a model that is not Opus-in-Claude-Code* and
  makes its re-run worth doing. The value of a second, architecturally-different model is
  an **independent re-derivation of the negative** - and a shot at the blind spots one
  architecture cannot see in itself - so the groundwork must enable verify-not-trust
  (4b), capture divergence rather than overwrite it (4b/4c), and stop assuming the Claude
  Code harness (4a). The two genuinely *new* risks a fork introduces: silent harness
  lock-in (the new model is told to call tools it lacks) and a worse disclosure blast
  radius (a PoC on a public fork is instant public disclosure, 4f).
