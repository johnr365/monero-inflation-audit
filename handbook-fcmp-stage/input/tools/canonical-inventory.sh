#!/usr/bin/env bash
#
# canonical-inventory.sh DIR
#
# Emit a deterministic content inventory of a source-export directory to stdout.
# The sha256 of this output is the export's "canonical inventory hash" — the value
# each run verifies inside its (procedural) boundary before Phase A, and the value
# recorded per source-export in RUN-MANIFEST.json / SEAL.json.
#
# Deterministic by construction:
#   - LC_ALL=C sort, byte-wise, over relative paths (raw bytes)
#   - records: normalized mode (executable bit only: exec/noexec — invariant to
#     read-only vs read-write mounting), object type, size, per-file content sha256
#   - symlinks recorded as their link target (NEVER followed outside the export)
#   - excludes: mtime/atime/ctime, ownership, and any .git indirection
#   - LF-terminated lines; one record per path
#
# It intentionally does NOT read git — an export is a plain tree with no .git, so
# the inventory is reproducible from the bytes alone.

set -euo pipefail
export LC_ALL=C

DIR="${1:?usage: canonical-inventory.sh DIR}"
[ -d "$DIR" ] || { echo "not a directory: $DIR" >&2; exit 2; }

# Reject a .git indirection: exports must be plain trees.
if [ -e "$DIR/.git" ]; then
  echo "refusing: $DIR contains a .git (exports must have no git indirection)" >&2
  exit 3
fi

cd "$DIR"

# Enumerate files + symlinks (not directories: empty dirs carry no content and
# git does not track them; this keeps the inventory tied to tracked content).
# -print0 + sort -z for byte-safe path handling incl. unusual characters.
find . \( -type f -o -type l \) -print0 \
  | LC_ALL=C sort -z \
  | while IFS= read -r -d '' path; do
      rel="${path#./}"
      if [ -L "$path" ]; then
        target="$(readlink "$path")"
        printf 'L\t%s\t->\t%s\n' "$rel" "$target"
      else
        # normalized mode: executable bit only (invariant to read-only mounting);
        # size in bytes; sha256.
        if [ -x "$path" ]; then mode="exec"; else mode="noexec"; fi
        size="$(stat -c '%s' "$path")"
        sha="$(sha256sum "$path" | cut -d' ' -f1)"
        printf 'F\t%s\t%s\t%s\t%s\n' "$mode" "$size" "$sha" "$rel"
      fi
    done
