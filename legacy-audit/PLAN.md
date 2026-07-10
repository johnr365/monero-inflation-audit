# Plan: Monero inflation-bug research workspace

> **COLD REFERENCE - not a per-cycle read.** Methodology / cycle-discipline only. The per-cycle resume state
> is `STATE.md`; read this file only if the cycle discipline is unclear.

> **CURRENT PHASE (Cycle 21+): PHASE 2 - the active backlog is `ideas/attack-angles.md`, NOT this file's lens
> order.** Phase 1 (H1-H13, ledger A1-A22) is a CLOSED clean negative (`FINDINGS.md` = phase-1 result, not
> final). This PLAN.md now serves as the METHODOLOGY reference (cycle discipline, ledger format, delegation,
> completion rule). For "what to audit next," read `STATE.md` (the CURSOR / QUEUE); promote the active angle
> from `ideas/attack-angles.md` when its cycle starts. Do not re-audit Phase-1 mechanisms.

## Context

**Goal (the #1 thing):** find an inflation / counterfeiting bug in Monero - a way to create XMR out of nothing, or spend the same output more than once (de-facto inflation).

**The goal is to *find and responsibly disclose* any such bug to the Monero Research Lab - never to exploit it.** This is defensive research; discovery and disclosure is success, exploitation is out of scope.

**Operating model: this is 100% AI-executed research.** A human guides and directs (scope, approvals, priorities); all code-reading, reasoning, hypothesis work, and testing is done by AI. Artifacts are built to be read, run, and continued by AI models, including future more capable ones - the *Durability* section makes that concrete.

**Why this framing.** A bug can live in one of two layers:
- **Layer 1 - the cryptography/math.** Heavily audited (Kudelski, QuarksLab, ZenGo, Aumasson). Hard target.
- **Layer 2 - the C++ implementation.** Even with perfect math, the *code* enforcing it can be wrong: integer overflow, a missing/mis-ordered/skippable check, a non-canonical encoding accepted, a parsing edge case, a version-gated path. **Historically this is where real money bugs live** - Bitcoin's CVE-2018-17144 (2018) and the 184-billion-BTC overflow (2010) were both implementation bugs, not math bugs. **Layer 2 is our primary target.**

**Guiding principle (the core strategy).** Inflation bugs rarely come from a clean cryptographic break in audited code. They come from **two individually-correct components disagreeing** - the parser accepts a shape the verifier assumes is impossible; the range proof binds one commitment list while the balance check sums another; batch verification accepts what single verification would reject; a legacy version path skips a modern invariant. So the project is framed around **anti-inflation invariant enforcement across parsing, verification, batching, and version routing** - not around reading one file. **Bulletproofs+ is the first deep target (the spearpoint), but the lens is invariants and the boundaries between subsystems.**

**Decisions locked in (from user):**
- Scope: live codebase only - `monero-project/monero` `master`. (Not Seraphis/FCMP++ research branches.)
- Start method: **manual code audit** of the real C++ verification paths. Escalate to build+tests / fuzzing only when the audit flags something concrete.
- Initial deep-focus: **Range proofs (Bulletproofs+)** as the spearpoint, audited through the multi-angle invariant lens below.
- Build toolchain: **deferred** - clone for reading/grep now; compile later, only when an experiment needs to run the real verifiers.
- Pace: step by step, minimal agent fan-out, user in the loop.

**Intended outcome of this setup:** a standing research workspace (cloned code + research dossiers + an invariant map + a multi-angle audit + a living, ranked list of falsifiable hypotheses + a small fixtures corpus) that we work through iteratively, escalating promising hypotheses to executable tests.

---

## The loop at a glance

After the one-time bootstrap (Phases 0-1.5), the work is a tight repeating cycle, not a one-way pipeline. Each pass:

1. Pick **one** invariant or boundary.
2. Trace the relevant code path; record every check **and every assumption**.
3. Convert assumptions into hypotheses.
4. **Reachability gate:** can this shape actually reach consensus validation on the pinned commit and the relevant hardfork/version path? If not, drop it.
5. Rank surviving hypotheses by **disagreement potential**.
6. Falsify the top hypothesis as cheaply as possible.
7. Record what was learned; update the invariant map + assumption ledger; **re-rank**.

**Stop condition (the project is bounded).** After an agreed number of cycles, or when the top-ranked hypotheses are exhausted, produce `AUDIT-MEMO.md` (the negative-result deliverable) and wind down. Finding no bug is a legitimate, valuable outcome.

The detailed phases below are the execution reference for this loop.

---

## Workspace structure

Working dir: `$REPO` (currently holds only scaffolding: `CLAUDE.md`, `PLAN.md`, `.gitignore`, an initialized git repo, and the `md2html/` render utility; the dirs below and the `monero/` clone are created during Phase 0).

```
cc-monero-inflation-bug/
  CLAUDE.md            # workspace charter: goal, scope, methodology, safety/ethics note, pinned commit
  DISCLOSURE.md        # binding policy (read first): responsible-disclosure + artifact-handling rules
  monero/              # git clone of monero-project/monero master (read-only for now), pinned commit recorded
  research/            # background dossiers (the "compile research" steps)
    crypto-attack-surface.md      # already drafted: where anti-inflation invariants live + file/function map
    inflation-bug-catalog.md      # real-world inflation bugs + root-cause taxonomy + lessons
    bulletproofs-plus/            # BP+ paper, BP paper, MRL papers, audit PDFs, reading notes
    SOURCES.md                    # provenance index: every source's URL + retrieval date + checksum
  audit/               # ~5 docs by design; split a section into its own doc only when it outgrows the file
    invariant-map.md              # THE anchor doc: each anti-inflation invariant -> exact enforcement symbol(s)
    assumption-ledger.md          # belief table: assumption / evidence / exact-symbol / repro / confidence / status / if-false / next-check
    checks-coverage.md            # the check space, one matrix: check/invariant x tx-version/proof-type applicability x status x assumed-but-not-verified (merges old coverage-matrix + version-routing-matrix + checks-inventory + negative-space)
    bp-plus-verification-path.md  # annotated control-flow trace of the BP+ verify path, every check, commit+file+symbol
    boundary-audit.md             # subsystem-pair audit as sections: parse-vs-hash / serialization-canonicalization / single-vs-batch / mempool-vs-block / block-level (miner-tx/emission/fee/dup-refs) / error-handling (ignored returns, fail-open, debug asserts)
  ideas/
    hypotheses.md      # living, ranked list; each with invariant-broken / disagreement-pair / consensus-reachability / kill-criteria / status
  experiments/         # empty until a hypothesis is concrete (build + targeted test go here later)
  fixtures/            # the "consensus weirdness corpus": control + mutation + weird-case artifacts per hypothesis
  repro/               # reproducibility: manifest.md (commit + toolchain/dep/OS versions) + run-all.sh (re-verify corpus)
  LOG.md               # running lab notebook: what was tried, what was learned, dead ends
  AUDIT-MEMO.md        # the negative-result deliverable (written at wind-down): invariants checked, assumptions closed, residual risks, next targets
```

We already have strong drafts for `research/crypto-attack-surface.md` (verified file/function map) and the skeleton for the bug catalog - these get written in at setup.

---

## Working model: bootstrap once, then cycle

This is **not a linear checklist** where Phase 1 → 2 → 3 → 4 happen once in order. The right mental model is:

- **Bootstrap once** (Phases 0, 1, 1.5) - set up the frozen code, the starting belief state (invariant map + a seeded checks-coverage matrix + research), and the build recon.
- **Then repeat research cycles** - the audit, hypothesis, and test work below are a loop (the 7-step cycle in *The loop at a glance* above), not a pipeline. Each artifact actively updates the next move.

### What every pass records

The glance-loop above is *what to do* each pass; this is *what to record* (in `LOG.md` and the relevant living doc) so each step teaches the next:

1. **Observation** - what the code/paper/test actually showed
2. **Invariant impact** - which anti-inflation invariant this affects
3. **Assumption update** - what we now believe more/less strongly (→ `assumption-ledger.md`)
4. **New hypothesis** - what attack idea this opens or weakens (→ `hypotheses.md`)
5. **Kill criteria** - what would close that idea
6. **Next action** - the smallest useful follow-up

**Every document is living:**
- `audit/invariant-map.md` changes when we discover a new enforcement point or assumption.
- `audit/boundary-audit.md` changes when we find one component relying on another.
- `audit/checks-coverage.md` changes when a check is read, mapped to a version path, or found to be assumed-but-not-verified.
- `audit/assumption-ledger.md` changes whenever confidence in a belief moves.
- `ideas/hypotheses.md` changes after every meaningful observation.
- `fixtures/` grows only from hypotheses that became concrete.
- `LOG.md` records **why priorities changed**, not just what happened.

### Assumption ledger (`audit/assumption-ledger.md`) - the process memory

The key cross-cycle artifact. Without it the work fragments into scattered notes; with it, each old step teaches the next. Each row:

| Field | Example row 1 | Example row 2 |
|---|---|---|
| **Assumption** | BP+ verifies exactly the same commitments used in the balance equation | Deserialization rejects non-canonical points before verification |
| **Evidence** | traced call from X to Y | function A calls B |
| **Exact symbol** | `rctSigs.cpp::verRctSemanticsSimple` | `serialization`/`ge_frombytes_vartime` call site |
| **Repro** | `grep`/trace command or fixture that re-checks this | command or fixture |
| **Confidence** | medium | low |
| **Status** | open | strengthened |
| **If false** | inflation possible (range vs balance disagreement) | transcript ambiguity / torsion risk |
| **Next check** | inspect vector construction before the call | verify all proof fields use the same decoder |

The primary fields are **evidence / exact symbol / repro / confidence** - what makes a row re-verifiable. *Model+version* is kept only as a light optional tag (it already rides on each `LOG.md` cycle header); a low-confidence result tagged from a weaker model is a re-open candidate, but model provenance is not a first-class column competing with the evidence.

Status vocabulary: `open | strengthened | weakened | closed | promoted-to-hypothesis` - so the ledger can be scanned for what changed over time.

### LOG.md cycle header template

To make the loop frictionless, every cycle in `LOG.md` starts from this template:

```
## Cycle N - YYYY-MM-DD - Model: <model+version> - Target: <invariant/boundary>

Starting question:
Files inspected:
Observation:
Invariant impact:
Assumption updates:
Hypotheses opened/closed:
Priority change:
Next smallest action:
```

### The completion rule

**No step is complete until it produces one of: a closed assumption, a new hypothesis, a reprioritization, or a confidence change on an existing assumption (strengthened/weakened) backed by cited evidence.** This keeps the work from decaying into passive reading - but note that *"no new lead; confidence in assumption X increased, evidence: `commit+file+symbol`"* is a fully valid, valuable outcome. The rule demands a recorded update to the belief state, **not** a manufactured hypothesis.

---

## Durability: built to be re-run by future models

The workspace is designed so a **newer model can resume it cold** - rebuild the belief state fast, mechanically re-verify past results, and spend its capability on the open frontier rather than redoing covered ground. The mechanisms:

1. **State over narrative.** The resumable state is structured, model-agnostic markdown - `invariant-map.md`, `assumption-ledger.md`, `hypotheses.md`, `checks-coverage.md` - rebuilt by reading, not re-deriving.
2. **Reproducible & scripted.** Pinned commit + `repro/manifest.md` (commit, compiler/dep/OS versions) + every experiment as a **committed deterministic script + fixture**. One runner (`repro/run-all.sh`, Phase 4) re-executes the whole corpus so any model can reconfirm or refute prior results.
3. **Durable references.** Cite **commit + file + symbol** (e.g. `rctSigs.cpp::verRctSemanticsSimple`), with line numbers only as a convenience - bare `file:line` decays when the pin advances.
4. **Re-baseline + re-open on re-run.** Diff the pinned commit against current `monero` master so findings are re-checked against code that may have moved; record any new pin. A low-confidence result (lightly tagged with the model that produced it) is a prime re-open candidate when a stronger model arrives.
5. **Re-entry protocol** (in `CLAUDE.md` as it firms up): read `CLAUDE.md` → `AUDIT-MEMO.md` → `assumption-ledger.md` → `checks-coverage.md` → re-run `repro/run-all.sh` → re-open low-confidence assumptions and residual risks → pick the top open target and start a new cycle.

**Practical rule:** if a result can't be re-verified later without the model that produced it, it isn't done - turn it into a fixture + script, or a ledger row with a concrete `next-check`.

---

## Phase 0 - Scaffold & clone (BOOTSTRAP, run once)

1. Create the directory tree above.
2. **Artifact-safety gate (before any testing).** Write `DISCLOSURE.md` first - the binding responsible-disclosure + artifact-handling policy, **aligned with Monero's [VULNERABILITY_RESPONSE_PROCESS.md](https://github.com/monero-project/meta/blob/master/VULNERABILITY_RESPONSE_PROCESS.md)**. `DISCLOSURE.md` is the single source of truth; the rest of this plan only points to it. In brief, it must bind:
   - **Discovery, not exploitation.** **Never exploit any public/live network (mainnet, testnet, or stagenet)** - Monero policy prohibits *"active exploiting against the Monero networks"* and scopes *only the code, not the live sites*. Private controlled PoC validation on a **fully-isolated network we control** (regtest-style / `--offline`, private genesis) is allowed **solely to produce the disclosure PoC**.
   - **Local-only artifacts.** Exploit construction/code/fixtures stay local, never pushed or shared; only sanitized control/rejection cases circulate. This binds hardest before anything lands in `fixtures/` or `experiments/`.
   - **PoC-or-nothing + mandatory AI disclosure.** A report needs a *"working proof of concept and relevant logs"* (speculative reports are spam-closed and banned), and Monero requires *all AI usage be disclosed at every stage* - so this 100%-AI project states that up front.
   - **Channel & terms:** HackerOne (`hackerone.com/monero`) or PGP email to maintainers (luigi1111, moneromooo); inflation = **HIGH** severity; coordinated embargo up to ~90 days.
3. `git clone https://github.com/monero-project/monero` into `monero/` - **full history** (not shallow), because the historical-diff lens needs `git blame`/`log`. Then **operationally pin** it: record the current `master` tip hash in `CLAUDE.md` and `LOG.md`, and immediately `git -C monero checkout <hash>` to sit in **detached HEAD at that exact commit**. This freezes the working tree so every documented `commit+file+symbol` (and convenience line) reference stays valid - all later commands run against the pinned commit, never a moving `master`. (To intentionally advance the pin later: record the new hash, `checkout` it, and note the bump in `LOG.md`.) Do **not** init submodules or build yet.
4. Write `CLAUDE.md` (workspace charter): goal, scope (master only, Layer-2/invariant focus), the methodology loop, the pinned commit, and a pointer to `DISCLOSURE.md` for the handling policy.
5. Drop the research dossiers we already produced into `research/`.

## Phase 1 - Invariant map + focused research (BOOTSTRAP the belief state; research stays ongoing)

6. **Seed the invariant map (`audit/invariant-map.md`) - enough to begin, not to completion.** Enumerate the anti-inflation invariants and map each to its **best-known** enforcement symbol(s); leave unknowns marked `?` rather than guessing. This is the anchor that keeps the audit pointed at "where could inflation enter" rather than "read crypto code" - but it is a starting scaffold, not a deliverable to perfect before reading code. **The first real deliverable is one traced BP+ path with exact symbols (Lens A), not a fully-filled matrix.** Starting set:
   *RingCT-level (per transaction):*
   - every input key image is unique (no double-spend), and in the prime-order subgroup
   - every spent output exists and is mature (coinbase maturity / unlock time)
   - every RingCT amount commitment is well-formed
   - every hidden output amount is in range `[0, 2^64)` (range proof)
   - `sum(input pseudo-output commitments) = sum(output commitments) + fee*H` (balance)
   - tx version/type cannot route around any of the above
   - the parsed tx bytes equal the meaning that consensus actually verifies (parse == verified object)

   *Transaction/block boundary - an inflation bug can hide here, not only inside RingCT. These are audited in the block-level section of `audit/boundary-audit.md`:*
   - **miner-tx / emission rules:** coinbase output total ≤ block-reward formula + total fees; emission schedule / tail-emission enforced; no extra coinbase outputs
   - **fee handling:** fee is non-negative, doesn't overflow when summed across a block, and the fee used in the balance equation equals the fee credited to the miner
   - **legacy / non-RingCT input amounts:** for pre-RingCT (cleartext-amount) inputs and ring sigs, amounts are derived/summed correctly with no overflow, and these paths can't be reached to bypass RingCT balance
   - **duplicate references:** no duplicate output/key-offset references within a tx's inputs; no duplicate key images across txs in the same block
   - **block-level aggregation:** the sum of per-tx checks actually constrains the block (no tx accepted in a block that mempool would reject, and vice versa); cumulative-supply accounting is consistent
7. **Seed the checks-coverage matrix (`audit/checks-coverage.md`).** Lay out the consensus checks as rows and the tx version/proof-type/input-type paths (BP vs BP+, legacy vs RingCT) as columns, plus status and an "assumed-but-not-verified" annotation. The "tx version/type cannot route around any invariant" claim is only credible once these cells are filled - it's the systematic way to find a path that silently skips a check. **Seed the structure now; fill cells as the lenses read each path** (do not try to complete it upfront).
8. **Seed proto-hypotheses now (`ideas/hypotheses.md`).** Don't wait for Phase 3 - start the ledger with the known hypothesis families as proto-hypotheses: parse-vs-verify, range-vs-balance, batch-vs-single, version-routing, fee/overflow. Each gets promoted (with a disagreement pair + reachability + kill criteria) or killed as the audit produces evidence.
9. **Background research - one short pass, time-boxed.** Do a single pass before the first code trace, then expand only when a concrete audit question demands it (no open-ended dossier-building):
   - **`research/inflation-bug-catalog.md`:** real-world inflation bugs with root cause / discovery / impact / code-lesson - Monero 2017 torsion octuple-spend (CVE-2017-12424), Zcash BCTV14 (CVE-2019-7167), Bitcoin CVE-2018-17144, the 2010 overflow, Frozen Heart / weak-Fiat-Shamir family, Mimblewimble commitment issues - plus a **root-cause taxonomy**. Note which past bugs were *boundary/disagreement* bugs (most of them) to validate the strategy.
   - **`research/bulletproofs-plus/`:** BP+ paper, original Bulletproofs paper, Monero MRL notes, ZenGo BP+ audit + QuarkSlab/Kudelski BP audit PDFs. Reading notes map each algebraic verification step to what the code must do. **Provenance rule:** record source URL, retrieval date, and a content hash/checksum (e.g. SHA-256 of any PDF) in `research/SOURCES.md`, so claims are reproducible and sources can't silently change under us.

## Phase 1.5 - Build reconnaissance (BOOTSTRAP, run once, no full build)

Cheap insurance so harnesses (Phase 4) aren't designed around guessed boundaries. **This is configure-only reconnaissance: no compile, no dependency chase, no `make` yet** - the full build stays deferred to Phase 4 (consistent with the "build deferred" decision). Reading build files and a `cmake` *configure* are not a build.
- Read `CMakeLists.txt` / `src/ringct/CMakeLists.txt` / `tests/` build files to identify the **exact target names** we'd link or run (e.g. the `ringct` lib target, the `unit_tests` target, relevant `tests/fuzz/` targets) and their public headers/entry points.
- Optionally run `cmake` *configure* (or just inspect `Makefile`/depends) to see whether unit tests are wired up and note required deps - **stop short of any `make`**. Record findings (targets, deps, gaps) in `LOG.md`. This tells us in Phase 4 exactly what to build and what interface a harness must call.
- **Smoke harness inventory** (recorded in `LOG.md` alongside the build recon at bootstrap; split into its own `audit/harness-inventory.md` only when it grows): from the existing `tests/unit_tests` (e.g. the RingCT/bulletproof tests) identify and document **one known-valid tx/proof construction+verify path** and **one mutation path** (a test that builds a valid proof then tampers with it and expects rejection). Note the exact functions/fixtures they use to construct and verify. This is documentation only - **no building or fuzzing yet** - but it means later hypotheses test against the *real* construct/verify API instead of an imagined one, and the first real harness is mostly an adaptation of an existing test. This is the bridge to `repro/` and Phase 4.

## Phase 2 - Multi-angle invariant audit (CYCLE - the core activity)

BP+ is the spearpoint, but we attack invariants through **six audit lenses (A-F)**, anchored by the Phase-1 invariant map + checks-coverage matrix, worked in a defined order (not a parallel fan-out - consistent with the step-by-step, minimal-agent pace). **The lenses are not a menu to cover in one go: Lens A is the first concrete cycle (one traced BP+ path); B-E are subsequent cycles, each run through the loop above as the audit surfaces targets.** Order:

1. **Invariant map + checks-coverage matrix** (the Phase-1 anchors every lens points back to - not a lens itself)
2. **BP+ verification path** (Lens A) - **the first cycle; start here**
3. **Boundary mismatches** (Lens B) - including its serialization and block-level sections
4. **Single vs batch verification** (Lens C)
5. **Error handling & return values** (Lens D)
6. **Historical diffs** (Lens E)
7. **Spec-vs-implementation differential** (Lens F, `research/papers/`) - cross-cutting; applied when auditing any primitive that has a paper

Plus a **cross-cutting negative-space pass** applied *within* every lens, recorded in the **assumed-but-not-verified** column of `audit/checks-coverage.md`: for each check we read, ask - what does this assume but not verify? where was that assumption supposedly established earlier? can a version/type/serialization edge case skip it? does it **fail closed** on malformed data?

**Lens A - BP+ verification path (`audit/bp-plus-verification-path.md`)** - the deep spearpoint. Annotated trace from tx entry to the range-proof math, every check cited as `commit+file+symbol`:
- `tx_verification_utils.cpp` (`ver_mixed_rct_semantics` / `expand_tx_and_ver_rct_non_sem`) -> `rctSigs.cpp` (`verRctSemanticsSimple`, `verBulletproofPlus`) -> `bulletproofs_plus.cc` (`bulletproof_plus_VERIFY`, incl. batch overload) -> primitives in `rctOps.{cpp,h}`, `rctTypes.h`.
- Hunt list: structural/canonical-layout validation before the math (field count vs output count, `L`/`R` lengths vs `logN`, `N=64`/`logN=6`/`max_length` guards); non-canonical point/scalar encodings; Fiat-Shamir transcript completeness & domain separation (Frozen Heart class); integer/scalar overflow & off-by-one in `M` padding; whether the range proof binds the **same** commitments the balance check sums.

**Lens B - Boundary mismatches (`audit/boundary-audit.md`)** - the highest-value class: one subsystem validates object A, another later uses object B. This doc carries two key sections: a **serialization/canonicalization** section (the parse/encoding boundary) and a **block-level** section (the tx/block boundary). Audit these specific pairs for disagreement:
- tx parsing vs tx hashing (does the hashed/committed form equal the parsed-and-verified form?) → serialization section
- serialized proof fields vs in-memory proof structs (does deserialization normalize/pad/truncate? do all fields use the same decoder? are non-canonical points/scalars rejected pre-verify?) → serialization section
- commitments passed into the range proof vs commitments used in the balance equation
- pruned tx data vs full tx data
- mempool validation vs block validation (anything accepted into a block but not enforced in mempool, or vice versa) → block-level section
- miner-tx/emission, fee summation, duplicate refs, block aggregation → block-level section
- wallet-created tx shape vs consensus-accepted tx shape (consensus is the looser, riskier set)
- single verification vs batch verification (see Lens C)

**Lens C - Single vs batch verification** - its own lens (output folded into Lens A/B docs). For each proof type, reason through: verify singly; batched alone; batched with valid neighbors; batched with duplicate or reordered proofs. **Any disagreement between single and batch is extremely interesting** (batch collapses many proofs into one weighted MSM - a weighting/aggregation flaw can pass a bad proof only when batched).

**Lens D - Error handling & return values (error-handling section of `audit/boundary-audit.md`)** - boring control-flow bugs are catastrophic in consensus code. Grep/read for: ignored boolean return values; exceptions silently converted into success/defaults; `CHECK_AND_ASSERT*` macro behavior differences (which abort, which return, which are no-ops in release); debug-only `assert`s guarding consensus; fail-open branches; fallback paths for old tx versions.

**Lens E - Differential vs historical versions** - once a suspicious area surfaces, diff the pinned commit against older releases and known audit fixes. Looking for: a check added in one path but not a sibling path; old assumptions surviving a refactor; legacy-compat code preserving risky behavior; comments and code that disagree.

**Lens F - Spec-vs-implementation differential (`research/papers/`, manifest in `research/papers/README.md`)** - added Cycle 4. We now hold the primary papers (Zero-to-Monero 2.0, BP+, CLSAG, Bulletproofs, MRL-0005), their audit reports, and the historical Monero inflation/double-count disclosure writeups. The technique: for a primitive under audit, extract the EXACT construction from the paper (FS transcript inputs, challenge derivation, verification equation, stated soundness *assumptions*) and diff against the verifier code - hunting the Frozen-Heart class (code fails to bind something the proof assumes bound) and any check the proof needs that the code skips or applies in a different order/encoding. A mismatch is a spec-vs-code disagreement (top-tier). The disclosure writeups feed a parallel "bug-idiom" pass: map each shipped historical bug to the invariant (I1-I8) it broke and look for an uncovered analog. **Standing TODO list lives in `research/papers/README.md`** (BP+ transcript diff; CLSAG key-image-as-external-assumption; disclosure-shape pass) - recovered each cycle so the corpus never sits disconnected.

**Cross-lens input list - consensus-reachable weird inputs**, split into categories for systematic coverage. For each lens, push these weird-but-parseable shapes through on paper:
- **Tx shape:** zero outputs; one output; many outputs near protocol limits; unusual input/output count combinations.
- **RingCT structure:** malformed proof-vector lengths; duplicated commitments; mismatch between commitment count and output count; proof type vs tx type mismatch.
- **Cryptographic encodings:** identity/torsion/low-order points; non-canonical point encodings; non-reduced (`>= L`) scalar encodings; zero scalars where non-zero is assumed.
- **Version / history:** legacy tx versions still accepted during chain sync; legacy BP (vs BP+) path; deprecated-but-reachable type routing.
- **Chain-context state:** unusual fee/amount edge cases; boundary unlock-time values; coinbase maturity boundaries; key-image already-spent vs in-same-block.

These shapes feed `audit/checks-coverage.md` - the table of every check a tx must clear (and on which version path), so we can see what is *not* checked. Each weird shape carries the **reachability** question into Phase 3: can it actually reach consensus validation on the pinned commit and the relevant hardfork path?

## Phase 3 - Generate, rank & falsify hypotheses (CYCLE)

10. Promote proto-hypotheses (from Phase 1 step 8) and add new ones from the audit. Each hypothesis records: **(a)** the invariant it would break, **(b)** the **disagreement pair** it exploits (parser-vs-verifier, range-vs-balance, single-vs-batch, mempool-vs-block, old-vs-new version), **(c)** **consensus-reachability** (required) - can this shape actually reach consensus validation on the pinned commit and the relevant hardfork/version path? If it cannot be reached, the hypothesis is dead on arrival - kill it here before spending a cycle, **(d)** a falsifiable test, **(e)** **explicit kill criteria** - the concrete observation that closes it (e.g. *"if every decoded point passes through `ge_frombytes_vartime` and is rejected on failure before transcript hashing, mark the non-canonical-point hypothesis closed unless another parse path exists"*), **(f)** difficulty, **(g)** status.
11. **Rank by disagreement potential** (among reachable hypotheses only). Hypotheses that pit two layers against each other rank above pure cryptographic-break ideas - they're historically more fruitful and far cheaper to test. Re-rank as tracks report in.

## Phase 4 - Test promising hypotheses (CYCLE - build deferred until here)

12. When a hypothesis is concrete, **then** set up the build (deps + cmake the relevant libs) and write the smallest harness that constructs the crafted input and feeds it to the **real** verifier (`bulletproof_plus_VERIFY` / `verRctSemanticsSimple`) to see if it's wrongly accepted. Prefer a standalone harness linking `libringct`, or a case under `tests/unit_tests`; `tests/fuzz/` exists if we escalate.
13. **Every hypothesis produces artifacts in `fixtures/` (the consensus-weirdness corpus)**, so the project stays empirical not narrative: (i) an accepted **valid control** case, (ii) a **rejected invalid mutation**, (iii) the **targeted weird case**. Build this corpus early, even by hand, before any full fuzzing.
14. **Validate the harness** against a known break (reproduce a historically-patched bug, or hand-mutate a valid proof and confirm rejection) so "verifier rejected it" means the test is real, not broken.
15. **End-to-end validation on a private, isolated network (the decisive test) - predict then observe.** A wrongly-accepting verifier *function* is strong evidence, but the decisive confirmation is real full-node consensus behavior end-to-end. Run the crafted tx/block through a real `monerod` on a **fully-isolated network we control with no public peers** (regtest-style / `--offline`, private genesis / fixed-difficulty) - **never** against mainnet, testnet, or stagenet (see `DISCLOSURE.md`). **Predict the outcome in writing first** (the whole point): before running, state the expected observable - e.g. *"honest consensus should reject tx X; if the bug is real, the node accepts it, it confirms into a block, and total emission / supply accounting (e.g. the `get_coinbase_tx_sum` RPC) rises by crafted delta D."* Exploit **confirmed iff observed behavior matches the "bug is real" prediction and diverges from the honest baseline**; a mismatch = it didn't work (logged as such). The captured prediction-vs-observation + node logs + deterministic repro become the **"working proof of concept and relevant logs"** the Monero report requires - generated entirely on our own infrastructure. A confirmed result **triggers immediate responsible disclosure per `DISCLOSURE.md`**.
16. Record every result + kill-criteria outcome in `LOG.md`. On a dead end, feed the lesson back into Phase 2/3 and re-rank - and **close hypotheses against their kill criteria** so dead ideas don't pile up.

---

## Critical files (in `monero/`, against the pinned commit)

- `src/ringct/bulletproofs_plus.cc` - **primary target**; `bulletproof_plus_VERIFY`
- `src/ringct/bulletproofs.cc` - legacy BP path (still consensus-reachable for old txs)
- `src/ringct/rctSigs.cpp` - `verRctSemanticsSimple`, `verBulletproofPlus`, `verRctNonSemanticsSimple`
- `src/ringct/rctOps.{cpp,h}`, `src/ringct/rctTypes.h` - commitment primitives, `H`, `L`, proof structs
- `src/cryptonote_core/tx_verification_utils.cpp` - consensus orchestration / version gating
- `src/cryptonote_core/blockchain.cpp` - `check_tx_inputs`, key-image subgroup + double-spend, maturity, `validate_miner_transaction` (emission/coinbase total)
- `src/cryptonote_basic/cryptonote_basic_impl.cpp` / `cryptonote_tx_utils.cpp` - `get_block_reward` (emission formula), `construct_miner_tx`, fee summation - for the tx/block-boundary invariants
- serialization layer (`src/serialization/`, `cryptonote_basic` tx (de)serialization) - for Lens B parse-vs-verify
- `tests/fuzz/`, `tests/unit_tests/` - reference for harnessing later

(All symbols/lines to be re-confirmed against the pinned commit during Phase 2 and cited as `commit+file+symbol`; the research map is a guide, not gospel.)

## Verification / how we know it's working

- **Setup correct** when: tree exists, `monero/` cloned at a recorded commit, dossiers in `research/`, `CLAUDE.md` states goal+scope+commit. (`ls`, `git -C monero rev-parse HEAD`.)
- **Audit progress** measured by: `audit/invariant-map.md` mapping every invariant to enforcement symbols; the audit-lens docs (`bp-plus-verification-path.md`, `boundary-audit.md`, `checks-coverage.md`) populated with real `commit+file+symbol` refs; `audit/assumption-ledger.md` accumulating beliefs with confidence + if-false + next-check; `ideas/hypotheses.md` holding ranked, reachable hypotheses each with a disagreement pair and kill criteria. **Healthy process check:** every logged session ends with a belief-state update - a closed assumption, a new hypothesis, a reprioritization, or an evidenced confidence change. (A strengthened assumption with a cited symbol counts; only a session that records *nothing* was passive reading.)
- **A hypothesis tested end-to-end** (Phase 4) escalates through a ladder, with the expected outcome **predicted in writing before each run**: (1) feed the crafted input to the real verifier *function* with a known-bad control proving the harness works (artifacts in `fixtures/`); (2) run it through a real `monerod` on a fully-isolated network we control. A genuine finding = observed behavior matches the "bug is real" prediction and diverges from the honest baseline; that run's logs + repro are the PoC for disclosure.
- **If something real is found:** stop and disclose **per `DISCLOSURE.md`** (the single source of truth) - private report with working PoC + the mandatory AI-usage disclosure, no public PoC, no live-network exploitation, honour the embargo. Acceptance artifacts in `fixtures/` / `experiments/` stay local-only; only sanitized control/rejection cases circulate.

- **Negative-result success state (the project is not open-ended).** Finding no bug is a legitimate, valuable outcome - not a failure. After an agreed number of cycles (or when the top-ranked hypotheses are exhausted), produce `AUDIT-MEMO.md`: a defensible summary listing the invariants checked and how, the assumptions closed (with evidence), the residual risks / assumptions still open at low confidence, what was *not* covered, and the next highest-value targets for a future pass. This memo is the deliverable whether or not a bug is found, and it's safe to share (no acceptance fixtures). It prevents the workspace from becoming an endless read.

## Notes / non-goals

- No multi-agent fan-out at this stage; step by step, user in the loop.
- Build toolchain intentionally not set up until Phase 4.
- Bootstrap once, then cycle - phases are activities, not a one-way pipeline.
- Every hypothesis must have explicit kill criteria - no undead ideas.
- No step is complete without a belief-state update: a closed assumption, a new hypothesis, a reprioritization, or an evidenced confidence change.
- Defensive security research; the workspace `CLAUDE.md` carries the ethics/disclosure note.

## Cross-model continuation: verify vs. expand mode

Once this repo is forked to a **different** model, two modes are distinct (set the
active one on STATE.md's CROSS-MODEL MODE line; runtime-neutral spec in
[`../PORTING.md`](../PORTING.md)):

- **Verify mode** (the scientific point of a second model): re-derive a *closed*
  assumption from the pinned source and record **confirm / dispute / refine** - do
  NOT take the ledger on trust. Start from the ranked
  `audit/replay-queue.md`; log to `audit/cross-model-review.md` (append-only, never
  overwrite a ledger row). A dispute is a promote-to-hypothesis event; if it looks
  live, STOP and follow `../DISCLOSURE.md`.
- **Expand mode**: work the `open` / `parked` angles in `ideas/attack-angles.md`
  (all status-tagged), as normal cycles.

**Two-pin rule.** Verify mode MUST stay on the pinned commit `101e607139…` for an
apples-to-apples replay of the negative. Only expand mode (or the M3/M7
master-differential) may advance the pin - and a new pin is a **new** point-in-time
result, not a re-verification of the old one; say so in LOG/STATE.

**Provenance tag.** Tag the **judging** model on every closed/disputed claim in the
ledger, LOG, and cross-model-review: `[judge: opus-4.8]` / `[judge: gpt-5.5]`. Once
a fork runs, these files hold claims from more than one author model; without the
tag you cannot tell one model's belief from another's or locate divergence. Per
`../DISCLOSURE.md` §3, any report must disclose **all** contributing models (the
original run and every reviewer), at every stage.
