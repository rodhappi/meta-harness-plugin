#!/usr/bin/env bash
# Meta-Harness: PreToolUse Hook
# Primitives: Honesty Protocol + Observability
# Fires: Before every tool call
#
# The structural hallucination gate. This hook runs outside the reasoning
# loop — it cannot be prompt-injected, reasoned around, or forgotten.
#
# Checks:
# 1. Loop detection (argument-aware) — is the same (tool, args) call repeated excessively?
# 2. Coarse-burst safety — is one tool dominating recent activity even with varied args?
# 3. Outputs deny decision via hookSpecificOutput if checks fail
#
# Detection model:
#   - Tracks (tool_name, arg_hash) tuples per session
#   - "Loop" = same tool with the SAME arguments repeated
#   - 7 reads of 7 different files is NOT a loop; 7 reads of the same file IS
#   - A coarse counter still flags pathological bursts of one tool

set -euo pipefail

# Read hook input from stdin
INPUT=$(cat)

# Extract fields
TOOL_NAME=$(echo "$INPUT" | jq -r '.tool_name // "unknown"')
TOOL_INPUT=$(echo "$INPUT" | jq -c '.tool_input // {}')
CWD=$(echo "$INPUT" | jq -r '.cwd // "."')
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // "unknown"')

# Compute a stable short hash of the normalized tool input.
# jq -cS produces canonical JSON (sorted keys, compact) so semantically
# equivalent inputs always hash the same.
ARG_HASH=$(printf '%s' "$TOOL_INPUT" | jq -cS . 2>/dev/null | shasum -a 1 | cut -c1-12)
if [ -z "$ARG_HASH" ]; then
  ARG_HASH="nohash"
fi

# Paths
MEMORY_DIR="${CWD}/.claude/memory"
LOG_DIR="${MEMORY_DIR}/logs"
LOOP_TRACKER="${LOG_DIR}/.loop-tracker-${SESSION_ID}.jsonl"

# --- 0. Setup ---
mkdir -p "$LOG_DIR" 2>/dev/null || true

# Append current call to tracker
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)
if ! printf '{"ts":"%s","tool":"%s","arg_hash":"%s"}\n' \
       "$TIMESTAMP" "$TOOL_NAME" "$ARG_HASH" >> "$LOOP_TRACKER" 2>/dev/null; then
  echo "Warning: Failed to append to loop tracker" >&2
fi

# Tracker rotation: keep tracker bounded so it can't grow unbounded across a long session.
# When it exceeds 100 entries, truncate to the last 50.
if [ -f "$LOOP_TRACKER" ]; then
  TRACKER_LINES=$(wc -l < "$LOOP_TRACKER" 2>/dev/null | tr -d ' ' || echo "0")
  if [ "$TRACKER_LINES" -gt 100 ]; then
    tail -50 "$LOOP_TRACKER" > "${LOOP_TRACKER}.tmp" 2>/dev/null && \
      mv "${LOOP_TRACKER}.tmp" "$LOOP_TRACKER" 2>/dev/null || true
  fi
fi

# --- 1. Argument-aware loop detection ---
if [ -f "$LOOP_TRACKER" ]; then
  # Count last 10 entries that match BOTH tool name AND arg hash.
  # This is the precise "stuck loop" signal: same tool, same arguments, repeated.
  RECENT_SAME_ARGS=$(tail -10 "$LOOP_TRACKER" 2>/dev/null \
    | grep -c "\"tool\":\"${TOOL_NAME}\".*\"arg_hash\":\"${ARG_HASH}\"" \
    || echo "0")

  # Hard loop: same (tool, args) called 7+ times in last 10 calls → DENY
  if [ "$RECENT_SAME_ARGS" -ge 7 ]; then
    jq -n --arg tool "$TOOL_NAME" --arg count "$RECENT_SAME_ARGS" '{
      "hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "deny",
        "permissionDecisionReason": ("Loop detected: " + $tool + " called with the same arguments " + $count + " times in the last 10 actions. This indicates a stuck retry loop. Stop and reassess: read the previous error carefully, change your approach, or ask the user for guidance.")
      }
    }'
    exit 0
  fi

  # Soft loop: same (tool, args) called 5+ times in last 10 → WARN but allow
  if [ "$RECENT_SAME_ARGS" -ge 5 ]; then
    jq -n --arg tool "$TOOL_NAME" --arg count "$RECENT_SAME_ARGS" '{
      "additionalContext": ("WARNING: Possible loop — " + $tool + " has been called with the same arguments " + $count + " times in the last 10 actions. Verify each call is producing new information, not just retrying.")
    }'
    exit 0
  fi

  # --- 2. Coarse-burst safety ---
  # Even if argument hashes differ, an extreme burst of one tool can indicate a
  # different failure mode (shotgun reads against a huge codebase, wandering search).
  # This is a soft warning only — the precise (tool, args) check above is the hard gate.
  RECENT_SAME_TOOL=$(tail -20 "$LOOP_TRACKER" 2>/dev/null \
    | grep -c "\"tool\":\"${TOOL_NAME}\"" \
    || echo "0")
  if [ "$RECENT_SAME_TOOL" -ge 15 ]; then
    jq -n --arg tool "$TOOL_NAME" --arg count "$RECENT_SAME_TOOL" '{
      "additionalContext": ("NOTE: " + $tool + " has been called " + $count + " times in the last 20 actions (with varying arguments). This is allowed but unusual — verify you are making focused progress, not wandering.")
    }'
    exit 0
  fi
fi

# --- 3. All checks passed ---
echo '{}'
exit 0
