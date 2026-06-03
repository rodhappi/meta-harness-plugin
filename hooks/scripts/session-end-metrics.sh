#!/usr/bin/env bash
# Meta-Harness: SessionEnd Hook
# Primitive: Observability
# Fires: When session terminates (async — does not block)
#
# Computes session metrics and writes to metrics directory.

set -euo pipefail

# Read hook input from stdin
INPUT=$(cat)

# Extract fields
CWD=$(echo "$INPUT" | jq -r '.cwd // "."')
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // "unknown"')

# Paths
METRICS_DIR="${CWD}/.claude/memory/metrics"
METRICS_FILE="${METRICS_DIR}/session-${SESSION_ID}-$(date -u +%Y%m%dT%H%M%SZ).json"
TOOL_LOG="${CWD}/.claude/memory/logs/tool-calls.jsonl"
ABSENCE_LOG="${CWD}/.claude/memory/logs/absences.jsonl"
LOOP_TRACKER="${CWD}/.claude/memory/logs/.loop-tracker.jsonl"

# Ensure metrics directory exists
if ! mkdir -p "$METRICS_DIR" 2>/dev/null; then
  echo "Warning: Failed to create metrics directory ${METRICS_DIR}" >&2
fi

# --- Compute metrics ---
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)

# Total tool calls this session
TOTAL_TOOLS=0
if [ -f "$TOOL_LOG" ]; then
  TOTAL_TOOLS=$(grep -c "\"session\":\"${SESSION_ID}\"" "$TOOL_LOG" 2>/dev/null || echo "0")
fi

# Absences declared this session
TOTAL_ABSENCES=0
if [ -f "$ABSENCE_LOG" ]; then
  TOTAL_ABSENCES=$(wc -l < "$ABSENCE_LOG" 2>/dev/null | tr -d ' ' || echo "0")
fi

# Write metrics
jq -n \
  --arg session "$SESSION_ID" \
  --arg ts "$TIMESTAMP" \
  --argjson tools "$TOTAL_TOOLS" \
  --argjson absences "$TOTAL_ABSENCES" \
  '{
    "session_id": $session,
    "ended_at": $ts,
    "metrics": {
      "total_tool_calls": $tools,
      "absences_declared": $absences
    }
  }' > "$METRICS_FILE" 2>/dev/null
if [ $? -ne 0 ]; then
  echo "Warning: Failed to write metrics to ${METRICS_FILE}" >&2
fi

# Cleanup loop tracker for this session (per-session file, no race condition)
LOOP_TRACKER_SESSION="${CWD}/.claude/memory/logs/.loop-tracker-${SESSION_ID}.jsonl"
rm -f "$LOOP_TRACKER_SESSION" 2>/dev/null

# Also clean up from legacy shared tracker if present
if [ -f "$LOOP_TRACKER" ]; then
  grep -v "\"session\":\"${SESSION_ID}\"" "$LOOP_TRACKER" > "${LOOP_TRACKER}.tmp" 2>/dev/null || true
  mv "${LOOP_TRACKER}.tmp" "$LOOP_TRACKER" 2>/dev/null || true
fi

echo '{}'
exit 0
