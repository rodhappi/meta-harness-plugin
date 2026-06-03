#!/usr/bin/env bash
# Meta-Harness: PreCompact Hook
# Primitive: Memory Protocol
# Fires: Before context compaction
#
# The assume-interruption safety net. Persists critical session state
# to a checkpoint file before context compression destroys it.
#
# What survives compaction without this hook:
# - CLAUDE.md (re-read from disk)
# - Files on disk (memory/, rules/)
#
# What does NOT survive without this hook:
# - Conversation-only context
# - Intermediate reasoning
# - Nuanced understanding built during the session

set -euo pipefail

# Read hook input from stdin
INPUT=$(cat)

# Extract fields
CWD=$(echo "$INPUT" | jq -r '.cwd // "."')
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // "unknown"')
TRANSCRIPT_PATH=$(echo "$INPUT" | jq -r '.transcript_path // ""')

# Paths
CHECKPOINT_DIR="${CWD}/.claude/memory/checkpoints"
CHECKPOINT_FILE="${CHECKPOINT_DIR}/pre-compact-${SESSION_ID}-$(date -u +%Y%m%dT%H%M%SZ).json"

# Ensure checkpoint directory exists
mkdir -p "$CHECKPOINT_DIR" 2>/dev/null || true

# Build checkpoint
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)

# Count tool calls in this session
TOOL_LOG="${CWD}/.claude/memory/logs/tool-calls.jsonl"
TOOL_COUNT=0
if [ -f "$TOOL_LOG" ]; then
  TOOL_COUNT=$(grep -c "\"session\":\"${SESSION_ID}\"" "$TOOL_LOG" 2>/dev/null || echo "0")
fi

# Write checkpoint
jq -n \
  --arg session "$SESSION_ID" \
  --arg ts "$TIMESTAMP" \
  --arg transcript "$TRANSCRIPT_PATH" \
  --argjson tool_count "$TOOL_COUNT" \
  '{
    "checkpoint_type": "pre-compact",
    "session_id": $session,
    "timestamp": $ts,
    "transcript_path": $transcript,
    "tool_calls_before_compact": $tool_count,
    "note": "Context was compacted after this checkpoint. CLAUDE.md and files on disk survived. Conversation context was compressed."
  }' > "$CHECKPOINT_FILE" 2>/dev/null
if [ $? -ne 0 ]; then
  echo "Warning: Failed to write checkpoint to ${CHECKPOINT_FILE}" >&2
fi

# Inject reminder after compaction
jq -n '{
  "additionalContext": "Context compaction occurred. Critical state has been checkpointed. Re-orient from files and CLAUDE.md — do not rely on conversation memory for details from before this point."
}'

exit 0
