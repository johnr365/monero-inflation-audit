#!/usr/bin/env bash
#
# gen-phase-a.sh   — deterministically generate the OPAQUE, shared Phase-A packet.
#
# Emits into $OUT (default: handbook-fcmp-stage/input/phase-a) only mechanical,
# reproducible FACTS. It reads git history + the read-only source exports; it reads
# NO beta reasoning (verdicts / hypotheses / kill-criteria / target names). The one
# beta-derived value — the per-symbol coverage bit — is the purely mechanical proxy
# "symbol present in the beta source export" (covered=true) vs "absent / new at
# stage" (covered=false). That is NOT the semantic target-ownership map; authoritative
# COV -> target ownership is resolved as per-run judgment in Phase B against the beta
# target material. No target slug/hypothesis/verdict string is ever written here.
#
# Determinism: LC_ALL=C, sorted byte-wise, full (non-abbreviated) hashes, fixed field
# formats. Re-running reproduces byte-identical artifacts (verified by regen-check.sh).

set -euo pipefail
export LC_ALL=C TZ=UTC

REPO_MONERO="${REPO_MONERO:?set REPO_MONERO to the monero git dir}"
EXPORTS="${EXPORTS:?set EXPORTS to the read-only source-export root}"
OUT="${OUT:?set OUT to the phase-a output dir}"

STAGE=228b9b7f51c3bb2a16c4c38dbaf847e95db01f81
STAGE_BASE=f9fe258d117c3c43f2ad6828218a3cf4e88a0edf
BETA=8ed2f782517db08bd6069517b7dcc2959b816e69
BETA_BASE=230de379498039b5ca229ab80d4dd04812bb33cd
OXIDE=0e438aed2cce5c0ab8a935916c1a89bb0077f97f
BIGINT=78352771313f1e9b8e48abe5ce30d50d6bdd291d

g() { git -C "$REPO_MONERO" "$@"; }
mkdir -p "$OUT"

# 1) pins.json — pins + observed branch position (all already shared facts).
OBS_REF="$(g rev-parse --symbolic-full-name fcmp/fcmp++-stage 2>/dev/null || echo 'fcmp/fcmp++-stage')"
OBS_POS="$(g rev-parse fcmp/fcmp++-stage 2>/dev/null || echo "$STAGE")"
cat > "$OUT/pins.json" <<JSON
{
  "target_pin": "$STAGE",
  "stage_base": "$STAGE_BASE",
  "beta_pin": "$BETA",
  "beta_base": "$BETA_BASE",
  "monero_oxide": "$OXIDE",
  "crypto_bigint": "$BIGINT",
  "observed_branch": "$OBS_REF",
  "observed_branch_position": "$OBS_POS",
  "comparison_a": "$STAGE_BASE..$STAGE",
  "comparison_b": "$BETA_BASE..$BETA  vs  $STAGE_BASE..$STAGE"
}
JSON

# 2-4) Comparison-A (the whole stage feature surface over its base).
g diff --no-color --name-status "$STAGE_BASE..$STAGE" | LC_ALL=C sort > "$OUT/comparison-a.name-status.txt"
g diff --no-color --name-only "$STAGE_BASE..$STAGE" | LC_ALL=C sort > "$OUT/comparison-a.files.txt"
g diff --no-color --stat=200,200 "$STAGE_BASE..$STAGE" > "$OUT/comparison-a.stat.txt"

# 5) Comparison-B first-pass correspondence (range-diff of the two base-relative series).
g range-diff --no-color "$BETA_BASE..$BETA" "$STAGE_BASE..$STAGE" > "$OUT/range-diff.txt"

# 6-7) Commit lists with metadata (hash, author, author-date ISO, subject).
g log --no-color --format='%H%x09%an%x09%aI%x09%s' "$BETA_BASE..$BETA"   > "$OUT/beta-commits.tsv"
g log --no-color --format='%H%x09%an%x09%aI%x09%s' "$STAGE_BASE..$STAGE" > "$OUT/stage-commits.tsv"

# 8) Patch-ids (stable) per commit, where mechanically computable.
patchids() { # $1=range  $2=outfile
  : > "$2"
  for c in $(g rev-list --reverse "$1"); do
    pid="$(g show --no-color "$c" | git -C "$REPO_MONERO" patch-id --stable | cut -d' ' -f1)"
    printf '%s\t%s\n' "$c" "${pid:-NONE}" >> "$2"
  done
}
patchids "$BETA_BASE..$BETA"   "$OUT/patch-ids.beta.tsv"
patchids "$STAGE_BASE..$STAGE" "$OUT/patch-ids.stage.tsv"

# 9) Opaque symbol inventory. Mechanically extract candidate C/C++/Rust definitions
#    from CHANGED source files (a lead, not proof — misses macros/templates/callbacks/
#    FFI edges; each run manually validates load-bearing paths). coverage bit =
#    symbol name present anywhere in the beta source export (mechanical proxy).
STAGE_SRC="$EXPORTS/stage"
BETA_SRC="$EXPORTS/beta"
SYMS="$OUT/.stage-syms.tmp"
COVERED="$OUT/.covered-syms.tmp"

# 9a) Extract candidate definitions from CHANGED source files (linear-time patterns,
#     line-length guarded to avoid pathological backtracking). Sorted for stable tokens.
python3 - "$OUT/comparison-a.files.txt" "$STAGE_SRC" "$SYMS" <<'PY'
import sys, os, re
files_list, stage_src, out = sys.argv[1:4]
SRC_EXT = ('.c','.cc','.cpp','.cxx','.h','.hpp','.hh','.rs')
re_item = re.compile(r'^\s*(?:pub(?:\([^)]*\))?\s+)?(?:struct|enum|union|trait|class|namespace|impl|fn)\s+([A-Za-z_][A-Za-z0-9_]*)')
re_func = re.compile(r'([A-Za-z_][A-Za-z0-9_]{2,})\s*\(')
STOP = {'if','for','while','switch','return','sizeof','do','else','defined','static_assert','assert','catch'}
changed = [l.strip() for l in open(files_list, encoding='utf-8', errors='replace') if l.strip()]
syms = set()
for rel in changed:
    if not rel.endswith(SRC_EXT): continue
    p = os.path.join(stage_src, rel)
    if not os.path.isfile(p): continue          # deleted at stage
    for line in open(p, encoding='utf-8', errors='replace'):
        if len(line) > 400: continue            # guard against pathological lines
        m = re_item.match(line)
        if m: syms.add(m.group(1)); continue
        if line[:1].isalpha() or line[:1] == '_':  # def-looking (column-0 identifier/type)
            for nm in re_func.findall(line):
                if nm not in STOP: syms.add(nm)
syms = sorted(s for s in syms if len(s) >= 3)
open(out, 'w', encoding='utf-8').write("\n".join(syms) + ("\n" if syms else ""))
PY

# 9b) Coverage bit = symbol present (as a whole word) in the beta source export.
#     One grep pass over beta (fixed-string, whole-word); mechanical proxy only.
if [ -s "$SYMS" ]; then
  grep -rhwoF -f "$SYMS" "$BETA_SRC" 2>/dev/null | LC_ALL=C sort -u > "$COVERED"
else
  : > "$COVERED"
fi

# 9c) Emit the opaque inventory: COV token by sorted-symbol order + covered bit.
python3 - "$SYMS" "$COVERED" "$OUT/symbol-inventory-opaque.json" <<'PY'
import sys, json
syms_path, covered_path, out = sys.argv[1:4]
names = [l.rstrip("\n") for l in open(syms_path, encoding='utf-8') if l.strip()]
covered = set(l.rstrip("\n") for l in open(covered_path, encoding='utf-8') if l.strip())
inv = [{"symbol": n, "coverage": f"COV-{i:04d}", "covered": (n in covered)}
       for i, n in enumerate(names, 1)]
with open(out, 'w', encoding='utf-8') as f:
    json.dump({"note": "mechanical lead, incomplete (misses macros/templates/callbacks/FFI); "
                       "covered = symbol present as a whole word in the beta source export "
                       "(proxy for prior presence, NOT semantic target ownership)",
               "count": len(inv), "symbols": inv}, f, ensure_ascii=False, indent=1)
    f.write("\n")
print(f"symbols: {len(inv)}  covered:{sum(1 for s in inv if s['covered'])}  "
      f"new:{sum(1 for s in inv if not s['covered'])}", file=sys.stderr)
PY
rm -f "$SYMS" "$COVERED"

echo "phase-a artifacts written to $OUT" >&2
