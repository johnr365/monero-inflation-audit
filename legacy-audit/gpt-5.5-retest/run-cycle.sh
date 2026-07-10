#!/usr/bin/env bash
set -euo pipefail

# Paths derive from this script's own location so a fork runs without editing.
# Override RETEST_DIR / ROOT / CODEX_BIN via the environment if your layout differs.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RETEST_DIR="${RETEST_DIR:-$SCRIPT_DIR}"
ROOT="${ROOT:-$(cd "$RETEST_DIR/../.." && pwd)}"
LOG_DIR="$RETEST_DIR/cron-logs"
LOCK_FILE="$RETEST_DIR/.cycle.lock"
PROMPT_FILE="$RETEST_DIR/loop-prompt.txt"
CODEX_BIN="${CODEX_BIN:-$(command -v codex || echo codex)}"
STATE_FILE="$RETEST_DIR/second-stage/runner-state.env"
CURRENT_RUN_FILE="$RETEST_DIR/second-stage/current-run.env"
STATUS_FILE="$RETEST_DIR/second-stage/status.md"
FAILURES_FILE="$RETEST_DIR/second-stage/failures.md"
STOP_FILE="$RETEST_DIR/STOP"
STOP_REASON_FILE="$RETEST_DIR/STOP.reason.md"
VALIDATOR="$RETEST_DIR/second-stage/validate-backlog.sh"
SOURCE_DIR="$RETEST_DIR/source/monero-clean"
REQUIRED_COMMIT="101e607139dd26e1b58006ac1d4b9c86b8c7c418"
ARTIFACT_OVERRIDE="$RETEST_DIR/second-stage/ALLOW_OVER_20GB"
THIRD_STAGE_CHECKPOINT="$RETEST_DIR/second-stage/third-stage-checkpoint.md"

MAX_LAUNCHES=144
MAX_SECONDS=86400
MIN_FREE_KB=$((10 * 1024 * 1024))
MAX_ARTIFACT_BYTES=$((20 * 1024 * 1024 * 1024))

mkdir -p "$LOG_DIR" "$(dirname "$STATE_FILE")"
touch "$FAILURES_FILE"

now_epoch() { date -u +%s; }
now_iso() { date -u +%Y-%m-%dT%H:%M:%SZ; }

first_launch_ts=""
successful_codex_launch_count=0
consecutive_closed_failures=0
third_stage_first_launch_ts=""
third_stage_successful_codex_launch_count=0
run_id=""
log_file=""
prompt_file=""
codex_wrapper_pid=""

selected_item() {
  local completed_experiments due_steward next_experiment
  completed_experiments="$(jq -s '[.[] | select(.Status == "completed" and .Campaign != "H")] | length' "$RETEST_DIR/second-stage/backlog.jsonl" 2>/dev/null || printf '0')"
  due_steward="$(jq -r --argjson completed "$completed_experiments" '
    select(.Status == "open" and .Campaign == "H" and ."Scheduled after experiments" <= $completed)
    | .ID + " " + .Campaign + " " + .Priority + " " + .Question
  ' "$RETEST_DIR/second-stage/backlog.jsonl" 2>/dev/null | head -1)"
  if [[ -n "$due_steward" ]]; then
    printf '%s\n' "$due_steward"
    return 0
  fi
  next_experiment="$(jq -sr '
    map(select(.Status == "open" and .Campaign != "H")) as $rows
    | ($rows | map(select(.Priority == "P1")) | .[0])
      // ($rows | map(select(.Priority == "P2")) | .[0])
      // ($rows | map(select(.Priority == "P3")) | .[0])
      // empty
    | .ID + " " + .Campaign + " " + .Priority + " " + .Question
  ' "$RETEST_DIR/second-stage/backlog.jsonl" 2>/dev/null)"
  printf '%s\n' "$next_experiment"
}

write_run_status() {
  local phase="$1" detail="$2"
  local tmp_env="$CURRENT_RUN_FILE.tmp"
  local tmp_status="$STATUS_FILE.tmp"
  local selected
  selected="$(selected_item)"
  {
    printf 'phase=%q\n' "$phase"
    printf 'detail=%q\n' "$detail"
    printf 'updated_at=%q\n' "$(now_iso)"
    printf 'run_id=%q\n' "$run_id"
    printf 'runner_pid=%q\n' "$$"
    printf 'codex_wrapper_pid=%q\n' "$codex_wrapper_pid"
    printf 'log_file=%q\n' "$log_file"
    printf 'prompt_file=%q\n' "$prompt_file"
    printf 'selected_item=%q\n' "$selected"
  } > "$tmp_env"
  mv "$tmp_env" "$CURRENT_RUN_FILE"
  {
    printf '# GPT-5.5 Cron Status\n\n'
    printf -- '- Phase: %s\n' "$phase"
    printf -- '- Detail: %s\n' "$detail"
    printf -- '- Updated: %s\n' "$(now_iso)"
    printf -- '- Run ID: `%s`\n' "$run_id"
    printf -- '- Runner PID: `%s`\n' "$$"
    printf -- '- Codex wrapper PID: `%s`\n' "${codex_wrapper_pid:-none}"
    printf -- '- Log: `%s`\n' "${log_file:-none}"
    printf -- '- Prompt: `%s`\n' "${prompt_file:-none}"
    printf -- '- Selected item: %s\n' "${selected:-unknown}"
  } > "$tmp_status"
  mv "$tmp_status" "$STATUS_FILE"
}

load_state() {
  if [[ -f "$STATE_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$STATE_FILE"
  fi
  successful_codex_launch_count="${successful_codex_launch_count:-0}"
  consecutive_closed_failures="${consecutive_closed_failures:-0}"
  third_stage_first_launch_ts="${third_stage_first_launch_ts:-}"
  third_stage_successful_codex_launch_count="${third_stage_successful_codex_launch_count:-0}"
}

save_state() {
  local tmp="$STATE_FILE.tmp"
  {
    printf 'first_launch_ts=%q\n' "$first_launch_ts"
    printf 'successful_codex_launch_count=%q\n' "$successful_codex_launch_count"
    printf 'consecutive_closed_failures=%q\n' "$consecutive_closed_failures"
    printf 'third_stage_first_launch_ts=%q\n' "$third_stage_first_launch_ts"
    printf 'third_stage_successful_codex_launch_count=%q\n' "$third_stage_successful_codex_launch_count"
  } > "$tmp"
  mv "$tmp" "$STATE_FILE"
}

append_failure() {
  local kind="$1" detail="$2" log_path="$3"
  {
    printf '\n## %s - %s\n\n' "$(now_iso)" "$kind"
    printf -- '- Detail: %s\n' "$detail"
    printf -- '- Log: `%s`\n' "$log_path"
    printf -- '- Launch count: %s\n' "$successful_codex_launch_count"
    printf -- '- Consecutive closed failures: %s\n' "$consecutive_closed_failures"
  } >> "$FAILURES_FILE"
}

create_stop() {
  local reason="$1" detail="$2" log_path="$3"
  : > "$STOP_FILE"
  {
    printf '# GPT-5.5 Second-Stage STOP\n\n'
    printf -- '- Reason: %s\n' "$reason"
    printf -- '- Detail: %s\n' "$detail"
    printf -- '- Timestamp: %s\n' "$(now_iso)"
    printf -- '- Codex launch count: %s\n' "$successful_codex_launch_count"
    printf -- '- Consecutive closed failures: %s\n' "$consecutive_closed_failures"
    printf -- '- Latest log path: `%s`\n' "$log_path"
    printf '\nNext operator action: read `NEXT.md`, `second-stage/summary.md`, this file, and the latest cron log before removing `STOP` or resuming.\n'
  } > "$STOP_REASON_FILE"
}

reset_failures() {
  consecutive_closed_failures=0
  save_state
}

record_closed_failure() {
  local kind="$1" detail="$2" log_path="$3"
  consecutive_closed_failures=$((consecutive_closed_failures + 1))
  append_failure "$kind" "$detail" "$log_path"
  save_state
  if (( consecutive_closed_failures >= 3 )); then
    create_stop "three consecutive closed failures" "$kind: $detail" "$log_path"
  fi
}

source_preflight() {
  [[ -d "$SOURCE_DIR/.git" ]] || return 1
  [[ "$(git -C "$SOURCE_DIR" rev-parse HEAD)" == "$REQUIRED_COMMIT" ]] || return 1
  [[ -z "$(git -C "$SOURCE_DIR" status --porcelain)" ]] || return 1
}

disk_preflight() {
  local free_kb artifact_bytes
  free_kb="$(df -Pk "$RETEST_DIR" | awk 'NR == 2 {print $4}')"
  [[ "$free_kb" -ge "$MIN_FREE_KB" ]] || {
    printf 'free disk below 10 GB: %s KB\n' "$free_kb"
    return 1
  }
  artifact_bytes="$(du -sb "$RETEST_DIR/artifacts" "$RETEST_DIR/second-stage/results" 2>/dev/null | awk '{sum += $1} END {print sum + 0}')"
  if [[ ! -f "$ARTIFACT_OVERRIDE" && "$artifact_bytes" -gt "$MAX_ARTIFACT_BYTES" ]]; then
    printf 'generated artifacts exceed 20 GB soft budget: %s bytes\n' "$artifact_bytes"
    return 1
  fi
}

cap_preflight() {
  local now elapsed
  if [[ -f "$THIRD_STAGE_CHECKPOINT" ]]; then
    now="$(now_epoch)"
    if [[ -n "$third_stage_first_launch_ts" ]]; then
      elapsed=$((now - third_stage_first_launch_ts))
      if (( elapsed >= MAX_SECONDS )); then
        printf 'third-stage 24-hour checkpoint reached after %s seconds\n' "$elapsed"
        return 1
      fi
    fi
    if (( third_stage_successful_codex_launch_count >= MAX_LAUNCHES )); then
      printf 'third-stage 144 Codex-launch checkpoint reached\n'
      return 1
    fi
    return 0
  fi
  now="$(now_epoch)"
  if [[ -n "$first_launch_ts" ]]; then
    elapsed=$((now - first_launch_ts))
    if (( elapsed >= MAX_SECONDS )); then
      printf '24-hour checkpoint reached after %s seconds\n' "$elapsed"
      return 1
    fi
  fi
  if (( successful_codex_launch_count >= MAX_LAUNCHES )); then
    printf '144 Codex-launch checkpoint reached\n'
    return 1
  fi
}

{
  flock -n 9 || {
    printf '[%s] previous cycle still running; skipping\n' "$(now_iso)"
    exit 0
  }

  run_id="$(date -u +%Y%m%dT%H%M%SZ)"
  log_file="$LOG_DIR/$run_id.log"
  prompt_file="$LOG_DIR/$run_id.prompt"
  write_run_status "preflight" "lock acquired"

  load_state

  if [[ -f "$STOP_FILE" ]]; then
    printf '[%s] STOP exists; exiting before Codex launch\n' "$(now_iso)" | tee -a "$log_file"
    write_run_status "stopped" "STOP exists; exiting before Codex launch"
    reset_failures
    exit 0
  fi

  if ! source_preflight; then
    printf '[%s] source preflight failed\n' "$(now_iso)" | tee -a "$log_file"
    write_run_status "failed" "source preflight failed"
    record_closed_failure "source-preflight" "clean source checkout missing, dirty, or at wrong commit" "$log_file"
    exit 1
  fi

  if ! disk_detail="$(disk_preflight 2>&1)"; then
    printf '[%s] disk preflight failed: %s\n' "$(now_iso)" "$disk_detail" | tee -a "$log_file"
    write_run_status "failed" "disk preflight failed: $disk_detail"
    record_closed_failure "disk-budget" "$disk_detail" "$log_file"
    create_stop "disk budget" "$disk_detail" "$log_file"
    exit 1
  fi

  if ! cap_detail="$(cap_preflight 2>&1)"; then
    printf '[%s] cap preflight stopped run: %s\n' "$(now_iso)" "$cap_detail" | tee -a "$log_file"
    write_run_status "stopped" "cap preflight stopped run: $cap_detail"
    append_failure "cap-reached" "$cap_detail" "$log_file"
    create_stop "operator checkpoint reached" "$cap_detail" "$log_file"
    save_state
    exit 0
  fi

  selected_before_launch="$(selected_item)"
  if [[ -z "$selected_before_launch" ]]; then
    printf '[%s] no executable backlog item; stopping before Codex launch\n' "$(now_iso)" | tee -a "$log_file"
    write_run_status "stopped" "no executable backlog item"
    append_failure "no-executable-work" "no due steward and no open experimental row" "$log_file"
    create_stop "no executable backlog item" "no due steward and no open experimental row" "$log_file"
    save_state
    exit 0
  fi

  if [[ -z "$first_launch_ts" ]]; then
    first_launch_ts="$(now_epoch)"
  fi
  successful_codex_launch_count=$((successful_codex_launch_count + 1))
  if [[ -f "$THIRD_STAGE_CHECKPOINT" ]]; then
    if [[ -z "$third_stage_first_launch_ts" ]]; then
      third_stage_first_launch_ts="$(now_epoch)"
    fi
    third_stage_successful_codex_launch_count=$((third_stage_successful_codex_launch_count + 1))
  fi
  save_state

  sed '1s#^/loop [0-9][0-9]*m ##' "$PROMPT_FILE" > "$prompt_file"

  printf '[%s] starting GPT-5.5 second-stage cycle\n' "$(now_iso)" | tee -a "$log_file"
  set +e
  "$CODEX_BIN" exec \
    --cd "$ROOT" \
    --model gpt-5.5 \
    --sandbox danger-full-access \
    - < "$prompt_file" >> "$log_file" 2>&1 &
  codex_wrapper_pid=$!
  write_run_status "running" "Codex child launched"
  wait "$codex_wrapper_pid"
  codex_status=$?
  codex_wrapper_pid=""
  set -e

  if [[ "$codex_status" -ne 0 ]]; then
    printf '[%s] Codex child failed with status %s\n' "$(now_iso)" "$codex_status" | tee -a "$log_file"
    write_run_status "failed" "Codex child failed with status $codex_status"
    record_closed_failure "child-process" "Codex exited with status $codex_status" "$log_file"
    exit "$codex_status"
  fi

  if ! validator_output="$("$VALIDATOR" 2>&1)"; then
    printf '[%s] post-fire backlog validation failed: %s\n' "$(now_iso)" "$validator_output" | tee -a "$log_file"
    write_run_status "failed" "post-fire backlog validation failed"
    record_closed_failure "post-fire-validation" "$validator_output" "$log_file"
    create_stop "post-fire backlog validation failed" "$validator_output" "$log_file"
    exit 1
  fi

  printf '[%s] %s\n' "$(now_iso)" "$validator_output" | tee -a "$log_file"
  printf '[%s] finished GPT-5.5 second-stage cycle\n' "$(now_iso)" | tee -a "$log_file"
  write_run_status "idle" "last run finished successfully"
  reset_failures
} 9>"$LOCK_FILE"
