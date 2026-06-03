#!/usr/bin/env bash
# Test harness for pre-tool-check.sh
#
# Usage: bash hooks/scripts/tests/test-pre-tool-check.sh
#
# Self-contained, no framework dependency. Each test case:
#   1. Creates a fresh tempdir as a fake CWD
#   2. Optionally seeds the loop tracker with crafted entries
#   3. Pipes a hook input JSON to pre-tool-check.sh
#   4. Asserts on stdout (pass-through, soft-warn additionalContext, or hard deny permissionDecision)
#
# Exits 0 on all-pass, 1 on any failure, with a summary at the end.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK="${SCRIPT_DIR}/../pre-tool-check.sh"

if [ ! -f "$HOOK" ]; then
  echo "FATAL: hook not found at $HOOK"
  exit 1
fi

PASS=0
FAIL=0
FAILED_TESTS=()

# ---------- helpers ----------

# Build a hook input JSON document.
# Args: tool_name, tool_input_json, cwd, session_id
make_input() {
  local tool="$1"
  local input="$2"
  local cwd="$3"
  local sid="$4"
  jq -nc \
    --arg tool "$tool" \
    --argjson input "$input" \
    --arg cwd "$cwd" \
    --arg sid "$sid" \
    '{tool_name: $tool, tool_input: $input, cwd: $cwd, session_id: $sid}'
}

# Compute the same arg_hash the hook would compute, so we can seed trackers
# with entries that match a "future" call.
arg_hash() {
  local input="$1"
  printf '%s' "$input" | jq -cS . 2>/dev/null | shasum -a 1 | cut -c1-12
}

# Seed a tracker file with N entries of (tool, arg_hash).
seed_tracker() {
  local tracker="$1"
  local tool="$2"
  local hash="$3"
  local count="$4"
  mkdir -p "$(dirname "$tracker")"
  : > "$tracker"
  local i=0
  while [ "$i" -lt "$count" ]; do
    printf '{"ts":"2026-04-09T00:00:%02dZ","tool":"%s","arg_hash":"%s"}\n' \
      "$i" "$tool" "$hash" >> "$tracker"
    i=$((i + 1))
  done
}

# Append one entry to a tracker.
append_tracker() {
  local tracker="$1"
  local tool="$2"
  local hash="$3"
  local idx="$4"
  printf '{"ts":"2026-04-09T00:00:%02dZ","tool":"%s","arg_hash":"%s"}\n' \
    "$idx" "$tool" "$hash" >> "$tracker"
}

# Run a test. The hook gets a clean tempdir as cwd; the seeded tracker (if any)
# is placed at <tempdir>/.claude/memory/logs/.loop-tracker-<sid>.jsonl
# Args: name, expected (one of: passthrough, warn, deny), input_json, [seeder_fn]
# The seeder_fn (optional) receives the tracker path as its only argument.
run_test() {
  local name="$1"
  local expected="$2"
  local input_json="$3"
  local seeder="${4:-}"

  local tmp
  tmp=$(mktemp -d)
  trap "rm -rf '$tmp'" RETURN

  local sid="test-session"
  local tracker="${tmp}/.claude/memory/logs/.loop-tracker-${sid}.jsonl"

  if [ -n "$seeder" ]; then
    "$seeder" "$tracker"
  fi

  # Rebuild the input with the tempdir as cwd
  local rebuilt
  rebuilt=$(echo "$input_json" | jq --arg cwd "$tmp" --arg sid "$sid" '. + {cwd: $cwd, session_id: $sid}')

  local out
  out=$(printf '%s' "$rebuilt" | bash "$HOOK" 2>/dev/null || true)

  local actual
  if echo "$out" | jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null 2>&1; then
    actual="deny"
  elif echo "$out" | jq -e '.additionalContext' >/dev/null 2>&1; then
    actual="warn"
  elif [ "$out" = "{}" ] || [ -z "$out" ]; then
    actual="passthrough"
  else
    actual="unknown:$out"
  fi

  if [ "$actual" = "$expected" ]; then
    PASS=$((PASS + 1))
    printf "  PASS  %s\n" "$name"
  else
    FAIL=$((FAIL + 1))
    FAILED_TESTS+=("$name (expected: $expected, got: $actual)")
    printf "  FAIL  %s (expected: %s, got: %s)\n" "$name" "$expected" "$actual"
    printf "        output: %s\n" "$out"
  fi
}

# ---------- test cases ----------

echo "Running pre-tool-check.sh test harness..."
echo

# Case 1: empty tracker → pass-through
run_test "empty tracker → pass-through" \
  "passthrough" \
  "$(make_input Read '{"file_path":"/tmp/foo"}' /tmp test-session)"

# Case 2: 10 reads of DIFFERENT files → pass-through (the regression we are fixing)
seed_10_different() {
  local tracker="$1"
  mkdir -p "$(dirname "$tracker")"
  : > "$tracker"
  local i=0
  while [ "$i" -lt 10 ]; do
    local h
    h=$(arg_hash "{\"file_path\":\"/tmp/file$i\"}")
    append_tracker "$tracker" "Read" "$h" "$i"
    i=$((i + 1))
  done
}
run_test "10 reads of different files → pass-through (regression)" \
  "passthrough" \
  "$(make_input Read '{"file_path":"/tmp/file11"}' /tmp test-session)" \
  seed_10_different

# Case 3: 7 reads of the SAME file → deny
seed_7_same() {
  local tracker="$1"
  local h
  h=$(arg_hash '{"file_path":"/tmp/stuck"}')
  seed_tracker "$tracker" "Read" "$h" 7
}
run_test "7 reads of same file → deny" \
  "deny" \
  "$(make_input Read '{"file_path":"/tmp/stuck"}' /tmp test-session)" \
  seed_7_same

# Case 4: 5 reads of the SAME file → warn (soft loop)
seed_5_same() {
  local tracker="$1"
  local h
  h=$(arg_hash '{"file_path":"/tmp/maybestuck"}')
  seed_tracker "$tracker" "Read" "$h" 5
}
run_test "5 reads of same file → warn" \
  "warn" \
  "$(make_input Read '{"file_path":"/tmp/maybestuck"}' /tmp test-session)" \
  seed_5_same

# Case 5: mixed — 7 reads of file A + 3 reads of file B → pass-through for a new file C
# This is the real scenario the patch is designed to support: heavy reading of one file
# does NOT block reads of other files. After the new C call lands, the last 10 entries
# contain only 1 entry for C, well under any threshold.
seed_mixed() {
  local tracker="$1"
  mkdir -p "$(dirname "$tracker")"
  : > "$tracker"
  local hA hB i
  hA=$(arg_hash '{"file_path":"/tmp/fileA"}')
  hB=$(arg_hash '{"file_path":"/tmp/fileB"}')
  i=0
  while [ "$i" -lt 7 ]; do
    append_tracker "$tracker" "Read" "$hA" "$i"
    i=$((i + 1))
  done
  while [ "$i" -lt 10 ]; do
    append_tracker "$tracker" "Read" "$hB" "$i"
    i=$((i + 1))
  done
}
run_test "mixed: 7 read-A + 3 read-B → pass-through for new read-C" \
  "passthrough" \
  "$(make_input Read '{"file_path":"/tmp/fileC"}' /tmp test-session)" \
  seed_mixed

# Case 6: 15 reads of 15 different files → coarse-safety soft warn
# (The hook records the new call too, so after appending we get 16 in 20 — over the threshold.)
seed_15_different() {
  local tracker="$1"
  mkdir -p "$(dirname "$tracker")"
  : > "$tracker"
  local i=0
  while [ "$i" -lt 15 ]; do
    local h
    h=$(arg_hash "{\"file_path\":\"/tmp/coarse$i\"}")
    append_tracker "$tracker" "Read" "$h" "$i"
    i=$((i + 1))
  done
}
run_test "15 reads of 15 different files → coarse-burst warn" \
  "warn" \
  "$(make_input Read '{"file_path":"/tmp/coarseNEW"}' /tmp test-session)" \
  seed_15_different

# Case 7: malformed tracker line → graceful skip, not crash
seed_malformed() {
  local tracker="$1"
  mkdir -p "$(dirname "$tracker")"
  : > "$tracker"
  echo "this is not json" >> "$tracker"
  echo "{\"ts\":\"...\",\"tool\":\"Read\"}" >> "$tracker"   # missing arg_hash
  echo "garbage{}{}" >> "$tracker"
}
run_test "malformed tracker line → graceful pass-through" \
  "passthrough" \
  "$(make_input Read '{"file_path":"/tmp/foo"}' /tmp test-session)" \
  seed_malformed

# ---------- summary ----------

echo
echo "Results: ${PASS} passed, ${FAIL} failed"
if [ "$FAIL" -gt 0 ]; then
  echo
  echo "Failures:"
  for f in "${FAILED_TESTS[@]}"; do
    echo "  - $f"
  done
  exit 1
fi
exit 0
