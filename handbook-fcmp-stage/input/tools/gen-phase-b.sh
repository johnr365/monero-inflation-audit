#!/usr/bin/env bash
#
# gen-phase-b.sh  — assemble the WITHHELD, semantic Phase-B packet.
#
# This packet is NOT shared during the blind Phase A. It is introduced to a run
# only after that run's Phase-A checkpoint is committed (identity + time recorded
# in the run seal). It carries the beta *reasoning* the blind phase must not see:
#   - coverage-owner-crosswalk.json : COV token -> candidate beta target owner(s),
#       derived mechanically by matching each Phase-A symbol against the nine beta
#       target docs (a candidate list; authoritative ownership is per-run Phase-B
#       judgment, never a silent inheritance of beta framing).
#   - beta-target-material/ : a sealed snapshot of the nine target verdicts +
#       FINAL-STATUS + the delta handbook, so the packet is self-contained + hashed.
#
# Determinism: LC_ALL=C, sorted, full hashes.

set -euo pipefail
export LC_ALL=C TZ=UTC

REPO="${REPO:?set REPO to the audit repo root}"
PHASE_A="${PHASE_A:?set PHASE_A to the phase-a dir}"
OUT="${OUT:?set OUT to the phase-b output dir}"

mkdir -p "$OUT/beta-target-material" "$OUT/beta-target-material/handbook-fcmp-delta"

# 1) Snapshot the beta target material (self-contained, hashable).
for f in T2-balance-binding T-COINBASE-leaf-commitment T-CURVETREE-DB-faithfulness \
         T-DS-keyimage-torsion T-FAST-checkpoint-skip T-HASHTOPOINT-keyimage-generator \
         T-ISOG-isogeny-consts T-OXIDE-SOUND-zk-core T-VERID-cache-soundness \
         FINAL-STATUS BLOCKERS B-OXIDE-SOUND-CORE-resolution HANDOFF README; do
  cp "$REPO/fcmp-audit/$f.md" "$OUT/beta-target-material/$f.md"
done
# delta handbook reasoning (Phase-B provenance context)
cp "$REPO"/handbook-fcmp-delta/*.md "$OUT/beta-target-material/handbook-fcmp-delta/" 2>/dev/null || true

# 2) COV -> candidate owner crosswalk (mechanical candidate match; per-run judgment authoritative).
python3 - "$PHASE_A/symbol-inventory-opaque.json" "$OUT/beta-target-material" "$OUT/coverage-owner-crosswalk.json" <<'PY'
import sys, os, re, json
inv_path, material_dir, out = sys.argv[1:4]
inv = json.load(open(inv_path, encoding='utf-8'))
# nine target family docs -> family id
TARGETS = {
 'T2-balance-binding.md':'T2',
 'T-COINBASE-leaf-commitment.md':'T-COINBASE',
 'T-CURVETREE-DB-faithfulness.md':'T-CURVETREE-DB',
 'T-DS-keyimage-torsion.md':'T-DS',
 'T-FAST-checkpoint-skip.md':'T-FAST',
 'T-HASHTOPOINT-keyimage-generator.md':'T-HASHTOPOINT',
 'T-ISOG-isogeny-consts.md':'T-ISOG',
 'T-OXIDE-SOUND-zk-core.md':'T-OXIDE-SOUND',
 'T-VERID-cache-soundness.md':'T-VERID',
}
# preload token set per target doc
doc_tokens = {}
tok = re.compile(r'[A-Za-z_][A-Za-z0-9_]{2,}')
for fn, fam in TARGETS.items():
    p = os.path.join(material_dir, fn)
    toks = set()
    if os.path.isfile(p):
        for line in open(p, encoding='utf-8', errors='replace'):
            toks.update(tok.findall(line))
    doc_tokens[fam] = toks
rows = []
for s in inv['symbols']:
    name = s['symbol']
    cands = sorted(fam for fam, toks in doc_tokens.items() if name in toks)
    rows.append({"coverage": s['coverage'], "symbol": name, "covered": s['covered'],
                 "candidate_owners": cands,
                 "ownership": "per-run-judgment"})
with open(out, 'w', encoding='utf-8') as f:
    json.dump({"note": "candidate_owners = beta target docs mechanically mentioning the symbol; NOT an authoritative owner. Target ownership is per-run Phase-B judgment.",
               "count": len(rows), "crosswalk": rows}, f, ensure_ascii=False, indent=1)
    f.write("\n")
mapped = sum(1 for r in rows if r['candidate_owners'])
print(f"crosswalk rows: {len(rows)}  with>=1 candidate owner: {mapped}", file=sys.stderr)
PY

echo "phase-b packet written to $OUT" >&2
