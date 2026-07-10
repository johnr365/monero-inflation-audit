#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="$ROOT/second-stage/backlog.jsonl"
TMP="$OUT.tmp"

mkdir -p "$ROOT/second-stage/results"
: > "$TMP"

json_item() {
  jq -nc \
    --arg id "$1" \
    --arg status "open" \
    --arg campaign "$2" \
    --arg priority "$3" \
    --arg question "$4" \
    --argjson anchors "$5" \
    --arg work "$6" \
    --arg stop "$7" \
    --arg budget "$8" \
    --arg output "gpt-5.5-retest/second-stage/results/$1.md" \
    --argjson scheduled "${9:-null}" \
    '{
      ID: $id,
      Status: $status,
      Campaign: $campaign,
      Priority: $priority,
      Question: $question,
      Anchors: $anchors,
      "Allowed work": $work,
      "Stop condition": $stop,
      "Time budget": $budget,
      "Expected output": $output
    } + (if $scheduled == null then {} else {"Scheduled after experiments": $scheduled} end)'
}

add_experiment() {
  local id="$1" campaign="$2" priority="$3" question="$4" anchors="$5" work="$6" stop="$7" budget="${8:-<= 450s}"
  json_item "$id" "$campaign" "$priority" "$question" "$anchors" "$work" "$stop" "$budget" >> "$TMP"
}

add_steward() {
  local id
  id="$(printf 'H%03d' "$steward_count")"
  json_item "$id" "H" "P1" \
    "Queue steward after $exp_count experimental completions: summarize results, deduplicate, promote follow-ups, and refill bounded work if needed." \
    '["gpt-5.5-retest/second-stage/backlog.jsonl","gpt-5.5-retest/second-stage/summary.md","gpt-5.5-retest/second-stage/results/"]' \
    "synthesis" \
    "Stop after backlog validation passes, summary is updated, and NEXT.md points at the next item." \
    "<= 450s" \
    "$exp_count" >> "$TMP"
  steward_count=$((steward_count + 1))
}

exp_count=0
steward_count=1

add() {
  add_experiment "$@"
  exp_count=$((exp_count + 1))
  if (( exp_count % 8 == 0 )); then
    add_steward
  fi
}

for i in $(seq 1 30); do
  id="$(printf 'A%03d' "$i")"
  case $(((i - 1) % 6)) in
    0) q="Can fee accumulation and miner reward validation diverge when transaction fee terms hit carry, zero, and max-money boundaries in the same block model?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_basic/cryptonote_format_utils.cpp","gpt-5.5-retest/blind/hypotheses.md#H6","gpt-5.5-retest/replay/a-entry-retests/R1-block-money-arithmetic.md"]'; w="deterministic-model" ;;
    1) q="Can a miner transaction reward check accept a block where emitted reward plus fees is modeled differently from cumulative block weight accounting?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_basic/miner.cpp","src/cryptonote_config.h","gpt-5.5-retest/blind/hypotheses.md#H6"]'; w="source-review" ;;
    2) q="Can relative-output offset conversion overflow or wrap before absolute ring-member lookup reaches the duplicate-member rejection path?"; a='["src/cryptonote_basic/cryptonote_format_utils.cpp","src/ringct/rctSigs.cpp","gpt-5.5-retest/blind/hypotheses.md#H8","gpt-5.5-retest/replay/a-entry-retests/R2-relative-offset-overflow-ring-resolution.md"]'; w="deterministic-model" ;;
    3) q="Can duplicate ring-member canonicality checks disagree between parsed transaction form, cached verification data, and resolved absolute offsets?"; a='["src/cryptonote_core/tx_pool.cpp","src/cryptonote_core/blockchain.cpp","src/cryptonote_basic/cryptonote_format_utils.cpp","gpt-5.5-retest/blind/hypotheses.md#H8"]'; w="source-review" ;;
    4) q="Can a fail-closed arithmetic boundary in H6 become reachable through a cross-block emission or penalty calculation path not covered by the replay batch?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_basic/cryptonote_basic_impl.cpp","gpt-5.5-retest/replay/a-entry-retests/R1-block-money-arithmetic.md"]'; w="deterministic-model" ;;
    *) q="Can H8 offset stress combined with pruned transaction handling produce a different resolved input set before block-level validation rejects it?"; a='["src/cryptonote_basic/cryptonote_format_utils.cpp","src/cryptonote_core/blockchain.cpp","src/ringct/rctTypes.cpp","gpt-5.5-retest/replay/a-entry-retests/R4-pruned-and-base-transaction-boundary.md"]'; w="source-review" ;;
  esac
  add "$id" "A" "P1" "$q Case A$i." "$a" "$w" "Stop after the boundary matrix is either killed, refined into one follow-up, or escalated as candidate-bug."
done

for i in $(seq 1 40); do
  id="$(printf 'B%03d' "$i")"
  case $(((i - 1) % 8)) in
    0) q="Can transaction blob parsing accept trailing, missing, or ambiguous bytes that hash or validate differently after canonical reserialization?"; a='["src/cryptonote_basic/cryptonote_format_utils.cpp","src/serialization/binary_archive.h","src/serialization/binary_utils.h"]'; w="source-review" ;;
    1) q="Can pruned, unpruned, prefix, and base transaction hash boundaries disagree for a spend whose consensus checks bind to a different representation?"; a='["src/cryptonote_basic/cryptonote_format_utils.cpp","src/ringct/rctTypes.cpp","gpt-5.5-retest/replay/a-entry-retests/R4-pruned-and-base-transaction-boundary.md"]'; w="source-review" ;;
    2) q="Can RCT proof container shape checks differ between parser admission and semantic verification for bulletproof or bulletproof-plus transactions?"; a='["src/ringct/rctSigs.cpp","src/ringct/bulletproofs_plus.cc","src/ringct/bulletproofs.cc"]'; w="source-review" ;;
    3) q="Can varint, vector length, or offset decoding admit a syntactically valid object whose semantic count checks use a different domain?"; a='["src/serialization/binary_archive.h","src/cryptonote_basic/cryptonote_format_utils.cpp","src/ringct/rctTypes.cpp"]'; w="deterministic-model" ;;
    4) q="Can tx extra parsing or reconstruction affect a consensus-bound hash, miner transaction output, or unlock field differently across validation entry points?"; a='["src/cryptonote_basic/tx_extra.h","src/cryptonote_basic/cryptonote_format_utils.cpp","src/cryptonote_core/blockchain.cpp"]'; w="source-review" ;;
    5) q="Can base transaction fields deserialize to values that are accepted in one transaction form and rejected only after non-consensus cache population?"; a='["src/cryptonote_basic/cryptonote_basic.h","src/cryptonote_basic/cryptonote_format_utils.cpp","src/cryptonote_core/tx_pool.cpp"]'; w="source-review" ;;
    6) q="Can canonical serialization of key images, commitments, or output targets differ from the parsed data used for duplicate or amount checks?"; a='["src/cryptonote_basic/cryptonote_basic.h","src/ringct/rctTypes.h","src/serialization/crypto.h"]'; w="source-review" ;;
    *) q="Can object reconstruction from RPC, block import, or utility parsing bypass a canonicality check used by normal block validation?"; a='["src/rpc/core_rpc_server.cpp","src/blockchain_utilities/blockchain_import.cpp","src/cryptonote_core/blockchain.cpp"]'; w="source-review" ;;
  esac
  add "$id" "B" "P1" "$q Case B$i." "$a" "$w" "Stop after identifying the exact parser-to-consensus invariant and killing or refining one mismatch hypothesis."
done

for i in $(seq 1 30); do
  id="$(printf 'C%03d' "$i")"
  case $(((i - 1) % 6)) in
    0) q="Can LMDB batch rollback leave key image, output, or block metadata state inconsistent after a validation failure path?"; a='["src/blockchain_db/lmdb/db_lmdb.cpp","src/blockchain_db/blockchain_db.h","gpt-5.5-retest/replay/a-entry-retests/R3-db-duplicate-key-image-atomicity.md"]'; w="source-review" ;;
    1) q="Can duplicate key-image insertion order differ between block validation, database commit, and detach rollback paths?"; a='["src/cryptonote_core/blockchain.cpp","src/blockchain_db/lmdb/db_lmdb.cpp","gpt-5.5-retest/blind/hypotheses.md#H5"]'; w="source-review" ;;
    2) q="Can output insertion and readback use incompatible amount, type, or commitment metadata after a partial write or reorg?"; a='["src/blockchain_db/lmdb/db_lmdb.cpp","src/blockchain_db/blockchain_db.cpp","gpt-5.5-retest/replay/a-entry-retests/R5-stored-output-type-and-commitment-pairing.md"]'; w="source-review" ;;
    3) q="Can detach or pop-block logic restore spent-key state but leave cached verification or output lookup state from the removed block?"; a='["src/cryptonote_core/blockchain.cpp","src/blockchain_db/lmdb/db_lmdb.cpp","src/cryptonote_core/tx_pool.cpp"]'; w="source-review" ;;
    4) q="Can database migration or version checks route legacy stored outputs through a current validation assumption that changes spend validity?"; a='["src/blockchain_db/lmdb/db_lmdb.cpp","src/blockchain_db/blockchain_db.h","src/cryptonote_basic/hardfork.cpp"]'; w="source-review" ;;
    *) q="Can exception handling around block addition commit a subset of consensus state that later permits replayed spend acceptance?"; a='["src/cryptonote_core/blockchain.cpp","src/blockchain_db/locked_txn.h","src/blockchain_db/lmdb/db_lmdb.cpp"]'; w="source-review" ;;
  esac
  add "$id" "C" "P2" "$q Case C$i." "$a" "$w" "Stop after mapping the commit/rollback invariant and recording killed, refined, or needs-follow-up."
done

for i in $(seq 1 30); do
  id="$(printf 'D%03d' "$i")"
  case $(((i - 1) % 6)) in
    0) q="Can mempool admission and block admission disagree on a transaction whose cached verification state was populated under different context flags?"; a='["src/cryptonote_core/tx_pool.cpp","src/cryptonote_core/blockchain.cpp","gpt-5.5-retest/replay/a-entry-retests/R6-cache-binding-and-block-inclusion.md"]'; w="source-review" ;;
    1) q="Can non-input-consensus cache data be reused across hard-fork, block, or reorg context to skip a required semantic check?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_core/tx_pool.cpp","src/cryptonote_basic/hardfork.cpp"]'; w="source-review" ;;
    2) q="Can input verification IDs fail to bind all fields needed to distinguish valid and invalid ring-member or key-image states?"; a='["src/cryptonote_core/blockchain.cpp","src/ringct/rctSigs.cpp","src/cryptonote_basic/cryptonote_format_utils.cpp"]'; w="source-review" ;;
    3) q="Can kept-by-block handling admit a pool transaction into a block with weaker checks than normal pool acceptance?"; a='["src/cryptonote_core/tx_pool.cpp","src/cryptonote_core/blockchain.cpp","src/cryptonote_protocol/cryptonote_protocol_handler.inl"]'; w="source-review" ;;
    4) q="Can block supplement completion or missing transaction recovery construct validation inputs that differ from direct block parsing?"; a='["src/cryptonote_protocol/cryptonote_protocol_handler.inl","src/cryptonote_protocol/block_queue.cpp","src/cryptonote_core/blockchain.cpp"]'; w="source-review" ;;
    *) q="Can cache invalidation after detach, failed block, or alternative-chain switch leave consensus-critical state trusted for the wrong block?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_core/tx_pool.cpp","src/blockchain_db/lmdb/db_lmdb.cpp"]'; w="source-review" ;;
  esac
  add "$id" "D" "P2" "$q Case D$i." "$a" "$w" "Stop after tracing cache key, context binding, invalidation, and one concrete fail-closed or follow-up result."
done

for i in $(seq 1 25); do
  id="$(printf 'E%03d' "$i")"
  case $(((i - 1) % 5)) in
    0) q="Can transaction version and RCT type routing disagree across a hard-fork boundary enough to validate an old-form spend under new assumptions?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_basic/hardfork.cpp","src/ringct/rctTypes.h","gpt-5.5-retest/replay/a-entry-retests/R7-version-routing-and-legacy-exceptions.md"]'; w="source-review" ;;
    1) q="Can grandfathered transaction IDs or checkpoints bypass a current consensus check in a way that generalizes to new transactions?"; a='["src/checkpoints/checkpoints.cpp","src/cryptonote_core/blockchain.cpp","gpt-5.5-retest/replay/a-entry-retests/R7-version-routing-and-legacy-exceptions.md"]'; w="source-review" ;;
    2) q="Can miner transaction gates, unlock time, or maturity rules be evaluated against different height or hard-fork contexts?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_basic/miner.cpp","src/cryptonote_basic/cryptonote_format_utils.cpp"]'; w="source-review" ;;
    3) q="Can legacy v1, pre-RCT, RCT, and current HF16 restrictions leave a mixed path where output amount or commitment checks are skipped?"; a='["src/cryptonote_core/blockchain.cpp","src/ringct/rctSigs.cpp","src/cryptonote_basic/hardfork.cpp"]'; w="source-review" ;;
    *) q="Can network upgrade voting or hard-fork lookup cache return a height context that differs between transaction admission and block connection?"; a='["src/cryptonote_basic/hardfork.cpp","src/cryptonote_core/blockchain.cpp","src/hardforks/hardforks.cpp"]'; w="source-review" ;;
  esac
  add "$id" "E" "P2" "$q Case E$i." "$a" "$w" "Stop after producing a version-by-height matrix row and a killed/refined/candidate classification."
done

for i in $(seq 1 30); do
  id="$(printf 'F%03d' "$i")"
  case $(((i - 1) % 6)) in
    0) q="Can verification cache reuse combined with pruned transaction hash boundaries validate one representation while storing or spending another?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_core/tx_pool.cpp","src/cryptonote_basic/cryptonote_format_utils.cpp","gpt-5.5-retest/replay/a-entry-retests/R4-pruned-and-base-transaction-boundary.md"]'; w="source-review" ;;
    1) q="Can offset wrap stress combined with output storage metadata select a different output than the range-proof or commitment check intended?"; a='["src/cryptonote_basic/cryptonote_format_utils.cpp","src/blockchain_db/lmdb/db_lmdb.cpp","src/ringct/rctSigs.cpp"]'; w="deterministic-model" ;;
    2) q="Can fee accounting plus fast-check or cached block verification skip a reward validation edge that source-only H6 killed in isolation?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_basic/miner.cpp","gpt-5.5-retest/blind/hypotheses.md#H6"]'; w="source-review" ;;
    3) q="Can reorg rollback plus verification cache retention create a de-facto double-spend window for key images or output references?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_core/tx_pool.cpp","src/blockchain_db/lmdb/db_lmdb.cpp"]'; w="source-review" ;;
    4) q="Can parser ambiguity plus database persistence store a canonical object whose consensus hash or semantic checks came from noncanonical input?"; a='["src/cryptonote_basic/cryptonote_format_utils.cpp","src/blockchain_db/lmdb/db_lmdb.cpp","src/serialization/binary_archive.h"]'; w="source-review" ;;
    *) q="Can hard-fork routing plus mempool kept-by-block handling produce a validation context not covered by direct replay R1 through R8?"; a='["src/cryptonote_core/tx_pool.cpp","src/cryptonote_core/blockchain.cpp","src/cryptonote_basic/hardfork.cpp","gpt-5.5-retest/replay/replay-queue.md"]'; w="source-review" ;;
  esac
  add "$id" "F" "P2" "$q Case F$i." "$a" "$w" "Stop after one cross-surface interaction is killed, refined into a narrower follow-up, or escalated."
done

for i in $(seq 1 30); do
  id="$(printf 'G%03d' "$i")"
  if (( i == 1 )); then
    q="Can the local environment support a bounded isolated Monero configure step without touching live networks or dirty checkouts?"; a='["gpt-5.5-retest/source/monero-clean","CMakeLists.txt","gpt-5.5-retest/artifacts/experiments/"]'; w="bounded-local-build"; stop="Stop after recording compiler, cmake, dependency, cache directory, and whether configure is feasible as a resumable local task."
  elif (( i == 2 )); then
    q="Can a persistent isolated build directory and compiler cache be created under artifacts without modifying the clean source checkout?"; a='["gpt-5.5-retest/artifacts/experiments/","gpt-5.5-retest/source/monero-clean/CMakeLists.txt"]'; w="bounded-local-build"; stop="Stop after creating or rejecting the build-cache layout and documenting exact paths."
  elif (( i <= 6 )); then
    q="Can a bounded configure or no-build target discovery step identify unit-test or library targets useful for consensus checks?"; a='["gpt-5.5-retest/source/monero-clean/tests","gpt-5.5-retest/source/monero-clean/src","gpt-5.5-retest/artifacts/experiments/"]'; w="bounded-local-build"; stop="Stop after one target-discovery command or source-only fallback is documented."
  else
    case $(((i - 7) % 6)) in
      0) q="Can a tiny deterministic model or unit harness reproduce fee/reward boundary expectations from the source without compiling the full daemon?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_basic/cryptonote_basic_impl.cpp","gpt-5.5-retest/artifacts/experiments/"]'; w="unit-harness"; stop="Stop after one local-only harness or model is written, run, and classified, or blocked-build is recorded." ;;
      1) q="Can a tiny deterministic model or unit harness reproduce relative offset accumulation and duplicate ring-member rejection boundaries?"; a='["src/cryptonote_basic/cryptonote_format_utils.cpp","src/ringct/rctSigs.cpp","gpt-5.5-retest/artifacts/experiments/"]'; w="unit-harness"; stop="Stop after one model or harness run proves fail-closed behavior or identifies a follow-up." ;;
      2) q="Can a parser fixture model exercise canonical blob EOF, varint, or vector-length behavior without constructing a live transaction?"; a='["src/serialization/binary_archive.h","src/cryptonote_basic/cryptonote_format_utils.cpp","gpt-5.5-retest/artifacts/fixtures/"]'; w="unit-harness"; stop="Stop after one bounded parser fixture or documented source-only blocker." ;;
      3) q="Can a DB/reorg state-machine model cover key-image insertion, rollback, and detach ordering from source anchors?"; a='["src/blockchain_db/lmdb/db_lmdb.cpp","src/cryptonote_core/blockchain.cpp","gpt-5.5-retest/artifacts/experiments/"]'; w="deterministic-model"; stop="Stop after one model matrix is produced and linked from the result note." ;;
      4) q="Can a cache-key model show whether verification cache inputs bind height, hard-fork, block, and transaction representation sufficiently?"; a='["src/cryptonote_core/blockchain.cpp","src/cryptonote_core/tx_pool.cpp","gpt-5.5-retest/artifacts/experiments/"]'; w="deterministic-model"; stop="Stop after one cache-key matrix is produced and classified." ;;
      *) q="Can a bounded regression-test sketch be written for a killed or refined second-stage invariant without embedding exploit-capable artifacts?"; a='["gpt-5.5-retest/second-stage/results/","gpt-5.5-retest/artifacts/results/","tests/"]'; w="unit-harness"; stop="Stop after one non-exploit regression sketch or blocked-build note is recorded." ;;
    esac
  fi
  add "$id" "G" "P3" "$q Case G$i." "$a" "$w" "$stop"
done

mv "$TMP" "$OUT"
"$ROOT/second-stage/validate-backlog.sh"
