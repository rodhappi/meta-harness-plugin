#!/usr/bin/env bash
# Meta-Harness: PostToolUse Hook
# Primitives: Memory Protocol + Observability
# Fires: After every successful tool call
#
# Responsibilities:
# 1. Log the tool call (name, timestamp) for observability
# 2. Track tool call patterns for session metrics

set -euo pipefail

# Read hook input from stdin
INPUT=$(cat)

# Extract fields
TOOL_NAME=$(echo "$INPUT" | jq -r '.tool_name // "unknown"')
CWD=$(echo "$INPUT" | jq -r '.cwd // "."')
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // "unknown"')

# Paths
LOG_DIR="${CWD}/.claude/memory/logs"
TOOL_LOG="${LOG_DIR}/tool-calls.jsonl"

# Ensure log directory exists
mkdir -p "$LOG_DIR" 2>/dev/null || true

# Log the tool call
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)
if ! echo "{\"ts\":\"${TIMESTAMP}\",\"tool\":\"${TOOL_NAME}\",\"session\":\"${SESSION_ID}\"}" >> "$TOOL_LOG" 2>/dev/null; then
  echo "Warning: Failed to log tool call to ${TOOL_LOG}" >&2
fi

# No output needed — this is a logging-only hook
echo '{}'
exit 0
