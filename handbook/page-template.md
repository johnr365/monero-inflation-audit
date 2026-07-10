# page-template.md — canonical per-component page schema (the contract)

Every `out/components/<component>.md` page is YAML front-matter (machine-extractable labels) + fixed
H2 sections, in the order below, so pages are comparable and machine-checkable. Derive everything
from source + in-tree comments at the pin. Cite `file:line` or `file::symbol` (paths relative to
`src/<subdir>/`) for every factual claim.

## YAML front-matter
```
---
component: <subdir>                            # for _src-root, the literal "_src-root"
path: src/<subdir>/                            # for _src-root, "src/" (it is not a subdir)
owned_paths: ["src/<subdir>/**"]               # glob list this component OWNS — the source of truth
                                               #   for component-map.json. Usually one glob; the
                                               #   merge/fold/loose-file cases need several:
                                               #   blockchain_db: ["src/blockchain_db/**","src/lmdb/**"]
                                               #   crypto:        ["src/crypto/**"]   (incl crypto/wallet/**)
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

## Body H2 sections, in this exact order
1. **Purpose** — 2–4 sentences from code/comments only.
2. **Key files & symbols** — table `file | symbol | role | path:line`.
3. **Public surface / entry points** — externally callable fns, RPC handlers, CLI cmds, headers.
4. **Inbound relations** — who calls/includes this (`from-component → symbol`, cite caller file:line).
5. **Outbound relations** — what it calls/includes (CMake `target_link_libraries` + `#include`, cited).
6. **Key data structures** — types it owns / that cross its boundary; field-level if consensus-relevant.
7. **Consensus reachability** — shortest path to a block/tx accept-or-reject decision, or
   "not consensus-reachable". This field drives the consensus-class severities.
8. **Trust boundaries & untrusted inputs** — where attacker bytes enter (wire blob, RPC body, P2P
   msg, wallet file, seed), each named with file:line.
9. **Per-bug-class risk** — one H3 per class (7 classes). Each H3 restates the front-matter label.
   A **non-`none`** label MUST be justified with four **explicitly labeled, individually cited** fields:
   - `attacker_input:` where attacker-controlled bytes enter — cited `file:line`.
   - `effect:` the supply/consensus/security effect if the path succeeds — cited `file:line`.
   - `enforcing_check:` the check that blocks it, cited — or the literal string `none found`.
   - `boundary_condition:` the gate it lives under (HF version / auth / config) — cited or `n/a`.
   A **`none`** label instead carries a one-line `non_reachability:` justification.
10. **Open questions / unverified** — what you couldn't resolve from code alone (feeds the cross-walk).
11. **Provenance** — model, passes, files read, and an explicit attestation:
    "did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/
    experiments/repro/gpt-5.5-retest/research papers)".

## Deep symbol annexes (`out/deep/<component>.symbols.md`) — 8 consensus-critical subdir components
Add, beyond the breadth page:
- a **call-chain table**: caller → callee, down to the block/tx accept-or-reject decision.
- a **per-symbol risk row** for each consensus-critical symbol, stating the property it
  enforces/assumes **in your own words** (never copied from any audit artifact — you have none).

## Rules
- 7 risk keys are fixed; every page has all 7.
- No uncited non-`none` label is admissible.
- Reachability caps consensus-class severity: a non-consensus-reachable component caps
  inflation/double_spend/chain_split at none/low unless you show an indirect path.
- Use the risk vocab (sev/like/conf) — deliberately disjoint from any audit ID scheme.
