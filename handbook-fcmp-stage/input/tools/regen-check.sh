#!/usr/bin/env bash
#
# regen-check.sh  — reproduce every artifact hash from MANIFEST.json.
#
# Two levels:
#   (A) integrity   — every file currently in each packet matches its MANIFEST sha256.
#   (B) reproducibility — re-running gen-phase-a.sh into a scratch dir reproduces the
#       byte-identical phase-a artifact hashes recorded in phase-a/MANIFEST.json.
#
# Requires the same pinned environment documented in GENERATION.md (git version,
# LC_ALL=C, the read-only source exports). Exits non-zero on any mismatch.

set -euo pipefail
export LC_ALL=C TZ=UTC

HB="${HB:?set HB to the handbook-fcmp-stage dir}"
REPO_MONERO="${REPO_MONERO:?set REPO_MONERO}"
EXPORTS="${EXPORTS:?set EXPORTS}"

fail=0

check_integrity() { # $1 = packet dir
  local dir="$1" name; name="$(basename "$dir")"
  python3 - "$dir" <<'PY' || return 1
import sys, os, json, hashlib
d = sys.argv[1]
man = json.load(open(os.path.join(d, "MANIFEST.json"), encoding="utf-8"))
bad = 0
for a in man["artifacts"]:
    p = os.path.join(d, a["path"])
    if not os.path.isfile(p):
        print("MISSING", a["path"]); bad += 1; continue
    h = hashlib.sha256(open(p, "rb").read()).hexdigest()
    if h != a["sha256"]:
        print("MISMATCH", a["path"]); bad += 1
print(f'{os.path.basename(d)}: {len(man["artifacts"])} artifacts, {bad} bad')
sys.exit(1 if bad else 0)
PY
}

echo "== (A) integrity: files match MANIFEST =="
check_integrity "$HB/input/phase-a" || fail=1
check_integrity "$HB/input/phase-b" || fail=1

echo "== (B) reproducibility: regenerate phase-a into scratch and compare =="
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
OUT="$TMP/phase-a" REPO_MONERO="$REPO_MONERO" EXPORTS="$EXPORTS" \
  bash "$HB/input/tools/gen-phase-a.sh" >/dev/null 2>&1
python3 - "$HB/input/phase-a" "$TMP/phase-a" <<'PY' || fail=1
import sys, os, json, hashlib
man_dir, regen_dir = sys.argv[1:3]
man = json.load(open(os.path.join(man_dir, "MANIFEST.json"), encoding="utf-8"))
bad = 0
for a in man["artifacts"]:
    p = os.path.join(regen_dir, a["path"])
    if not os.path.isfile(p):
        print("REGEN-MISSING", a["path"]); bad += 1; continue
    h = hashlib.sha256(open(p, "rb").read()).hexdigest()
    if h != a["sha256"]:
        print("REGEN-MISMATCH", a["path"]); bad += 1
print(f"phase-a reproducibility: {len(man['artifacts'])} artifacts, {bad} non-reproducible")
sys.exit(1 if bad else 0)
PY

if [ "$fail" -ne 0 ]; then echo "REGEN-CHECK: FAIL"; exit 1; fi
echo "REGEN-CHECK: OK"
