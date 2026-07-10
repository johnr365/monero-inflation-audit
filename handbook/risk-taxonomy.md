# risk-taxonomy.md — bug-class definitions, scales, citation rubric (blind-safe)

Label every component for ALL 7 critical bug classes below. This is a coverage map and second axis,
**not** a proof of correctness — it shows where risk concentrates and where attacker bytes can reach
a consensus decision; it does not prove the absence of bugs.

## The 7 fixed bug-class keys
| key | definition |
|---|---|
| `inflation` | creating XMR out of nothing; emission/supply-cap break; a proof/signature that lets value appear without a matching input. |
| `double_spend` | spending the same output more than once; key-image / spent-tracking bypass (de-facto inflation). |
| `chain_split` | consensus divergence — nodes disagree on validity, splitting the chain (whether or not it breaks supply). |
| `consensus_dos` | an input that halts/wedges validation or makes nodes reject valid chains (liveness), without necessarily a supply break. |
| `theft_keycompromise` | stealing funds / leaking or weakening keys; spending another party's output. |
| `privacy_leak` | deanonymization — linking outputs, revealing amounts, breaking ring/stealth-address privacy. |
| `rpc_wallet_rce_dos` | remote code execution or denial of service via RPC, wallet, or daemon input surfaces. |

## Scales
- **Severity** (impact): `crit | high | med | low | none`.
- **Likelihood** (reachability from attacker input): `likely | poss | rare`.
- **Confidence** (your own trace quality): `high | med | low`.

## Severity counterfactual (anchor — read this before labelling)
Anchor severity to a **consistent counterfactual: the impact if this specific enforcing check were
absent** — NOT to your residual unease about a component you couldn't fully trace. Without the
audit's reassurance a blind labeller tends to over-assign high/crit on consensus components; resist
that. If you cannot show a path from attacker input to effect, the severity is low/none, not high.

## Citation rubric — every non-`none` label MUST carry
(a) the path `attacker-input → symbol → effect`, **each hop cited** `file:line`;
(b) the enforcing check (cited) **or** the explicit statement that **none was found** (`none found`);
(c) the boundary condition (HF gate / version / auth / config), cited or `n/a`.

These map to the page's four required H3 fields: `attacker_input:` (a, input hop), `effect:` (a,
effect hop), `enforcing_check:` (b), `boundary_condition:` (c). **No uncited non-`none` label is
admissible — verification rejects it.**

## Reachability cap
A component that is **not consensus-reachable** caps `inflation` / `double_spend` / `chain_split` at
`none`/`low` unless you explicitly demonstrate an indirect path to a block/tx accept-or-reject
decision. State the reachability in the page's "Consensus reachability" section; it drives these caps.

## `none` labels
Carry a one-line `non_reachability:` justification (why attacker bytes can't reach this effect here).
