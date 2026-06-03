#!/usr/bin/env bash
# Meta-Harness: Stop Hook
# Primitive: Learning Protocol
# Fires: Every time Claude finishes responding
#
# Stages raw learning signals for later consolidation.
# Does NOT modify behavior during the session.
#
# IMPORTANT: This hook must guard against infinite loops.
# If the hook itself triggers Claude to respond, that response
# triggers another Stop event, which triggers this hook again.

set -euo pipefail

# Read hook input from stdin
INPUT=$(cat)

# Extract fields
CWD=$(echo "$INPUT" | jq -r '.cwd // "."')
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // "unknown"')

# --- Infinite loop guard ---
GUARD_DIR="${CWD}/.claude/memory/logs"
mkdir -p "$GUARD_DIR" 2>/dev/null || true
GUARD_FILE="${GUARD_DIR}/.stop-guard-${SESSION_ID}"
if [ -f "$GUARD_FILE" ]; then
  # Already staging — exit immediately to prevent loop
  echo '{}'
  exit 0
fi

# Set guard
if ! touch "$GUARD_FILE" 2>/dev/null; then
  echo "Warning: Failed to create stop guard file" >&2
fi

# Cleanup guard on exit
cleanup() {
  rm -f "$GUARD_FILE" 2>/dev/null || true
}
trap cleanup EXIT

# Paths
LEARNINGS_DIR="${CWD}/.claude/memory/learnings"
STAGING_FILE="${LEARNINGS_DIR}/staged-$(date -u +%Y%m%dT%H%M%SZ).json"

# Ensure learnings directory exists
mkdir -p "$LEARNINGS_DIR" 2>/dev/null || true

# Stage a signal record with project context
# The actual signal content comes from the transcript during /consolidate.
# This hook marks that a response occurred and tags it with the project.
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)

if ! jq -n \
  --arg session "$SESSION_ID" \
  --arg ts "$TIMESTAMP" \
  --arg cwd "$CWD" \
  '{
    "type": "response_completed",
    "session_id": $session,
    "timestamp": $ts,
    "project": $cwd,
    "status": "awaiting_consolidation"
  }' > "$STAGING_FILE"; then
  echo "Warning: Failed to write staging file ${STAGING_FILE}" >&2
fi

# No output to Claude — staging is silent
echo '{}'
exit 0
