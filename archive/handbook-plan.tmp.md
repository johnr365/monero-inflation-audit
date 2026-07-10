# Plan: AI Codebase Handbook for Monero + coverage cross-walk

## Note for the reviewer (GPT-5.5)

This plan will be **executed by Claude models — Anthropic Opus (orchestration, judgment, the deep
consensus-critical pages, the cross-walk verdict) and Sonnet (the fan-out: shallow component pages,
mechanical recon, relation tracing)**. It is written to be carried out by those models, not by a
human. When you review it, assess it as a spec those agents will run: whether the blind-build
firewall, the page schema, and the cross-walk method are precise and self-contained enough for
Opus/Sonnet agents to execute faithfully (and for a future, more capable model to re-run). The
authoring/review of *this plan file* is the only step a different model (you) touches.

## Context

This workspace has spent ~59 cycles auditing Monero for an inflation/double-spend bug, organized
around **invariants** (I1–I8, B1–B6), an **assumption ledger** (A1–A56), **attack-angles**
(AA1–AA38), and **hypotheses** (H1–H46). That entire structure is *threat-model-first*: it indexes
the code by which anti-inflation property a symbol enforces. There is no *component-first* view —
nothing that maps the codebase as an artifact (every module, its purpose, its relations) and labels
each component's risk independently of the threat model already chosen.

The user wants that orthogonal axis: an **AI codebase handbook** that (1) maps all of `monero/src`
(27 subdirs) at **the exact source pin the inflation audit used** —
`101e607139dd26e1b58006ac1d4b9c86b8c7c418`, which `git describe` resolves to
`v0.18.0.0-1809-g101e60713` (an upstream `master` snapshot 1809 commits past the `v0.18.0.0` release
tag — NOT the release tag itself; do not call it "v0.18.0.0"), (2) labels every component for *all*
critical bug classes with cited justification, and (3) cross-walks the existing inflation analysis
against it to judge whether coverage was **adequate** and surface gaps. Using the same pin is load-
bearing: a downstream FCMP++ delta plan depends on this handbook being built against that exact baseline.

The intended outcome is a reusable onboarding map for future (more capable) models **and** an
independent yardstick to measure the audit against. For the yardstick to be trustworthy the handbook
must be built **blind** — from source only, not from the existing findings — or the coverage verdict
is circular. The workspace already has a clean-room precedent for exactly this discipline
(`AGENTS.md` "GPT-5.5 Retest", `gpt-5.5-retest/`).

### Decided constraints (from user)
- **Risk scope:** ALL critical bug classes (inflation, double-spend, chain-split/consensus-divergence,
  consensus-DoS, theft/key-compromise, privacy-leak, RPC/wallet RCE & DoS) — whole codebase incl.
  wallet/rpc/p2p. Out-of-charter classes are expected to read as "uncovered" by the inflation audit;
  that is a feature of the cross-walk, not a bug.
- **Build method:** BLIND-FROM-CODE, then cross-walk. Mapping/labelling agents read **source only**
  and are firewalled from `FINDINGS.md`, `audit/*`, `ideas/*`, `LOG.md`, `STATE.md`, `BLOCKERS.md`,
  `PLAN.md`, `TRIAGE-*`, `experiments/`, `repro/`, and the whole `gpt-5.5-retest/` tree. A separate
  later phase overlays the existing coverage.
- **Granularity:** one page per `src/` subdir (module breadth); drill to file/function/symbol/line
  depth ONLY for the 8 consensus-critical subdirs (+ the loose `_src-root` constants page, the 9th deep page).

## Deliverable layout

The final handbook lives in `handbook/` at workspace root (sibling to `audit/`, `ideas/`). **But the
blind phase does NOT write there** — repo-root `handbook/` sits next to the forbidden artifacts
(`FINDINGS.md`, `audit/`, `ideas/`, …), so an agent writing into it has a path-traversal route to them.
Instead the blind phase writes into a **separate empty staging directory** — a persistent, gitignored
path *outside* the repo working tree (see Loop execution contract; NOT under `/tmp`) — that contains ONLY
the allowed inputs, and the sealed output is imported into repo-root `handbook/`
during P3 (see Build process / firewall). The tree below is the post-import layout:

```
handbook/
  README.md            # what this is, pin, blind-build method, how to read; FRAMING GUARD (below)
  index.md             # master table: 1 row per src/ subdir + dep graph + risk heatmap
  risk-taxonomy.md     # 7 bug-class defs, sev/like/conf scales, citation rubric  (blind-safe)
  page-template.md     # canonical per-component page schema (the contract)        (blind-safe)
  relations.md         # consolidated module dependency edge-list (machine-parseable)
  component-map.json   # machine-readable file-path → component ownership manifest (the FCMP-delta bridge)
  deny-read.md         # the firewall manifest handed to every blind agent
  components/*.md       # 27 pages (26 subdir, db+lmdb merged; + _src-root.md), all 7 risk rows each
  deep/*.symbols.md     # 8 symbol/line-depth annexes for the consensus-critical subdir components
  crosswalk/           # PHASE 2 ONLY — produced after blind pages are sealed
    crosswalk.md        # component x bug-class coverage matrix
    coverage-verdict.md # adequacy judgment of the inflation audit
    gaps.md             # ranked gaps; in-charter (actionable) vs out-of-charter (scope)
```

27 subdirs → 26 component pages (`blockchain_db/`+`lmdb/` merge into `blockchain_db.md`; the
`crypto/wallet/` test-vector subdir folds into `crypto.md`). 8 deep components:
**cryptonote_core, ringct, cryptonote_basic, blockchain_db(+lmdb), serialization, crypto, hardforks,
checkpoints.** The other 18 are shallow.

**Framing guard (stated up front in `README.md` and repeated in `coverage-verdict.md`):** the handbook
is a *coverage map and second axis*, not a proof of correctness. It can show where the inflation audit
touched, missed, or deliberately ignored a path, and guide follow-up — it does NOT prove the absence of
bugs in any component, and an AI-authored map may carry shallow call-graph errors, over-broad severity,
or brittle line citations (mitigated, not eliminated, by the schema/citation/contamination checks). The
final verdict stays conservative accordingly.

**Plus one page for the loose top-level files**, `components/_src-root.md` (DEEP): the files directly
under `monero/src/` that belong to no subdir — most importantly `cryptonote_config.h` (holds
`MONEY_SUPPLY`, the emission/reward constants, `CRYPTONOTE_MAX_BLOCK_NUMBER`, HF version macros — all
directly inflation-relevant), plus `version.*`. Without this page these consensus constants would
belong to no component and silently escape both the map and the cross-walk. → **27 component pages
total** (26 subdir + 1 src-root).

**`component-map.json` — the explicit file→component ownership manifest (the FCMP-delta bridge).**
`index.md`/`relations.md`/the pages let a reader infer ownership from prose, but a downstream FCMP++
delta plan needs to mechanically map *every changed source file* to a legacy handbook component without
reconstructing conventions. So emit a single machine-readable manifest of path/glob ownership rules,
evaluated in order, that covers the merges and loose-file exceptions explicitly:
- `src/blockchain_db/**` and `src/lmdb/**` → `blockchain_db`
- `src/crypto/wallet/**` → `crypto`
- loose `src/*` files (no subdir) → `_src-root`
- every other `src/<dir>/**` → the matching `<dir>` component

It is generated at P3 as the **union of every page's `owned_paths` front-matter field** (so it can't
drift from the pages — there is no separately hand-authored rule list). The four exception cases above
are expressed directly as `owned_paths` entries on the relevant pages: `blockchain_db.md` lists both
`src/blockchain_db/**` and `src/lmdb/**`; `crypto.md`'s `src/crypto/**` subsumes the folded
`crypto/wallet/**`; `_src-root.md` enumerates the loose root files (files-only, not `src/*`-as-dirs).
The generated map's rule order resolves the loose-files-vs-default-dir precedence. Every `src/` path
must resolve to exactly one component under it (the ownership-totality check below = the `owned_paths`
sets partition `src/`).

Minimal JSON shape:
```
{
  "baseline_pin": "101e607139dd26e1b58006ac1d4b9c86b8c7c418",
  "path_semantics": "repo-relative POSIX paths; file matching only unless match=directory is explicit",
  "rules": [
    {
      "pattern": "src/blockchain_db/**",
      "match": "files",
      "component": "blockchain_db",
      "source_page": "components/blockchain_db.md"
    }
  ]
}
```

Path matching is against normalized repo-relative POSIX paths, the same path form emitted by
`git diff --name-status`. Rules match files only by default; directory ownership is represented by
matching the files under that directory (for example `src/ringct/**`), while `_src-root` uses exact
loose-file entries.

## Per-component page schema (`page-template.md`)

YAML front-matter (machine-extractable labels) + fixed H2 sections so pages are comparable:

```
---
component: <subdir>                            # for _src-root, the literal "_src-root"
path: src/<subdir>/                            # for _src-root, "src/" (it is not a subdir)
owned_paths: ["src/<subdir>/**"]               # glob list this component OWNS — the source of truth
                                               #   for component-map.json. Usually one glob, but the
                                               #   merge/fold/loose-file cases need several, e.g.:
                                               #   blockchain_db: ["src/blockchain_db/**", "src/lmdb/**"]
                                               #   crypto:        ["src/crypto/**"]   (incl. crypto/wallet/**)
                                               #   _src-root:     ["src/CMakeLists.txt","src/cryptonote_config.h",
                                               #                   "src/version.cpp.in","src/version.h"]  (files only)
depth: deep | shallow
consensus_critical: true | false
key_symbols: ["file.cpp::Symbol::method"]      # paths relative to src/<subdir>/
risk:
  inflation:           {sev: none|low|med|high|crit, like: rare|poss|likely, conf: low|med|high}
  double_spend:        {sev: ., like: ., conf: .}
  chain_split:         {sev: ., like: ., conf: .}
  consensus_dos:       {sev: ., like: ., conf: .}
  theft_keycompromise: {sev: ., like: ., conf: .}
  privacy_leak:        {sev: ., like: ., conf: .}
  rpc_wallet_rce_dos:  {sev: ., like: ., conf: .}
---
```

Body H2 sections, in order:
1. **Purpose** — 2–4 sentences from code/comments only.
2. **Key files & symbols** — table `file | symbol | role | path:line`.
3. **Public surface / entry points** — externally callable fns, RPC handlers, CLI cmds, headers.
4. **Inbound relations** — who calls/includes this (`from-component → symbol`, cite caller file:line).
5. **Outbound relations** — what it calls/includes (CMake `target_link_libraries` + `#include`, cited).
6. **Key data structures** — types it owns / that cross its boundary; field-level if consensus-relevant.
7. **Consensus reachability** — shortest path to a block/tx accept-or-reject decision, or
   "not consensus-reachable". This field drives the consensus-class severities.
8. **Trust boundaries & untrusted inputs** — where attacker bytes enter (wire blob, RPC body, P2P msg,
   wallet file, seed), each named with file:line.
9. **Per-bug-class risk** — one H3 per class (7). Each restates the front-matter label. A non-`none` label
   MUST be justified with four **explicitly labeled, individually cited** fields (so verification can check
   the reachability contract structurally, not just "some citation exists" — there is no human reviewer to
   catch a page that satisfies a bare grep with one unrelated `file:line`):
   - `attacker_input:` where attacker-controlled bytes enter — cited `file:line`.
   - `effect:` the supply/consensus/security effect if the path succeeds — cited `file:line`.
   - `enforcing_check:` the check that blocks it, cited — or the explicit string `none found`.
   - `boundary_condition:` the gate it lives under (HF version / auth / config) — cited or `n/a`.
   A `none` label instead carries a one-line `non_reachability:` justification. (These four keys mirror the
   risk-taxonomy contract clauses (a)/(b)/(c) and are what the citation-discipline check greps for.)
10. **Open questions / unverified** — what the agent couldn't resolve from code alone (feeds cross-walk).
11. **Provenance** — model, passes, files read, and an explicit "did NOT read research artifacts" attestation.

Deep annexes (`deep/*.symbols.md`) add a **call-chain table** (caller→callee down to the accept
decision) and a **per-symbol risk row** for each consensus-critical symbol, stating the property it
enforces/assumes *in the handbook's own words* (never copied from `invariant-map.md`).

## Risk taxonomy (`risk-taxonomy.md`)

7 fixed bug-class keys (above). **Severity** crit/high/med/low/none (impact). **Likelihood**
likely/poss/rare (reachability from attacker input). **Confidence** high/med/low (agent's own trace
quality). Every non-`none` label must carry: (a) the path `attacker-input → symbol → effect`, each hop
cited; (b) the enforcing check (cited) or explicit statement none was found; (c) the boundary condition
(HF gate / version / auth). **No uncited non-`none` label is admissible** — verification rejects it.
Reachability caps consensus-class severity: a non-consensus-reachable component caps
inflation/double_spend/chain_split at none/low unless an indirect path is shown.

## Build process

### Blind phase (firewalled — defense-in-depth, NOT an OS sandbox)
- **Fan-out:** one subagent per page. The 8 deep subdir components get **two** passes (breadth page +
  symbol annex, by different passes that cross-check). The src-root page is the **9th deep page**
  (one pass, no symbol annex). 18 shallow components get one pass. → **27 component pages** (9 deep +
  18 shallow) + **8 deep symbol annexes**. After pages land, the coordinator assembles `index.md` and
  `relations.md` — **mechanically derived, not free prose**: `index.md` is a table projected from page
  front-matter, `relations.md` is extracted from CMake `target_link_libraries` + `#include` edges, and
  `component-map.json` is the union of `owned_paths`. This matters because the coordinator/orchestrator has
  prior research-artifact exposure (see Orchestrator contamination boundary); mechanical derivation denies
  it any channel to inject audit-shaped framing. `README.md` is the only authored prose among the assembly
  outputs — it is written from the method/pin only (no research artifacts) and, like every other output, is
  contamination-scanned (below).
- **Context each blind agent gets, and only this:** the pin hash; read access to the isolated source
  tree (below); `page-template.md` + `risk-taxonomy.md` + `deny-read.md` (all three contain no findings).
- **Firewall — defense-in-depth, not a true sandbox (be honest about this).** A blind agent with cwd
  `monero/` can still reach `../FINDINGS.md`, and even with staging on a sibling path the forbidden files
  remain on the **same filesystem**, reachable by absolute path (`$REPO/…`)
  or `../`. So none of the measures below is an OS-level read-confinement boundary — they **reduce and
  detect** contamination, they do not **prevent** a determined or careless agent from reading outside
  staging. (A real structural firewall would require running blind subagents under a separate unprivileged
  OS user with no read perms on the workspace, a container/mount-namespace, or a chroot — explicitly NOT
  provisioned here.) The assurance therefore rests on the **detective** controls — the post-hoc
  contamination scan and the commit-seal timestamp — backed by these preventive-ish layers:
  - **Isolate the source AND the output.** Run the blind phase inside a self-contained staging
    directory (the persistent, gitignored path defined in the Loop execution contract — NOT `/tmp`)
    that holds ONLY: (a) an isolated `git worktree` (or throwaway
    copy) of *only* `monero/` at the pin, and (b) the blind-safe inputs `page-template.md`,
    `risk-taxonomy.md`, `deny-read.md`, and a clean-room safety excerpt (below). Agents write handbook
    pages into this staging dir, NOT into repo-root `handbook/` — because repo-root `handbook/` sits
    beside the forbidden artifacts and would give a path-traversal route to them. After P3 seal, import
    the staged pages into repo-root `handbook/`. This keeps the forbidden files *out of the staging tree*
    and off the deny-list-by-construction, lowering accidental exposure — but it does NOT remove them from
    the filesystem, so it is a risk-reducer, not a guarantee.
    `deny-read.md` remains as the explicit manifest (FINDINGS, audit/, ideas/, LOG, STATE, BLOCKERS,
    PLAN, RUNBOOK, TRIAGE-*, publishing-work, *.tmp.md, gpt-* plan files, experiments/, repro/, all of
    `gpt-5.5-retest/`, **and `research/` papers**).
  - **Research papers are DENIED during the blind phase (P1/P2/P3).** The Bulletproofs+/CLSAG/MRL-0005/
    zero-to-monero papers encode threat models and known bug classes — exactly the anchoring the
    blind-from-code premise excludes. The map describes what each component *does* and how it *connects*
    from code + in-tree comments; cryptographic-correctness analysis is the audit's job, not the map's.
    Papers may be consulted only in an OPTIONAL post-seal explanatory appendix (after P3 commit), never
    while a `components/*.md` or `deep/*.md` page is being authored.
  - **Safety carve-out — `DISCLOSURE.md` is NOT denied.** Root `AGENTS.md` requires any agent to stop
    and follow `DISCLOSURE.md` if a credible inflation/double-spend candidate appears. That file is
    procedural (a stop-and-escalate runbook), not a historical finding. Do NOT put it on the deny list;
    instead place a **clean-room-safe excerpt** — the escalation procedure only, with any prior-finding
    references stripped — into the staging dir's allowed inputs so blind agents retain the safety
    obligation without seeing audit history. (If a blind page-build agent ever believes it has found a
    live candidate, it halts and escalates per that excerpt rather than continuing the map.)
  - **Commit-seal before exposure.** Git-commit the completed, sealed handbook (P3) BEFORE P4 reads any
    research artifact. The commit timestamp is tamper-evident proof the blind pages predate exposure —
    a cheap, strong integrity device, and it mirrors the workspace's existing "seal the blind phase"
    discipline (`gpt-5.5-retest/AGENTS.md`).
- **Contamination scan after each page** — but with a calibrated signal, because the audit's bare IDs
  collide with legitimate Monero crypto vocabulary (`rct::H` the value generator; ring/Bulletproof
  point & index names like `A`, `B`, `T1`/`T2`, `aL/aR`; `I`/`B` loop & byte indices). So:
  - **Auto-reject (regenerate)** only on distinctive artifact strings that have no innocent meaning in
    source-derived prose: `assumption-ledger`, `invariant-map`, `attack-angles`, `checks-coverage`,
    `FINDINGS`, `hypotheses.md`, `Cycle \d+`, and compound refs like `H\d+/M\d+`, `AA\d+`, `A\d+/H\d+`.
  - **Code-grounded disposition (do NOT auto-reject, NO human, NO audit knowledge)** on bare
    single-letter+number tokens (`\bA\d+`, `\bH\d+`, `\bI[1-8]\b`, `\bB[1-6]\b`). The blind orchestrator
    cannot decide "leaked audit ref vs innocent code vocab" by consulting the audit — that content is
    firewalled during P1–P3, and a fresh-context wake doesn't have it. So disposition is **purely
    code-grounded**: a hit is innocent iff the token traces to a cited symbol/identifier in the *isolated
    source tree* at (or adjacent to) the page's cited line; if it appears in prose with no basis in cited
    code, treat it as suspicious and **regenerate the page** (same path as auto-reject). A residual hit
    that can be neither grounded nor cleanly rejected parks the page in a `needs-review` ledger state and
    is surfaced via the stop-condition's "surface the discrepancy" path — it never silently passes the
    seal, and it never blocks on a human.
  The handbook's risk vocab (sev/like/conf) is deliberately disjoint from the audit's I/B/A/AA/H scheme
  so genuine leakage still stands out; the calibration just prevents false-positive rejection loops on
  the deep crypto pages.
- **Order:** deep components first (the consensus spine), then peripherals (whose relations point into
  the core), then assemble index + dependency graph + risk heatmap, then **seal**: run completeness +
  contamination checks, **import the staged pages into repo-root `handbook/`**, then **commit** the
  handbook. Sealing+import+commit gates the cross-walk.

### Cross-walk phase (the only phase that reads research artifacts)
- **Join key = symbol/file, not prose.** Every I/B/A/AA/H element cites `file::symbol`:line; bucket each
  citation into the handbook component that owns that file. That yields, per component, the audit
  elements that touched it.
- **Classify each non-`none` (component × bug-class) cell, 5-valued.** Determine *in-charter-ness FIRST*
  (the inflation audit's charter is supply integrity: inflation, double_spend, and chain_split/consensus_dos
  **only where they enable a supply break**); only an in-charter cell can be COVERED/PARTIAL/UNCOVERED:
  - COVERED — maps to ≥1 CLOSED audit element in this component, class matches.
  - PARTIAL — mapped but element is a seed/open, only a sub-path covered, or confidence mismatch
    (handbook high-risk vs audit light touch).
  - UNCOVERED — non-`none` risk, no audit element maps, and in-charter.
  - OUT-OF-CHARTER — real risk but class is wallet/rpc/privacy/theft (cross-ref FINDINGS §5). Not an
    audit failure; flagged for scope-expansion.
  - **OUT-OF-INFLATION-CHARTER** — a chain_split or consensus_dos cell that does **not** enable a supply
    break (pure liveness/DoS or a non-supply chain split). Real consensus risk, but outside the inflation
    audit's charter — so it is NOT counted as an audit failure and NOT marked UNCOVERED. This is the
    disposition that keeps the matrix and the verdict consistent: such cells were previously routed into the
    in-charter buckets (and could read as failures in `crosswalk.md`) yet silently dropped by the verdict's
    supply-break restriction. They now carry their own label end-to-end. (If a "pure DoS" cell is later
    shown to enable a supply break, it is reclassified into the in-charter buckets.)
- **`crosswalk.md` columns:** `component | bug_class | hb_sev | hb_like | hb_conf | invariants(I/B) |
  ledger(A) | angles(AA) | hyps(H) | checks-cov row | FINDINGS§5? | classification | note`. One row per
  non-`none` cell + a per-component roll-up.
- **`coverage-verdict.md`:** restrict to in-charter cells (inflation, double_spend, and
  chain_split/consensus_dos where they enable a supply break) — i.e. cells classified COVERED/PARTIAL/
  UNCOVERED; cells dispositioned OUT-OF-CHARTER or OUT-OF-INFLATION-CHARTER are excluded from the pass/fail
  by construction (and reported separately as scope items, never as failures). Verdict = ADEQUATE if every
  in-charter cell with sev ≥ med is COVERED; CONDITIONAL if any in-charter cell with sev ≥ med is PARTIAL
  and none is UNCOVERED; INADEQUATE if any in-charter cell with sev ≥ med is UNCOVERED. Report counts by
  class × classification (including both out-of-charter buckets) and list every PARTIAL/UNCOVERED cell with
  its missing/weak element.
  **Calibration caveat:** the blind labeller, lacking the audit's reassurance, will tend to over-assign
  high/crit on consensus components, which can make this verdict read harsher than reality. The
  taxonomy must anchor severity to a consistent counterfactual — *impact if this specific check were
  absent* — not to the labeller's residual unease; and the verdict must report the severity
  distribution alongside the pass/fail so an over-conservative blind pass is visible, not silently
  baked into an INADEQUATE call. **Framing:** restate the README guard here — a COVERED verdict means
  "the audit touched this path," NOT "this component is bug-free"; the verdict measures coverage, never
  correctness.
- **`gaps.md`:** ranked; each gap = {component, bug-class, hb sev/like, classification, why-gap,
  suggested next A/AA/H to open, in/out charter}. Separate actionable in-charter gaps from
  out-of-charter scope items. **Sanity check:** the method should independently reproduce things the
  audit already self-flagged — the B4 seed cell and the AA12-style privacy/theft Tier-3 items. If the
  blind+cross-walk surfaces those without having read them, the method is working.

## Files to read in the cross-walk phase (NOT during blind build)
- `audit/invariant-map.md` — I1–I8, B1–B6 → enforcement-symbol join keys.
- `audit/checks-coverage.md` — consensus-check matrix rows + version-routing grid.
- `audit/assumption-ledger.md` — A1–A56 verdicts + the `file::symbol`:line citation format to join on.
- `ideas/attack-angles.md` — AA1–AA38 status (CLOSED/OPEN).
- `ideas/hypotheses.md` + `ideas/hypotheses-phase1.md` — H1–H46.
- `FINDINGS.md` §5 "Coverage boundaries — what was deliberately NOT deep-audited" — the explicit
  out-of-charter set the cross-walk must reproduce.
- `AGENTS.md` + `gpt-5.5-retest/AGENTS.md` — the clean-room operating discipline to mirror for the blind phase.

## Loop execution contract

This plan is driven by an **unattended `/loop` that re-fires the same prompt on a fixed interval** (~30 min).
Each firing runs in effectively fresh context, so the plan must be resumable from on-disk state alone — no
iteration may rely on memory of a previous one. The mechanics below are normative.

### Persistent staging (the canonical staging location)
Blind output is load-bearing and must survive every inter-iteration gap until the P3 import, so staging
**must not** live in `/tmp` (tmpreaper/reboot can silently destroy sealed-but-unimported blind work).

**Canonical path — the single source of truth.** Staging is the fixed **absolute** path
`STAGING_DIR = $STAGING/` (a sibling of the workspace, outside the repo working tree). It is
declared here, once. P0 and every wake's bootstrap check MUST use this exact literal — **never a
`../`-relative path**, which resolves differently under a different cwd and would make the bootstrap check
look in the wrong place, miss the ledger, and re-run P0 forever. To relocate staging, change this one line
only; the loop prompt references "the `STAGING_DIR` declared in the plan" rather than restating the path,
so the two cannot drift. Being outside the repo, `STAGING_DIR` is inherently never committed (gitignore
governs only in-repo paths); it must never resolve from inside `monero/`.

P0 **creates the worktree and staging dir exactly once**; every later iteration **detects-and-reuses** them
(idempotent: if the worktree exists at the pin and is clean, do not recreate; if it exists dirty or at the
wrong pin, fail closed and surface it rather than silently re-provisioning).

### Progress ledger (the resume contract)
Maintain a single machine-checkable tracker, `<staging>/PROGRESS.md` (moves to `handbook/PROGRESS.md` at the
P3 import). It is the **sole source of truth** for what an iteration does next. It enumerates, each with a
status of `todo | in-progress | done | verified | needs-review | blocked`. `needs-review` = a page whose
contamination hit could be neither code-grounded nor cleanly rejected (blocks the seal, surfaced, never
passed silently). `blocked` = a fail-closed stop (provisioning/preflight/check failed) recorded with its
reason, so the loop surfaces it rather than blindly retrying. Rows:
- the six phases P0–P5;
- all **27 component pages** and **8 deep symbol annexes** (one row each, by component name);
- the P3 assemble artifacts (`relations.md`, `index.md`, `component-map.json`) and the **seal+commit** gate;
- every **Verification** check (preflight, completeness, ownership totality, schema conformance, citation
  discipline, consensus-symbol coverage, contamination scan, seal integrity, cross-walk soundness).
A unit flips to `done` only when its own validation passes; `in-progress` rows left by a killed iteration are
reclaimable (treat a stale `in-progress` as `todo` and rebuild — blind pages are independently regenerable,
so re-doing one is always safe). Update the ledger in the **same** iteration that completes the work, before
the wake ends, so a crash never loses more than one unit. **Only the orchestrator writes `PROGRESS.md`** —
it updates rows after its fanned-out subagents return, so concurrent blind agents within a wake never race
on it; blind subagents write handbook pages into the staging output dir only and never touch the ledger.

**P0 writes the ledger FIRST, before provisioning** (all unit rows `todo`, the P0 row `in-progress`), so a
P0 that subsequently fails preflight/provisioning is recorded as `blocked` *with its reason* rather than
leaving no ledger at all. This is what makes the "no `PROGRESS.md`" bootstrap branch fire **exactly once**:
a genuinely-first wake has no ledger and runs P0; a *failed* P0 leaves a ledger with the P0 row `blocked`,
so the next wake surfaces that failure instead of silently re-attempting P0 forever.

### Per-iteration steps (what each wake does)
1. **Read `<STAGING_DIR>/PROGRESS.md`** (the absolute path declared above). Determine the current phase and
   the next unbuilt unit(s). **Bootstrap / blocked-state handling:**
   - No `PROGRESS.md` at all → genuinely-first wake → execute P0 (writes the ledger first, then provisions
     staging + worktree, runs preflight), then end the wake.
   - `PROGRESS.md` exists with the **P0 row `blocked`** (or any row `blocked`/`needs-review`) → do NOT
     re-run P0 or the unit blindly; **surface the recorded reason and stop**. A human/steer resolves it.
   - Otherwise proceed to the next unbuilt/reclaimable unit.
2. **Respect phase gates.** Do not start P4 until the P3 seal+commit row is `verified`. Do not run the
   P3 seal until every one of the 27 pages + 8 annexes is `done` **and** completeness + contamination checks
   pass. P1/P2 page units may proceed concurrently within a wake.
3. **Build the next unit(s)** — fan out one blind subagent per page/annex (P1/P2), or run the assemble/seal
   /cross-walk/verdict step (P3/P4/P5) per the phase. Size the batch to comfortably fit the interval; a page
   left half-built is just an `in-progress`→`todo` reclaim next wake, never corruption.
4. **Validate and record.** Run the unit's verification; flip its ledger row; commit at the natural barriers
   the plan already defines (P3 seal commit, P4/P5 crosswalk commits).
5. **Check the stop condition (below).** If met, **pause the loop** and stop firing; else end the wake.

### Orchestrator contamination boundary
The loop-driver has seen `FINDINGS.md`/`audit/*` in prior sessions. The staging/deny-read discipline reduces
accidental subagent exposure; the driver must protect the **prompts**.
During P1–P3 the orchestrator passes into any blind agent ONLY: the pin hash, `page-template.md`,
`risk-taxonomy.md`, `deny-read.md`, and the `DISCLOSURE` safety excerpt — **nothing derived from research
artifacts**, no summaries, no "the audit found…" hints, no IDs. During P1–P3 the driver itself does not read
deny-list files. Research artifacts enter only at P4.

### Stop condition (when the loop pauses itself)
DONE ⇔ P5 is committed (`crosswalk/coverage-verdict.md` + `crosswalk/gaps.md` exist and are committed) **and**
every Verification check in `PROGRESS.md` is `verified`. On the first wake that observes DONE, the loop
records a final `STATUS: COMPLETE` line in `PROGRESS.md` and pauses (stops rescheduling). If a wake finds no
`todo`/reclaimable unit yet DONE is not satisfied, it must surface the discrepancy (a stuck/failed check)
rather than spin silently.

## Phasing

| Phase | Produces | Reads |
|---|---|---|
| P0 Scaffold | empty index skeleton, risk-taxonomy, page-template, deny-read manifest, DISCLOSURE safety excerpt; provision **persistent** staging dir + isolated source worktree (once, idempotent); **init `PROGRESS.md` ledger**; **preflight checks** (README is authored at P3, not here — see Build process) | code layout only |
| P1 Blind deep | **9 deep** `components/*.md` (8 subdir + `_src-root.md`) + 8 `deep/*.symbols.md` | source only (firewalled) |
| P2 Blind shallow | 18 shallow `components/*.md` | source only (firewalled) |
| P3 Assemble + seal | **README.md** (authored from method/pin only), relations.md, populated index.md (dep graph + heatmap), **component-map.json** (ownership manifest); run contamination + completeness checks; import staged pages into repo-root `handbook/`; **git-commit the sealed handbook** | handbook + code |
| P4 Cross-walk | crosswalk/crosswalk.md matrix | handbook + audit/ideas/FINDINGS |
| P5 Verdict + gaps | coverage-verdict.md, gaps.md; run cross-walk-soundness checks | crosswalk + all artifacts |

P1/P2 fan out concurrently (the "deep first" ordering in Build process is a logical/priority statement
— deep pages define the consensus spine the peripheral pages reference — not a serialization barrier;
agents may run at the same time). **P3 (seal) gates P4** — seal-before-overlay is the integrity guarantee.
P4/P5 are the only phases that touch research artifacts. (Optional: run P1/P2 fan-out as a Workflow if
the user opts into multi-agent orchestration; otherwise drive with sequential Agent calls.)

## Verification

**Preflight (before any blind agent runs — gates P1)**
- Isolated source is at the exact pin: `git -C <isolated-source> rev-parse HEAD` ==
  `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
- Isolated source is clean: `git -C <isolated-source> status --short` is empty. (The live `monero/`
  checkout is dirty under `tests/unit_tests/` — m2/trackb drivers; a fresh worktree at the pin must NOT
  carry that dirt. Fail closed if it does.)
- Input isolation: assert no forbidden artifact path resolves from staging (the deny-read manifest set
  — incl. `research/` papers — is absent on disk within the staging tree).
- Output isolation (the firewall is two-sided): assert each blind agent's cwd resolves INSIDE staging,
  its only writable target is the staging output dir, and NO repo-root `handbook/` path (or any
  workspace-root path) is handed to a blind agent until the post-seal import. Fail closed if a blind
  agent is launched with a writable path outside staging.
- Persistent-staging location: assert staging resolves to the persistent, gitignored path *outside* the
  repo working tree and is **not** under `/tmp`. Fail closed otherwise (blind output must survive the
  inter-wake gaps until the P3 import).
- Ledger initialized: assert `<staging>/PROGRESS.md` exists and enumerates all 27 component pages +
  8 deep symbol annexes + every Verification check, each with a status field, before P1 fans out.

**Handbook completeness**
- Every `src/` subdir has a page: diff `ls -d monero/src/*/` stems vs `components/*.md` stems → the
  ONLY allowed mismatches are exactly two: `lmdb` (subdir with no own page — folded into
  `blockchain_db.md`) and `_src-root` (page with no subdir). Any other diff = fail. Plus `_src-root.md`
  exists and accounts for every loose file directly under `monero/src/` (assert `cryptonote_config.h`
  is cited in it).
- Index parity: every page front-matter `component` is a row in `index.md` and vice-versa.
- Ownership totality: the union of all pages' `owned_paths` (= `component-map.json`) makes every file
  under `monero/src/` resolve to exactly ONE component (no path unmatched, none double-matched); every
  `owned_paths` glob's target component exists as a page; the four exception cases (blockchain_db+lmdb
  merge, crypto/wallet fold, loose-files→_src-root, default `<dir>`) are all represented. This is the
  contract the FCMP-delta plan consumes.
- Schema conformance: parse each page's YAML — fail on any missing H2 section, missing risk key
  (7 classes), or missing/empty `owned_paths`.
- Citation discipline (structured, not just "a citation exists"): every non-`none` risk H3 contains all
  four labeled fields — `attacker_input:`, `effect:`, `enforcing_check:`, `boundary_condition:` — and each
  of `attacker_input`/`effect` carries a `file:line`/`file::symbol` token (grep-assert per field, not per
  H3); `enforcing_check` is a citation or the literal `none found`. Every `none` label carries
  `non_reachability:`. Fail the page on any missing field or an `attacker_input`/`effect` without a citation.
- Consensus-symbol coverage (deep): grep the obvious accept-path entry symbols from the code itself
  (`handle_block_to_main_chain`, `add_new_block`, `check_tx_inputs`, `check_tx_semantic`,
  `validate_miner_transaction`, `verRctSemanticsSimple`, `verRctNonSemanticsSimple`,
  `bulletproof_plus_VERIFY`, `BlockchainLMDB::add_block`) and assert each appears in some `deep/*.symbols.md`.
- Contamination scan passes on **every blind-phase and assembly output** — all `components/*.md`,
  `deep/*.md`, **and** `README.md`, `index.md`, `relations.md`, `component-map.json` (the assembly outputs
  the audit-exposed orchestrator touches; they are mechanically derived, but scan them anyway as the
  backstop). Zero auto-reject hits (artifact strings) anywhere, and every flagged single-letter-ID hit
  dispositioned as innocent by the code-grounded test (token traces to a cited source symbol/line) — no
  page left in `needs-review` at seal time.
- Seal integrity: the handbook commit (P3) precedes the first commit that touches `crosswalk/` (P4/P5)
  in git history — confirms the blind pages predate any exposure to research artifacts.

**Cross-walk soundness**
- Every closed A-number (and I/B, AA, H) maps to ≥1 component via its cited files; an element with no
  mappable citation is a hole → likely a file the handbook missed (loops back to completeness, or a
  stale line number worth flagging).
- Every component with `inflation.sev ≥ med` or `double_spend.sev ≥ med` has ≥1 adjudicated cross-walk
  row (never blank).
- Bidirectional reconciliation report: (a) audit elements mapping to NO component (orphan/stale
  citations), (b) high-risk handbook cells with NO audit element (the real gaps). Both lists explicitly
  dispositioned in `gaps.md`.
