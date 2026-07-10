# cross-model-review.md - append-only cross-model divergence log

**What this is.** When a second model (not the original Opus-in-Claude-Code run)
re-derives an assumption in **verify mode**, it records the result here. This log
is **append-only** and lives *alongside* the original `assumption-ledger.md` - it
**never** overwrites a ledger row. Divergence between two architecturally-different
models is the highest-value signal this repo can produce; it must be captured, not
erased.

**Protocol (see `replay-queue.md` and `../../PORTING.md`).**
1. Pick an assumption `Ax` (start from `replay-queue.md`). Re-derive it from the
   pinned source **before** reading the ledger's answer.
2. Append one entry below with the template. Tag the reviewing model:
   `[judge: <model-id>]` (e.g. `[judge: gpt-5.5]`, `[judge: opus-4.8]`).
3. Verdict is one of **confirm** (independently reached the same conclusion),
   **dispute** (reached a different conclusion - this is a promote-to-hypothesis
   event: also open a hypotheses entry and, if it looks live, STOP and follow
   `../../DISCLOSURE.md`), or **refine** (same conclusion, but a caveat/edge the
   original missed).
4. Stay on the pin `101e607139…`. Do not advance it in verify mode.

**Provenance / attribution.** Once any fork runs, this file plus the ledger hold
claims from **more than one author model**. `../../DISCLOSURE.md` section 3's
mandatory AI-usage disclosure therefore spans **all** contributing models: any
report must disclose the original run **and** every reviewing model, at every stage.

---

## Template (copy for each entry)

```
### Ax - <one-line assumption> — [judge: <model-id>] — <YYYY-MM-DD>
- Verdict: confirm | dispute | refine
- Re-derivation: <how you derived it from source, independent of the ledger>
- Source anchors: <file:line @ pin, with quoted snippets>
- Diff vs ledger: <agrees / where it differs / the caveat you add>
- Follow-up: <none | promoted to hypotheses.md H<n> | safety-gate logged in BLOCKERS.md>
```

---

## Entries

*(none yet — the first cross-model reviewer appends here)*
