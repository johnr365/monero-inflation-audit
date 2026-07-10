# checkpoints — deep symbol annex (cross-check pass)

Pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. Source + in-tree comments only; this is a
**coverage map**, not a correctness proof. Paths are repo-relative. Cross-checked against
`out/components/checkpoints.md`; discrepancies are listed at the end.

Headline invariant (restated in my own words): the `checkpoints` component is a passive
trusted-hash table. On every consensus decision it touches it can **only force a REJECT** (or a
rollback / reorg-toward-a-matching-hash). It contains no path that makes a block *accepted* that
other validation rules reject, and no path that authorizes value, outputs, key images, or emission.
`check_block` returns `true` when there is no checkpoint at a height
(`src/checkpoints/checkpoints.cpp:116-119`), so absence of a checkpoint is permissive, not blocking.

---

## 1. Call-chain table — checkpoint sources → REJECT/rollback decision

Each row is one hop, `caller (file:line)` → `callee (file:line)`, ending at a block accept/reject /
rollback / reorg decision. Row labels are local to this annex (`SRC-*` = source-ingestion hops,
`DEC-*` = consensus decision points); they carry no meaning outside this file.

### Source ingestion (how hashes enter the table)

| label | caller (file:line) | callee (file:line) | what happens |
|---|---|---|---|
| SRC-1 | compiled-in: `core::init` → `m_blockchain_storage.set_checkpoints(...)` then init (`src/cryptonote_core/cryptonote_core.cpp:367-372`) | `checkpoints::init_default_checkpoints(nettype)` (`src/checkpoints/checkpoints.cpp:196`) | hard-codes per-nettype `(height,hash,difficulty)` via `ADD_CHECKPOINT2` (`checkpoints.cpp:200-274`) |
| SRC-2 | `ADD_CHECKPOINT2` / `ADD_CHECKPOINT` macros (`src/checkpoints/checkpoints.h:38-39`) | `checkpoints::add_checkpoint(height, hash_str[, diff])` (`checkpoints.cpp:77`) | parse hex hash, insert into `m_points`; reject if a different hash already sits at that height (`checkpoints.cpp:80-88`) |
| SRC-3 | JSON file: `Blockchain::update_checkpoints` (`src/cryptonote_core/blockchain.cpp:4601`) | `checkpoints::load_checkpoints_from_json(path)` (`checkpoints.cpp:277`) | reads `checkpoints.json`; only adds heights **above** the current hard-coded max (`checkpoints.cpp:288-306`) |
| SRC-4 | DNS (merge): `update_checkpoints` when `m_enforce_dns_checkpoints` (`blockchain.cpp:4608-4613`) | `checkpoints::load_checkpoints_from_dns(nettype)` (`checkpoints.cpp:313`) | fetch MoneroPulse TXT records; parse `"<height>:<hex-hash>"`; add via `ADD_CHECKPOINT` (`checkpoints.cpp:336-364`) |
| SRC-5 | DNS (warn-only): `update_checkpoints` default branch (`blockchain.cpp:4615-4626`) | `load_checkpoints_from_dns` into a **separate** `dns_points` set, then `m_checkpoints.check_for_conflicts(dns_points)` (`blockchain.cpp:4617-4619`) → `checkpoints::check_for_conflicts` (`checkpoints.cpp:184`) | conflict only logs / triggers a warn-only `check_against_checkpoints(dns_points, false)`; does NOT merge DNS hashes into `m_checkpoints` |
| SRC-6 | DNS transport (gate lives here, not in this component): `load_checkpoints_from_dns` (`checkpoints.cpp:336`) | `tools::dns_utils::load_txt_records_from_dns(records, urls)` (`src/common/dns_utils.cpp:478`) | DNSSEC + responder-count + majority-quorum gate; returns `false` (→ caller returns `true`, "no new checkpoints") if the gate is not met |

### Consensus decision points (how a stored hash forces an outcome)

| label | caller (file:line) | callee (file:line) | decision |
|---|---|---|---|
| DEC-1 main-chain | `Blockchain::handle_block_to_main_chain` (`blockchain.cpp:4030`) | `checkpoints::is_in_checkpoint_zone(blockchain_height)` (`checkpoints.cpp:109`) | gate: are we at/below the highest checkpoint? |
| DEC-2 main-chain | `handle_block_to_main_chain` (`blockchain.cpp:4032`) | `checkpoints::check_block(blockchain_height, id)` (`checkpoints.cpp:132`→`114`) | if stored hash ≠ `id` → `bvc.m_verifivation_failed = true; goto leave;` → **block REJECTED** (`blockchain.cpp:4032-4036`) |
| DEC-3 alt-chain admit | `handle_alternative_block` (`blockchain.cpp:1934`) | `checkpoints::is_alternative_block_allowed(current_height, block_height)` (`checkpoints.cpp:139`) | if `false` → `m_verifivation_failed`, **alt block REJECTED** (`blockchain.cpp:1935-1938`) |
| DEC-4 alt-chain hash | `handle_alternative_block` (`blockchain.cpp:1982`) | `checkpoints::check_block(bei.height, id, is_a_checkpoint)` (`checkpoints.cpp:114`) | if a checkpoint exists at that alt height and hash ≠ `id` → **alt block REJECTED** (`blockchain.cpp:1983-1987`) |
| DEC-5 reorg-toward | downstream of DEC-4 when the alt hash *matches* a checkpoint | reorg to alt chain (`blockchain.cpp:2139-2145`, in-tree `//FIXME: is it even possible…`) | forced switch onto the checkpoint-matching chain |
| DEC-6 difficulty | `Blockchain::check_difficulty_checkpoints` (`blockchain.cpp:986`) | `checkpoints::get_difficulty_points()` (`checkpoints.cpp:179`) | compares stored cumulative difficulty at checkpoint heights |
| DEC-7 rollback (sync) | `Blockchain::update_checkpoints` (`blockchain.cpp:4629`) | `check_against_checkpoints(m_checkpoints, /*enforce=*/true)` (`blockchain.cpp:4561`) → `points.check_block(...)` (`checkpoints.cpp:114`) | if the *already-synced* local chain disagrees with a checkpoint and `enforce==true`, **rollback** to `pt.first - 2` (`blockchain.cpp:4577-4584`) |
| DEC-8 warn-only | `update_checkpoints` default branch (`blockchain.cpp:4621`) | `check_against_checkpoints(dns_points, /*enforce=*/false)` (`blockchain.cpp:4586-4589`) | logs a fork warning only; **no rollback** |

**End state of every decision-point row: REJECT, rollback, or reorg-toward-the-stored-hash — never
"accept what other rules reject."**

---

## 2. Per-symbol risk rows

Property column = what the symbol *enforces or assumes*, in my own words (no audit artifact was
read). "Can only" column states the strongest consensus effect the symbol can produce.

| symbol (file:line) | property it enforces / assumes | can only | risk note |
|---|---|---|---|
| `check_block(height,h,is_a_checkpoint)` (`checkpoints.cpp:114-130`) | If a checkpoint exists at `height`, the supplied hash must equal it; if none exists, returns `true` (permissive). It assumes `m_points[height]` is itself trustworthy. | force a REJECT at the main-chain/alt-chain hash checks (DEC-2/DEC-4), or signal a needed rollback at DEC-7. Returning `true` on no-checkpoint means it can never *create* an acceptance. | A wrong/bogus stored hash that some nodes hold and others don't → those nodes reject the honest chain → **chain_split / consensus_dos**, not inflation. The equality test itself is sound (`==` on `crypto::hash`, `checkpoints.cpp:121`). |
| `check_for_conflicts(other)` (`checkpoints.cpp:184-194`) | For every shared height, the two sets must agree on the hash; otherwise returns `false`. Assumes the *existing* set is authoritative. | report disagreement (false). It is consulted only to decide whether DNS hashes get treated as warn-only (SRC-5/DEC-8); it never mutates state. | Conflict detection is one-directional: it protects `m_points` from being silently overwritten by a divergent DNS set. No spend/emission path. |
| `add_checkpoint(height,hash_str,diff)` (`checkpoints.cpp:77-107`) | A height may be (re-)added only with the *same* hash it already has; a different hash is rejected (`checkpoints.cpp:84-87`). Hash and difficulty strings must parse. | insert a trusted hash or reject a malformed/conflicting one. It does not validate that the hash corresponds to a real block — that trust is upstream (compiled-in constant, signed-DNS quorum, or local file). | The "same-hash-wins" rule means DNS/JSON cannot overwrite a compiled-in checkpoint. Parse failure → `false` (bounded malformed-input DoS, `checkpoints.cpp:81,100-104`). |
| `is_in_checkpoint_zone(height)` (`checkpoints.cpp:109-112`) | True iff `m_points` is non-empty and `height ≤` highest checkpoint height. Assumes the highest checkpoint marks the boundary below which hashes are pinned. | gate whether the main-chain `check_block` (DEC-2) runs. It widens/narrows *where* a REJECT can occur, never causing acceptance. | Note PoW was deliberately moved OUT of this gate (`blockchain.cpp:3976-3981`): PoW is now checked even below checkpoints, so being "in zone" no longer skips PoW. |
| `is_alternative_block_allowed(chain_h,block_h)` (`checkpoints.cpp:139-152`) | An alt block at `block_h` is allowed only if it is **above** the last checkpoint at/below the current chain height (or the chain hasn't reached the first checkpoint). `block_h==0` is never allowed. Carries in-tree `//FIXME: is this the desired behavior?` (`checkpoints.cpp:138`). | reject an alt block (DEC-3). It restricts how deep a reorg may go (no reorg past a passed checkpoint). It cannot admit an otherwise-invalid alt block. | The `upper_bound`/`--it` logic (`checkpoints.cpp:144-151`) defines the max reorg depth. A logic slip here would, at worst, allow/deny a *reorg below a checkpoint* → **chain_split / consensus_dos**, not value creation. Worth a focused cross-walk to the alt-chain handler. |
| `load_checkpoints_from_dns(nettype)` (`checkpoints.cpp:313-367`) | Hashes from the four MoneroPulse domains are trustworthy **only because** `load_txt_records_from_dns` already enforced DNSSEC + a ≥2-responder, `>N/2`-byte-identical-set quorum (`dns_utils.cpp:506-560`). Each record must match `"<height>:<hex-hash>"` or is skipped (`checkpoints.cpp:341-361`). | add new checkpoint heights (which can later force REJECT/rollback) — and only if the operator opted into the merge path (`--enforce-dns-checkpointing`, see boundary below). On transport-gate failure it returns `true` with no additions (in-tree `// why true ?`, `checkpoints.cpp:337`). | This is the only network-attacker-adjacent source. A single spoofed resolver cannot inject a hash without breaking DNSSEC for a majority of the four zones (`dns_utils.cpp:556-560`). Even on success, `add_checkpoint`'s same-hash rule (`checkpoints.cpp:84-87`) prevents overwriting compiled-in heights. Effect ceiling = chain_split / consensus_dos. |

### Explicit scope statement (REJECT-only)

This component cannot make a block *accepted*: `check_block` returns `true` for every height with no
stored checkpoint (`checkpoints.cpp:116-119`), and every consensus call site uses the result only to
set `m_verifivation_failed` / trigger rollback / reorg (`blockchain.cpp:4032-4036`, `1935-1987`,
`4577-4584`). There is no key-image, ring, amount, or emission state in `m_points` /
`m_difficulty_points` (`checkpoints.h:207-208`). Hence `inflation` and `double_spend` are
non-reachable here; the live risk surface is chain-split / liveness from a *bad-but-accepted* hash.

### `--enforce-dns-checkpointing` gate + DNSSEC/quorum boundary

- **Flag default = false** (`cryptonote_core.cpp:143-147`). Two distinct effects of the flag in
  `update_checkpoints` (`blockchain.cpp:4608-4627`):
  1. **Enforced (flag true):** DNS hashes are merged into `m_checkpoints` (SRC-4), and the merged set
     is then run through `check_against_checkpoints(m_checkpoints, true)` (DEC-7) — DNS disagreement
     with a synced local chain can cause a **rollback**.
  2. **Default (flag false):** DNS hashes go into a *separate* `dns_points` set (SRC-5); on conflict
     it only warns (`check_against_checkpoints(dns_points, false)`, DEC-8) — **no rollback** from DNS.
- **Important nuance (gate is narrower than "DNS off"):** the final
  `check_against_checkpoints(m_checkpoints, /*enforce=*/true)` at `blockchain.cpp:4629` runs
  **unconditionally**, so the **compiled-in + JSON** checkpoints are *always* rollback-enforced
  regardless of the DNS flag. The flag gates only whether *DNS-sourced* hashes are among those
  enforced. So "DNS not enforced by default" is true; "checkpoints not enforced by default" is not.
- **DNSSEC/quorum boundary lives in the dependency, not here:** `load_txt_records_from_dns`
  (`common/dns_utils.cpp:478`) clears any responder lacking DNSSEC availability or validity
  (`dns_utils.cpp:506-515`), requires ≥2 valid responders (`dns_utils.cpp:534-538`), and requires a
  `> dns_urls.size()/2` byte-identical record set (`dns_utils.cpp:556-560`) before returning any
  record. Whether a state-level adversary can satisfy that quorum across a majority of the four
  MoneroPulse zones is a property of those zones / the resolver, **outside this component** — flagged
  for the `common`/dns cross-walk.

---

## Discrepancies vs breadth page (`out/components/checkpoints.md`)

All factual citations in the breadth page reproduced correctly against source. Two refinements, not
contradictions:

1. **Breadth page §9 framing of the enforce gate is slightly under-stated.** It says "by default DNS
   checkpoints are NOT enforced … rather than roll back" (lines 204-207, 227-229), which is correct
   for *DNS*. It does not call out that `check_against_checkpoints(m_checkpoints, true)` at
   `blockchain.cpp:4629` is **unconditional**, so compiled-in/JSON checkpoints are *always*
   rollback-enforced even with the flag off. This annex adds that nuance (§2 gate section). Net
   severity is unchanged — the always-enforced set is the *trusted* compiled-in one, so this does not
   raise attacker reachability.
2. **Breadth page §4 line 84** cites the alt-chain reorg at "blockchain.cpp:2140-2145"; the alt
   `check_block` call is at `blockchain.cpp:1982` and the reorg-toward block is around
   `blockchain.cpp:2139-2145` (in-tree `//FIXME` at 2139). Consistent with this annex's rows
   DEC-4/DEC-5; noted only for line-precision.

No live inflation/double-spend candidate observed: every reachable effect of this component is
REJECT / rollback / reorg-toward-a-trusted-hash. No disclosure stop triggered.

---

## Provenance

- Model: Claude Opus 4.8 (1M context). Blind symbol-annex regeneration pass (relabel only; all
  source-grounded content and citations preserved).
- Source read (pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`): `src/checkpoints/checkpoints.h`,
  `src/checkpoints/checkpoints.cpp`; for call sites `src/cryptonote_core/blockchain.cpp` and
  `src/cryptonote_core/cryptonote_core.cpp`; DNS quorum gate `src/common/dns_utils.cpp`.
- For content preservation only: prior annex output `out/deep/checkpoints.symbols.md`, breadth page
  `out/components/checkpoints.md`, and the inputs in `inputs/`.
- Attestation: I did NOT read research artifacts (FINDINGS / audit / ideas / LOG / STATE / BLOCKERS /
  PLAN / TRIAGE / experiments / repro / gpt-5.5-retest / research papers / *.tmp.md). All claims
  derive from source code and in-tree comments at the pin.
