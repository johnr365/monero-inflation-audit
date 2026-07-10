#!/usr/bin/env bash
set -euo pipefail

# Paths derive from this script's own location so a fork runs without editing.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RETEST_DIR="${RETEST_DIR:-$SCRIPT_DIR}"
ROOT="${ROOT:-$(cd "$RETEST_DIR/../.." && pwd)}"

printf 'Now: %s\n\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"

printf 'Cron entry:\n'
crontab -l 2>/dev/null | grep 'GPT55_MONERO_RETEST' || printf '  not installed\n'

printf '\nLive processes:\n'
pgrep -af 'run-cycle.sh|codex exec' || printf '  none\n'

printf '\nRunner status file:\n'
if [[ -f "$RETEST_DIR/second-stage/current-run.env" ]]; then
  sed 's/^/  /' "$RETEST_DIR/second-stage/current-run.env"
else
  printf '  none yet\n'
fi

printf '\nSTOP state:\n'
if [[ -f "$RETEST_DIR/STOP" ]]; then
  printf '  STOP exists\n'
  [[ -f "$RETEST_DIR/STOP.reason.md" ]] && sed -n '1,40p' "$RETEST_DIR/STOP.reason.md" | sed 's/^/  /'
else
  printf '  no STOP\n'
fi

printf '\nRunner counters:\n'
if [[ -f "$RETEST_DIR/second-stage/runner-state.env" ]]; then
  sed 's/^/  /' "$RETEST_DIR/second-stage/runner-state.env"
  if ! rg -q '^third_stage_first_launch_ts=' "$RETEST_DIR/second-stage/runner-state.env"; then
    printf '  third_stage_first_launch_ts=%q\n' ""
  fi
  if ! rg -q '^third_stage_successful_codex_launch_count=' "$RETEST_DIR/second-stage/runner-state.env"; then
    printf '  third_stage_successful_codex_launch_count=0\n'
  fi
else
  printf '  none yet\n'
fi

printf '\nQueue counts:\n'
jq -s '{
  open_experiments: map(select(.Status=="open" and .Campaign!="H")) | length,
  open_stewards: map(select(.Status=="open" and .Campaign=="H")) | length,
  completed: map(select(.Status=="completed")) | length,
  blocked: map(select(.Status=="blocked")) | length
}' "$RETEST_DIR/second-stage/backlog.jsonl"

printf '\nCurrent pointer:\n'
rg -n 'Current selected item|Health:' "$RETEST_DIR/NEXT.md" || true

printf '\nNext executable by rule:\n'
completed_experiments="$(jq -s '[.[] | select(.Status=="completed" and .Campaign!="H")] | length' "$RETEST_DIR/second-stage/backlog.jsonl")"
due_steward="$(jq -r --argjson completed "$completed_experiments" 'select(.Status=="open" and .Campaign=="H" and ."Scheduled after experiments" <= $completed) | [.ID,.Campaign,.Priority,.Question] | @tsv' "$RETEST_DIR/second-stage/backlog.jsonl" | head -1)"
if [[ -n "$due_steward" ]]; then
  printf '%s\n' "$due_steward"
else
  next_experiment="$(jq -sr '
    map(select(.Status=="open" and .Campaign!="H")) as $rows
    | ($rows | map(select(.Priority=="P1")) | .[0])
      // ($rows | map(select(.Priority=="P2")) | .[0])
      // ($rows | map(select(.Priority=="P3")) | .[0])
      // empty
    | [.ID,.Campaign,.Priority,.Question] | @tsv
  ' "$RETEST_DIR/second-stage/backlog.jsonl")"
  if [[ -n "$next_experiment" ]]; then
    printf '%s\n' "$next_experiment"
  else
    printf '  none; runner will create STOP before launching Codex\n'
  fi
fi

printf '\nLatest logs:\n'
latest_logs="$(ls -lt "$RETEST_DIR/cron-logs"/*.log 2>/dev/null | head -5 || true)"
if [[ -n "$latest_logs" ]]; then
  printf '%s\n' "$latest_logs"
else
  printf '  none\n'
fi
