#!/usr/bin/env bash
#
# check-links.sh - verify every relative markdown link ](path) in *.md files
# points at an existing file. Skips http(s)/anchor/mailto targets. Fenced code
# blocks and inline code spans are stripped first, so crypto notation like
# `H_n[s_gp](K_ps)` is not mistaken for a link.
#
# Usage:
#   scripts/check-links.sh        # check all git-tracked *.md (from repo root)
#   scripts/check-links.sh DIR    # check all *.md under DIR (self-test / non-git trees)
#
# Exits nonzero iff at least one broken link is found. The per-file scan loop
# reads from process substitution, NOT a `... | while` pipeline: a pipeline
# would run the loop in a subshell and any rc=1 set there would be lost, so a
# broken link could never fail the check (the original CI inline version had
# exactly that bug).

set -uo pipefail

if [ $# -ge 1 ]; then
  [ -d "$1" ] || { echo "no such directory: $1"; exit 2; }
  cd "$1"
  mapfile -t MDS < <(find . -name '*.md' -type f | sed 's#^\./##' | sort)
else
  ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "not inside a git repo; pass a directory to check"; exit 2; }
  cd "$ROOT"
  # The FCMP++ stage factual packets (input/phase-a, input/phase-b) are byte-faithful
  # snapshots whose integrity is pinned by their MANIFEST.json (and recorded verbatim
  # by both sealed run manifests). Their internal relative links mirror the SOURCE
  # tree layout, not this repo's, and must NOT be repointed (that would change the
  # packet hash and falsify the audit provenance). They are therefore out of scope
  # for repo-navigation link checking.
  mapfile -t MDS < <(git ls-files '*.md' | grep -vE '^handbook-fcmp-stage/input/phase-[ab]/')
fi

rc=0
for md in "${MDS[@]}"; do
  dir=$(dirname "$md")
  while IFS= read -r tgt; do
    case "$tgt" in
      http*|\#*|mailto:*|'') continue ;;
    esac
    tgt="${tgt%%#*}"   # strip anchor
    [ -z "$tgt" ] && continue
    case "$tgt" in
      /*) path=".${tgt}" ;;
      *)  path="$dir/$tgt" ;;
    esac
    if [ ! -e "$path" ]; then echo "broken link in $md -> $tgt"; rc=1; fi
  done < <(awk 'BEGIN{f=0} /^```/{f=!f; next} !f' "$md" | sed -E 's/`[^`]*`//g' \
             | grep -oE '\]\(([^)]+)\)' | sed -E 's/^\]\(//; s/\)$//')
done
exit $rc
