#!/usr/bin/env bash
#
# bootstrap.sh - fetch the external source trees this audit was run against.
#
# The audit artifacts in this repo (docs, ledgers, index) ship here, but the
# Monero source they reason about does NOT (it is gitignored - see .gitignore).
# This script clones it at the exact pinned commits so a fork can read the same
# code the audit read.
#
# Two modes:
#   legacy   (default)  The mature, fully-runnable path. Clones monero-project/monero
#                       at the legacy pin into ./monero. This is the environment the
#                       bulk of the audit (legacy-audit/) was run against.
#   fcmp                The heavier, read-the-docs path for the FCMP++ evidence
#                       (fcmp-audit/). Clones the seraphis-migration fork + the
#                       off-tree monero-oxide proof crypto into $STAGING.
#   fcmp-stage          The FCMP++ stage follow-up audit (fcmp-stage-audit/).
#                       Same seraphis-migration fork at the frozen fcmp++-stage tip
#                       ($STAGE_PIN) + the (unchanged) monero-oxide crypto. Additive;
#                       does not disturb the 'fcmp' beta.2.0 pin.
#
# Nothing here touches any live Monero network. Cloning public source is zero-risk
# per DISCLOSURE.md. No build is performed; the audit itself was static source reading.

set -euo pipefail

# Repo root = parent of this script's dir. $STAGING is where the heavier fcmp
# worktrees land; override either via the environment.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="${REPO:-$(cd "$SCRIPT_DIR/.." && pwd)}"
STAGING="${STAGING:-$REPO/../hb-staging}"

# --- pins (recovered from tracked evidence; see fcmp-audit/FINAL-STATUS.md) ---
LEGACY_PIN="101e607139dd26e1b58006ac1d4b9c86b8c7c418"          # v0.18.0.0-1809
FCMP_FORK_PIN="8ed2f782517db08bd6069517b7dcc2959b816e69"       # v0.19.0.0-beta.2.0
FCMP_BASE_PIN="230de379498039b5ca229ab80d4dd04812bb33cd"       # diff BASE (v0.18.0.0-1468)
OXIDE_PIN="0e438aed2cce5c0ab8a935916c1a89bb0077f97f"           # monero-oxide (movable Cargo git rev)
BIGINT_PIN="78352771313f1e9b8e48abe5ce30d50d6bdd291d"          # kayabaNerve/crypto-bigint, branch c-repr
STAGE_PIN="228b9b7f51c3bb2a16c4c38dbaf847e95db01f81"           # fcmp++-stage tip @ 2026-07-10 (frozen TARGET)
STAGE_BASE_PIN="f9fe258d117c3c43f2ad6828218a3cf4e88a0edf"      # merge-base(stage, origin/master); diff BASE for the stage delta

MODE="${1:-legacy}"

entrypoints() {
  cat <<EOF

Per-phase entrypoint map (there is no single root STATE.md):
  Legacy inflation audit .... legacy-audit/STATE.md   (resume capsule; then tail LOG.md + audit/invariant-map.md)
  Codebase component map ..... handbook/README.md + handbook/index.md
  FCMP++ delta ............... handbook-fcmp-delta/README.md + handbook-fcmp-delta/inflation-inspection-plan.md
                               then fcmp-audit/FINAL-STATUS.md
  Blind clean-room re-run .... legacy-audit/gpt-5.5-retest/README.md
  Non-Claude operators ....... PORTING.md   (NOT loop-prompt.txt)
EOF
}

case "$MODE" in
  legacy)
    echo "== legacy bootstrap: monero-project/monero @ $LEGACY_PIN =="
    if [ -d "$REPO/monero/.git" ]; then
      echo "monero/ already present; checking out the pin"
      git -C "$REPO/monero" fetch --depth 1 origin "$LEGACY_PIN" 2>/dev/null || git -C "$REPO/monero" fetch origin
      git -C "$REPO/monero" checkout --detach "$LEGACY_PIN"
    else
      git clone https://github.com/monero-project/monero "$REPO/monero"
      git -C "$REPO/monero" checkout --detach "$LEGACY_PIN"
    fi
    echo "OK: monero/ is at $(git -C "$REPO/monero" rev-parse --short HEAD)"
    entrypoints
    ;;

  fcmp)
    echo "== fcmp bootstrap (read-the-docs repro) into STAGING=$STAGING =="
    mkdir -p "$STAGING"
    # fork (full C++ tree at beta.2.0)
    if [ ! -d "$STAGING/monero-fcmp/.git" ]; then
      git clone https://github.com/seraphis-migration/monero "$STAGING/monero-fcmp"
    fi
    git -C "$STAGING/monero-fcmp" fetch origin
    git -C "$STAGING/monero-fcmp" checkout --detach "$FCMP_FORK_PIN"
    git -C "$STAGING/monero-fcmp" submodule update --init --recursive || true
    # off-tree proof crypto (blobless clone, per fcmp-audit/HANDOFF.md)
    if [ ! -d "$STAGING/monero-oxide/.git" ]; then
      git clone --filter=blob:none https://github.com/monero-oxide/monero-oxide "$STAGING/monero-oxide"
    fi
    git -C "$STAGING/monero-oxide" checkout "$OXIDE_PIN"
    echo "OK: fork @ $(git -C "$STAGING/monero-fcmp" rev-parse --short HEAD), monero-oxide @ $(git -C "$STAGING/monero-oxide" rev-parse --short HEAD)"
    cat <<EOF

Notes:
  - diff BASE (merge-base) for the C++ delta is monero-project/monero @ $FCMP_BASE_PIN.
  - crypto-bigint ($BIGINT_PIN, branch c-repr) is listed for completeness / an actual
    build only. It is NOT required to reproduce the audit: the audit's crypto-bigint review
    was metadata-only (Cargo.lock locked-commit identity + branch-vs-lock check), so the
    audit-evidence repro needs only the fork tree + monero-oxide + the Cargo.lock.
  - This is a read-the-docs repro: the FCMP++ audit was static source reading, not a build.
    Do not treat 'fcmp' mode as one-command buildable.
EOF
    entrypoints
    ;;

  fcmp-stage)
    echo "== fcmp-stage bootstrap (read-the-docs repro) into STAGING=$STAGING =="
    mkdir -p "$STAGING"
    # fork (full C++ tree at the frozen fcmp++-stage tip). fcmp++-stage is rebased
    # frequently, so we cite the frozen commit object, never the branch name.
    if [ ! -d "$STAGING/monero-fcmp-stage/.git" ]; then
      git clone https://github.com/seraphis-migration/monero "$STAGING/monero-fcmp-stage"
    fi
    git -C "$STAGING/monero-fcmp-stage" fetch origin
    git -C "$STAGING/monero-fcmp-stage" checkout --detach "$STAGE_PIN"
    git -C "$STAGING/monero-fcmp-stage" submodule update --init --recursive || true
    # off-tree proof crypto (unchanged vs beta.2.0 - reuse the same clone/pin)
    if [ ! -d "$STAGING/monero-oxide/.git" ]; then
      git clone --filter=blob:none https://github.com/monero-oxide/monero-oxide "$STAGING/monero-oxide"
    fi
    git -C "$STAGING/monero-oxide" checkout "$OXIDE_PIN"
    echo "OK: stage @ $(git -C "$STAGING/monero-fcmp-stage" rev-parse --short HEAD), monero-oxide @ $(git -C "$STAGING/monero-oxide" rev-parse --short HEAD)"
    cat <<EOF

Notes:
  - Frozen TARGET is $STAGE_PIN (fcmp++-stage tip @ 2026-07-10). Verify locally:
    git -C "$STAGING/monero-fcmp-stage" cat-file -t $STAGE_PIN  # -> commit
  - diff BASE (merge-base with origin/master) is $STAGE_BASE_PIN. Recompute to confirm:
    git -C "$STAGING/monero-fcmp-stage" merge-base $STAGE_PIN origin/master
  - The off-tree crypto is byte-identical to beta.2.0: Cargo.lock still pins
    monero-oxide @ $OXIDE_PIN and crypto-bigint @ $BIGINT_PIN, so the soundness core
    carries; only the C++<->Rust integration strands need re-checking at stage.
  - Read-the-docs repro: the stage audit is static source reading, not a build.
    Full design + safety in fcmp-stage-audit/ (and ~/fcmp-stage-audit-plan.md).
EOF
    entrypoints
    ;;

  -h|--help)
    cat <<EOF
Usage:
  scripts/bootstrap.sh            # legacy mode (default): clone monero at the legacy pin
  scripts/bootstrap.sh legacy
  scripts/bootstrap.sh fcmp       # clone the FCMP++ beta.2.0 fork + monero-oxide into \$STAGING
  scripts/bootstrap.sh fcmp-stage # clone the FCMP++ stage fork @ $STAGE_PIN + monero-oxide into \$STAGING
Environment overrides: REPO, STAGING
EOF
    ;;

  *)
    echo "unknown mode: $MODE (use 'legacy', 'fcmp', 'fcmp-stage', or --help)"; exit 2 ;;
esac
