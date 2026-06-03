#!/usr/bin/env bash
# Meta-Harness: PostToolUseFailure Hook
# Primitive: Observability
# Fires: After a tool call fails (async — does not block)
#
# Logs failures for error pattern detection.

set -euo pipefail

# Read hook input from stdin
INPUT=$(cat)

# Extract fields
TOOL_NAME=$(echo "$INPUT" | jq -r '.tool_name // "unknown"')
CWD=$(echo "$INPUT" | jq -r '.cwd // "."')
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // "unknown"')

# Paths
LOG_DIR="${CWD}/.claude/memory/logs"
ERROR_LOG="${LOG_DIR}/tool-failures.jsonl"

# Ensure log directory exists
mkdir -p "$LOG_DIR" 2>/dev/null || true

# Log the failure
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)
if ! echo "{\"ts\":\"${TIMESTAMP}\",\"tool\":\"${TOOL_NAME}\",\"session\":\"${SESSION_ID}\",\"event\":\"failure\"}" >> "$ERROR_LOG" 2>/dev/null; then
  echo "Warning: Failed to log tool failure to ${ERROR_LOG}" >&2
fi

echo '{}'
exit 0
