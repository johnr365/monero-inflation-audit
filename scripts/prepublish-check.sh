#!/usr/bin/env bash
#
# prepublish-check.sh - last-gate safety scan before publishing / pushing this
# repository (and for a public fork to re-run before it pushes).
#
# It FAILS (exit 1) on things that are genuinely unsafe to publish, and WARNs
# (exit 0, but prints) on things that just want a human glance. It NEVER edits
# anything.
#
# Two modes (selected by flag, never by sniffing for .git):
#   (default)            Git-aware. Run inside a committed repo. Uses
#                        `git ls-files`, checks the working tree is clean, and
#                        scans the tracked set.
#   --export-tree <dir>  Filesystem-only. Validate an extracted publication tree
#                        BEFORE `git init` (pure find/glob, no git calls).
#
# This script excludes itself from the content scans so its own example patterns
# do not trip the gate.

set -uo pipefail

usage() {
  cat <<'EOF'
Usage:
  scripts/prepublish-check.sh                 # Git-aware (default): run in a committed repo
  scripts/prepublish-check.sh --export-tree DIR   # filesystem-only: validate an extracted tree
  scripts/prepublish-check.sh -h | --help
EOF
}

MODE=git
EXPORT_DIR=""
case "${1:-}" in
  ""              ) MODE=git ;;
  --export-tree   ) MODE=tree; EXPORT_DIR="${2:-}"; [ -n "$EXPORT_DIR" ] || { echo "--export-tree needs a directory"; exit 2; } ;;
  -h|--help       ) usage; exit 0 ;;
  *               ) echo "unknown argument: $1"; usage; exit 2 ;;
esac

FAILS=0
WARNS=0
fail() { printf 'FAIL: %s\n' "$*"; FAILS=$((FAILS + 1)); }
warn() { printf 'WARN: %s\n' "$*"; WARNS=$((WARNS + 1)); }
info() { printf '  %s\n' "$*"; }

SELF_REL="scripts/prepublish-check.sh"

# ---- resolve the base dir + the file list ----------------------------------
if [ "$MODE" = git ]; then
  ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "not inside a git repo; use --export-tree for an uncommitted tree"; exit 2; }
  cd "$ROOT"
  # A dirty tree (or stray untracked files) means the gate can't trust what it sees.
  if [ -n "$(git status --porcelain)" ]; then
    fail "working tree is dirty or has untracked files (commit or clean before the gate)"
    git status --short | sed 's/^/    /'
  fi
  mapfile -t FILES < <(git ls-files)
else
  [ -d "$EXPORT_DIR" ] || { echo "no such directory: $EXPORT_DIR"; exit 2; }
  ROOT="$EXPORT_DIR"
  cd "$ROOT"
  mapfile -t FILES < <(find . -type f -not -path './.git/*' | sed 's#^\./##' | sort)
fi

echo "== prepublish-check ($MODE mode) over ${#FILES[@]} files in $ROOT =="

# ---- denylist: files that must never appear in the publication tree ---------
# Pattern-based; enforced here for both modes.
for f in "${FILES[@]}"; do
  case "$f" in
    monero/*)                 fail "tracked upstream source present: $f" ;;
    hb-staging/*)             fail "staging tree present: $f" ;;
    .claude/*)                fail "Claude session state present: $f" ;;
    fcmp-insider-audit/*)     fail "excluded insider scaffold present: $f" ;;
    INSIDER-AUDIT-PLAN.md)    fail "excluded insider plan present: $f" ;;
    PUBLISH-PLAN.md)          fail "working publish-plan present (must not ship): $f" ;;
    *.html)                   fail "rendered HTML present (regenerate from source instead): $f" ;;
    *.pdf)                    fail "binary PDF present (should be a gitignored local cache): $f" ;;
    *.code-workspace)         fail "editor workspace file present (leaks local layout): $f" ;;
  esac
done

# ---- operator-identifying absolute paths ------------------------------------
# Catches /home/<user> and /Users/<user>. Parameterized paths ($HOME, $REPO,
# $STAGING) and angle-bracket placeholders (/home/<name>) do NOT match, because
# the char after the slash-dir must be an actual name character.
HOMEPATH_RE='(/home/|/Users/)[A-Za-z][A-Za-z0-9._-]+'
for f in "${FILES[@]}"; do
  [ "$f" = "$SELF_REL" ] && continue
  if hits="$(grep -nIE "$HOMEPATH_RE" -- "$f" 2>/dev/null)"; then
    while IFS= read -r line; do
      [ -n "$line" ] && fail "operator home path in $f: ${line}"
    done <<< "$hits"
  fi
done

# ---- secret scan ------------------------------------------------------------
if command -v gitleaks >/dev/null 2>&1; then
  echo "-- secret scan: gitleaks --"
  if ! gitleaks detect --no-git --source "$ROOT" --redact >/dev/null 2>&1; then
    fail "gitleaks reported potential secrets (run: gitleaks detect --no-git --source . --verbose)"
  fi
else
  echo "-- secret scan: regex fallback (gitleaks not found) --"
  # High-confidence patterns; bracket-classes keep these literals from matching themselves.
  SECRET_RES=(
    '-----BEGIN [A-Z ]*PRIVATE KEY-----'
    'AKIA[0-9A-Z]{16}'
    'xox[baprs]-[A-Za-z0-9-]{10,}'
    'gh[pousr]_[A-Za-z0-9]{20,}'
    '[Aa]uthorization:[[:space:]]*[Bb]earer[[:space:]]+[A-Za-z0-9._-]{12,}'
    '(api[_-]?key|secret|token)[[:space:]]*[:=][[:space:]]*['"'"'"]?[A-Za-z0-9+/_-]{20,}'
  )
  for f in "${FILES[@]}"; do
    [ "$f" = "$SELF_REL" ] && continue
    for re in "${SECRET_RES[@]}"; do
      if grep -nIEq "$re" -- "$f" 2>/dev/null; then
        fail "possible secret in $f (pattern: ${re%% *}...)"
      fi
    done
  done
fi

# ---- expanded privacy scan (WARN only) — emails / editor dirs ---------------
EMAIL_RE='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
for f in "${FILES[@]}"; do
  [ "$f" = "$SELF_REL" ] && continue
  case "$f" in *.md|*.txt|*.cff|*.json|*.toml|*.yml|*.yaml|*.sh) ;; *) continue ;; esac
  if hits="$(grep -nIoE "$EMAIL_RE" -- "$f" 2>/dev/null | grep -viE 'noreply|@users\.noreply|example\.(com|org)|monero-project')"; then
    while IFS= read -r line; do
      [ -n "$line" ] && warn "email-like string in $f: $line (confirm it is intentional, e.g. a maintainer contact)"
    done <<< "$hits"
  fi
done
for f in "${FILES[@]}"; do
  case "$f" in .vscode/*|.idea/*) warn "editor config present: $f" ;; esac
done

# ---- new / unreviewed local-eval artifacts (WARN) ---------------------------
# Anything under */experiments|fixtures|repro/ that is not a .gitkeep or README
# wants a second look (per DISCLOSURE.md - these dirs hold exploit-adjacent work),
# UNLESS it is enumerated in scripts/approved-artifacts.txt: the reviewed,
# sanitized carve-out set deliberately shipped with the audit. Approved files
# pass silently; anything new still warns; manifest entries missing from the
# tree warn too (a stale manifest is as misleading as an unreviewed artifact).
MANIFEST="scripts/approved-artifacts.txt"
declare -A APPROVED=()
if [ -f "$MANIFEST" ]; then
  while IFS= read -r mline; do
    case "$mline" in ''|'#'*) continue ;; esac
    APPROVED["$mline"]=unseen
  done < "$MANIFEST"
fi
approved_count=0
for f in "${FILES[@]}"; do
  case "$f" in
    */experiments/*|*/fixtures/*|*/repro/*|experiments/*|fixtures/*|repro/*)
      base="${f##*/}"
      case "$base" in .gitkeep|README.md) continue ;; esac
      if [ -n "${APPROVED[$f]:-}" ]; then
        APPROVED["$f"]=seen
        approved_count=$((approved_count + 1))
      else
        warn "local-eval artifact under a quarantine dir, NOT in $MANIFEST (review before publishing): $f"
      fi
      ;;
  esac
done
if [ "$approved_count" -gt 0 ]; then
  info "$approved_count local-eval artifact(s) matched the reviewed carve-out manifest ($MANIFEST)"
fi
for a in "${!APPROVED[@]}"; do
  [ "${APPROVED[$a]}" = seen ] || warn "$MANIFEST lists a file not in the publication tree: $a"
done

# ---- summary ----------------------------------------------------------------
echo
echo "-- tracked/publication file list --"
printf '%s\n' "${FILES[@]}" | sort
echo
echo "== $FAILS fail(s), $WARNS warn(s) =="
if [ "$FAILS" -gt 0 ]; then
  echo "PREPUBLISH GATE: BLOCKED"
  exit 1
fi
echo "PREPUBLISH GATE: OK (warnings are advisory)"
exit 0
