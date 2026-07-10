#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKLOG="$ROOT/second-stage/backlog.jsonl"
RESULTS_DIR="$ROOT/second-stage/results"
MIN_OPEN_EXPERIMENTS="${MIN_OPEN_EXPERIMENTS:-0}"
THIRD_STAGE_CHECKPOINT="$ROOT/second-stage/third-stage-checkpoint.md"

fail() {
  printf 'validate-backlog: %s\n' "$*" >&2
  exit 1
}

[[ -f "$BACKLOG" ]] || fail "missing $BACKLOG"
[[ -d "$RESULTS_DIR" ]] || fail "missing $RESULTS_DIR"

line_count="$(wc -l < "$BACKLOG" | tr -d ' ')"
[[ "$line_count" -gt 0 ]] || fail "backlog is empty"

jq -c . "$BACKLOG" >/dev/null || fail "invalid JSONL"

jq -e '
  def allowed_status: ["open","in_progress","completed","blocked","superseded"];
  def allowed_campaign: ["A","B","C","D","E","F","G","H"];
  def allowed_priority: ["P1","P2","P3"];
  def allowed_work: ["source-review","deterministic-model","bounded-local-build","unit-harness","synthesis"];
  all(
    .;
    (.ID|type=="string" and test("^[A-H][0-9]{3}$")) and
    (.Status as $v | allowed_status | index($v)) and
    (.Campaign as $v | allowed_campaign | index($v)) and
    (.Priority as $v | allowed_priority | index($v)) and
    (.Question|type=="string" and length >= 20) and
    (.Anchors|type=="array" and length >= 1 and all(.[]; type=="string" and length >= 3)) and
    (."Allowed work" as $v | allowed_work | index($v)) and
    (."Stop condition"|type=="string" and length >= 10) and
    (."Time budget"|type=="string" and test("^<= [0-9]+s$")) and
    (."Expected output"|type=="string" and test("^gpt-5\\.5-retest/second-stage/results/[A-H][0-9]{3}\\.md$")) and
    (if .Campaign == "H" then (."Allowed work" == "synthesis" and ."Scheduled after experiments" >= 8) else true end)
  )
' "$BACKLOG" >/dev/null || fail "schema validation failed"

dup_ids="$(jq -r '.ID' "$BACKLOG" | sort | uniq -d)"
[[ -z "$dup_ids" ]] || fail "duplicate IDs: $dup_ids"

dup_outputs="$(jq -r '."Expected output"' "$BACKLOG" | sort | uniq -d)"
[[ -z "$dup_outputs" ]] || fail "duplicate output paths: $dup_outputs"

open_with_existing_output="$(
  jq -r 'select(.Status == "open") | ."Expected output"' "$BACKLOG" |
  while IFS= read -r path; do
    [[ -e "$ROOT/../${path#cc-monero-inflation-bug/}" ]] && printf '%s\n' "$path"
  done || true
)"
[[ -z "$open_with_existing_output" ]] || fail "open items already have result files: $open_with_existing_output"

open_experiments="$(jq -s '[.[] | select(.Status == "open" and .Campaign != "H")] | length' "$BACKLOG")"
if [[ ! -f "$THIRD_STAGE_CHECKPOINT" || "$MIN_OPEN_EXPERIMENTS" -gt 0 ]]; then
  [[ "$open_experiments" -ge "$MIN_OPEN_EXPERIMENTS" ]] || fail "only $open_experiments open experiments, need $MIN_OPEN_EXPERIMENTS"
fi

completed_experiments="$(jq -s '[.[] | select(.Status == "completed" and .Campaign != "H")] | length' "$BACKLOG")"
if [[ ! -f "$THIRD_STAGE_CHECKPOINT" ]]; then
  first_open_row="$(jq -r 'select(.Status == "open") | @base64' "$BACKLOG" | sed -n '1p')"
  [[ -n "$first_open_row" ]] || fail "no open backlog item"
  first_open_campaign="$(printf '%s' "$first_open_row" | base64 -d | jq -r '.Campaign')"
  if [[ "$first_open_campaign" == "H" ]]; then
    first_open_due_after="$(printf '%s' "$first_open_row" | base64 -d | jq -r '."Scheduled after experiments"')"
    [[ "$completed_experiments" -ge "$first_open_due_after" ]] || fail "first open item is early Campaign H scheduled after $first_open_due_after experiments, only $completed_experiments completed"
  else
    if [[ "$completed_experiments" -eq 0 ]]; then
      [[ "$first_open_campaign" == "A" ]] || fail "initial first open item is Campaign $first_open_campaign, expected A or due H"
    else
      [[ "$first_open_campaign" =~ ^[A-G]$ ]] || fail "first open item is Campaign $first_open_campaign, expected experiment or due H"
    fi
  fi
fi

awk '
  BEGIN { exp_since_h = 0; total_exp = 0; ok = 1 }
  {
    cmd = "printf %s " q $0 q " | jq -r .Campaign"
  }
' q="'" "$BACKLOG" >/dev/null 2>&1 || true

if [[ ! -f "$THIRD_STAGE_CHECKPOINT" ]]; then
  jq -r '.Campaign' "$BACKLOG" | awk '
    BEGIN { exp_since_h = 0; total_exp = 0 }
    $1 != "H" {
      exp_since_h++
      total_exp++
      next
    }
    $1 == "H" {
      if (exp_since_h != 8) {
        printf("steward after %d experiments since previous steward, expected 8\n", exp_since_h) > "/dev/stderr"
        exit 1
      }
      exp_since_h = 0
    }
    END {
      if (total_exp < 215) {
        printf("only %d total experimental rows, expected at least 215\n", total_exp) > "/dev/stderr"
        exit 1
      }
    }
  ' || fail "steward cadence invalid"
fi

duplicate_fingerprints="$(
  jq -r '.Question + " " + (.Anchors | join(" "))' "$BACKLOG" |
    tr '[:upper:]' '[:lower:]' |
    sort |
    uniq -d || true
)"
[[ -z "$duplicate_fingerprints" ]] || fail "duplicate question/anchor fingerprints found"

printf 'validate-backlog: ok (%s rows, %s open experiments)\n' "$line_count" "$open_experiments"
