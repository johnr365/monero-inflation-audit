# DISCLOSURE.md - binding responsible-disclosure & artifact-handling policy

**Read this before producing any artifact.** This is the single source of truth for
safety and disclosure in this workspace; `AGENTS.md` and the per-audit `PLAN.md` (e.g.
`legacy-audit/PLAN.md`) only point here.
It is aligned with Monero's [VULNERABILITY_RESPONSE_PROCESS.md](https://github.com/monero-project/meta/blob/master/VULNERABILITY_RESPONSE_PROCESS.md) (VRP).

## 1. Discovery, not exploitation

The goal is to **find and responsibly disclose** an inflation/counterfeiting bug, never
to exploit one. Exploitation is out of scope in every form.

- **Never exploit any public/live network - mainnet, testnet, or stagenet.** Monero's
  VRP prohibits *"active exploiting against the Monero networks"* and scopes *only the
  code, not the live sites*. All three networks count as "the Monero networks."
- **Private controlled PoC validation is allowed - solely to produce the disclosure
  PoC.** End-to-end validation runs on a **fully-isolated network we control** with no
  public peers (regtest-style / `--offline`, private genesis / fixed difficulty). This
  is the only place an exploit is ever run, and only to generate the required logs.

## 2. Local-only artifacts

- Exploit construction, code, and fixtures that demonstrate acceptance of an
  inflationary tx/proof stay **local-only**: never pushed to a public remote, never
  shared, minimally documented.
- Only **sanitized control / rejection cases** circulate (a valid proof that verifies, a
  bad proof that is correctly rejected). The privacy rule explicitly covers each audit's
  local-eval dirs — `fixtures/`, `experiments/`, and `repro/` (currently
  `legacy-audit/{fixtures,experiments,repro}`; any `fcmp-audit/` equivalents are covered
  too). `repro/` is local-only because `run-all.sh` re-executes
  the exploit corpus and a confirmed-bug run produces the working PoC + logs (the most
  sensitive artifact in the project). If a sanitized, exploit-free runner is later worth
  publishing, add a deliberate, reviewed `.gitignore` carve-out for that specific file -
  do not un-ignore the directory.
- One such carve-out exists today: the sanitized, human-reviewed defensive artifacts
  (models and defensive patches, no exploit-capable code) under
  `legacy-audit/gpt-5.5-retest/artifacts/experiments/`, enumerated in
  `scripts/approved-artifacts.txt` and enforced by `scripts/prepublish-check.sh`.
  Everything else under `fixtures/`, `experiments/`, or `repro/` remains local-only.
- Cloning the public source is itself zero-risk; this gate binds hardest before anything
  lands in any audit's `fixtures/`, `experiments/`, or `repro/` (e.g. `legacy-audit/repro/`).

## 3. Reporting bar: PoC-or-nothing + mandatory AI disclosure

- A report **must** include a *"working proof of concept and relevant logs"*.
  Speculative / unverified reports are *closed as spam and earn a permanent ban*. So we
  only report a candidate that passed the private end-to-end test (PLAN Phase 4).
- **Mandatory AI-usage disclosure.** Monero requires *all AI usage be disclosed at every
  stage of the report*; non-disclosure = immediate disqualification. This project is
  **100% AI-executed**, and the report must state that prominently and up front.

## 4. Channel & terms

- **Submit via** HackerOne (`hackerone.com/monero`) or PGP-encrypted email to the listed
  maintainers (luigi1111, moneromooo). Do not disclose anywhere else first.
- Inflation / coin-creation is **HIGH** severity. Expect a coordinated process of up to
  ~90 days; **honour the embargo** - no public PoC, no deployment, no early disclosure.

## 5. If something real is found

Stop other work and disclose per this document: private report, working PoC + logs from
the private isolated-network run, AI-usage disclosure up front, embargo respected.

---

*Unattended-run note: discovery and disclosure are human-decision points. An automated
loop must NEVER file a report, run against any live network, build a PoC, or share an
artifact. If a candidate looks real, it logs the finding to the active audit's `BLOCKERS.md`
(type: `safety-gate`), raises the run's out-of-band safety signal for the human, and
**continues independent static analysis on the remaining targets** — it does not halt the
whole run; a human handles all disclosure. (Authorized 2026-07-11: this replaces the earlier
"logs and stops" rule with "logs and continues independent static work" for unattended
static-analysis runs; the hard prohibitions — no report, no live network, no PoC, no sharing —
are unchanged.)*

*Candidate vs confirmed finding: "continue" applies only to an **unattended credible candidate** —
log privately, raise the human sentinel, and continue independent static analysis only. Once a
**human confirms and escalates a real finding**, the human takes control and §5 above governs
(stop other work and disclose); "continue-on-candidate" is never authority to keep running past a
human-confirmed vulnerability.*
