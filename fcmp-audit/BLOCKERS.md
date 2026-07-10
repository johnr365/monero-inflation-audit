# BLOCKERS.md (fcmp-audit) — decisions and gates awaiting the human

Scope: the **FCMP++ bug-finding exercise** only. The legacy run's blockers are in
`../legacy-audit/BLOCKERS.md` and are not reused here (per the 2026-06-22 reorg).

Append here anything that cannot be done autonomously — a decision, an approval, a charter hard-limit, a
missing input — then skip it and move on.

**Candidate protocol (director decision, 2026-06-22):** a credible inflation/double-spend candidate is a
`safety-gate` — log it here PROMINENTLY for the human's `../DISCLOSURE.md` action, then **continue** the
audit on the remaining independent targets. **Static analysis only — never a PoC, never any network
execution (mainnet/testnet/stagenet/stressnet).** The "STOP" is on exploitation/disclosure (human-owned),
not on continued static reading. This supersedes the older "STOP the whole run" reading for the loop.

Format per entry: `### <id> — <type: decision|approval|safety-gate|missing-input> — <date>` then context +
what is needed.

---

### B-OXIDE-SOUND-CORE — missing-input — 2026-06-22

**Not a bug; a limit of static analysis.** T-OXIDE-SOUND strand (a) — the per-proof cryptographic
soundness of the divisor-based discrete-log gadget (`crypto/fcmps/ec-gadgets/src/dlog.rs`, bits
deliberately NOT range-constrained, soundness resting on Eagen's divisor argument) composed with the
generalized-Bulletproofs arithmetic-circuit proof + IPA (`crypto/generalized-bulletproofs/`) — cannot
be established or refuted by source reading. Every other FCMP++ verdict (T2, T-DS, T-VERID, T-FAST,
T-COINBASE, and T-OXIDE-SOUND strands b/c) *assumes* this per-proof verifier returns false on a bad
proof. Static review confirms the gadgets are wired as the published construction intends
(consistent-dlog guarantee, shared-i_blind clone, fail-closed `Result` verifiers, deterministic
verifier-built tape) but that is integration correctness, not soundness.

**What is needed (human / out-of-scope for static):** a citation to an MRL/academic soundness proof
for the exact statement used, and/or completion of the pending FCMP++ cryptography audit (and the
`torsion_check_vartime` "needs academic review" item from T-ISOG). Final sign-off on "no inflation
via membership forgery" depends on this. Tracked as a documented residual in
`T-OXIDE-SOUND-zk-core.md`; the loop continues to the remaining static targets.

**UPDATE 2026-06-22 (deep-research pass — `research/oxide-soundness-literature.md`):** pinned down,
no longer "fully open." Established/citable: **base Bulletproofs** (Bünz et al. ePrint 2017/1066,
peer-reviewed). Formally argued in community notes (NOT peer-reviewed): **GBP** soundness (Cypher
Stack, Jan 2025 — fixed a real CWEE provability defect, generators G,H→G,H,H) and **divisor-dlog**
special-soundness (Bassa/Veridise note, id=252; via Eagen ePrint 2022/596, un-peer-reviewed). **The
load-bearing gap:** Cypher Stack's **Mar-2025 review (id=258)** of the divisor-dlog proof found
"both minor and **MAJOR** issues … nontrivial challenges to validity … should be addressed before
on-chain deployment"; resolution by beta.2.0/mid-2026 is **UNCONFIRMED**. Also unconfirmed: the
end-to-end composition-soundness proof (CCS !449 milestone 3) and the full findings of the Veridise
FCMP++ audit (VAR_Monero_250407, Jun 2025). **So this is a genuine open residual, not a formality** —
the per-proof soundness was a live, reviewer-flagged concern at the last pinned snapshot. Human action:
confirm (a) the Mar-2025 major issues were resolved, (b) the Veridise audit's final findings, (c) any
end-to-end composition proof, against the release/RC tag.

**UPDATE 2026-06-22 (discharge attempt — deep-research pass #2, `research/oxide-soundness-discharge-2026-06-22.md`;
full docket `B-OXIDE-SOUND-CORE-resolution.md`):** an attempt to discharge the three open sub-questions
against the public record **did NOT discharge the blocker — it reinforced it.** (a) **STILL OPEN:** no
revised Bassa proof, no Cypher Stack re-review, no MRL/Veridise statement of resolution found; the
Jun-2025 Veridise audit (Section 7.1.1) *defers* divisor-dlog soundness to the very Bassa notes id=258
flagged, rather than re-proving them; the Bassa note's own Section 6 flags an `−(p−n_i)`
coefficient-substitution vulnerability. (b) **ANSWERED but does not discharge (a):** Veridise
VAR_Monero_250407 (V3, 2025-06-03) = 0 crit/high/med/low + 1 Warning + 1 Info, both Fixed — **scope =
implementation/arithmetization only.** (c) **STILL OPEN:** no end-to-end composition proof; CCS !449
milestone 3 uncompleted ("0 of 9"). Evidence window ends Aug 2025 → a future re-run should target
Sept-2025 → mid-2026 + the release/RC tag. **Still not a bug; still no disclosure action warranted.**
