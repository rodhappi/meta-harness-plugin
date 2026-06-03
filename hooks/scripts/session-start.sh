#!/usr/bin/env bash
# Meta-Harness: SessionStart Hook
# Primitives: Context Contract + Memory Protocol
# Fires: At session start/resume/compact
#
# Responsibilities:
# 1. Load hot-tier memory (session-summary.md)
# 2. Verify Tier 1 context files exist
# 3. Declare absences for missing context
# 4. Inject context via stdout JSON

set -euo pipefail

# Read hook input from stdin
INPUT=$(cat)

# Extract working directory
CWD=$(echo "$INPUT" | jq -r '.cwd // "."')

# Paths
MEMORY_DIR="${CWD}/.claude/memory"
SESSION_SUMMARY="${MEMORY_DIR}/session-summary.md"
WIP_LEDGER="${MEMORY_DIR}/wip.json"
HARNESS_CONFIG="${CWD}/harness-config.json"
ABSENCE_LOG="${MEMORY_DIR}/logs/absences.jsonl"

# Initialize output
CONTEXT_PARTS=()
ABSENCES=()

# --- 1. Surface active WIP ledger (interruption recovery) ---
# If wip.json exists with status in_progress or interrupted, it means a prior
# session either crashed, hit an API failure, or otherwise did not cleanly
# close its active task. The receiving Claude must follow the resumption
# protocol in .claude/rules/wip-ledger.md before starting any new work.
if [ -f "$WIP_LEDGER" ]; then
  WIP_STATUS=$(jq -r '.status // "unknown"' "$WIP_LEDGER" 2>/dev/null || echo "unparseable")
  WIP_TASK_ID=$(jq -r '.task_id // "unknown"' "$WIP_LEDGER" 2>/dev/null || echo "unknown")
  WIP_DESC=$(jq -r '.task_description // ""' "$WIP_LEDGER" 2>/dev/null || echo "")
  WIP_CURRENT_STEP=$(jq -r '.current_step // "?"' "$WIP_LEDGER" 2>/dev/null || echo "?")
  WIP_TOTAL_STEPS=$(jq -r '.total_steps_estimated // "?"' "$WIP_LEDGER" 2>/dev/null || echo "?")
  WIP_NEXT=$(jq -r '.next_action // ""' "$WIP_LEDGER" 2>/dev/null || echo "")
  WIP_LAST_UPDATED=$(jq -r '.last_updated // ""' "$WIP_LEDGER" 2>/dev/null || echo "")

  if [ "$WIP_STATUS" = "unparseable" ]; then
    CONTEXT_PARTS+=("## ⚠ WIP Ledger — Unparseable\n\nA work-in-progress ledger exists at \`.claude/memory/wip.json\` but could not be parsed. Read it directly and report the situation to the user before starting any new work. Do not delete it.")
  elif [ "$WIP_STATUS" = "in_progress" ] || [ "$WIP_STATUS" = "interrupted" ]; then
    WIP_BLOCK="## ⚠ Active WIP Ledger — Prior Session Did Not Close Cleanly\n\n"
    WIP_BLOCK+="A work-in-progress ledger was found at \`.claude/memory/wip.json\` with status \`${WIP_STATUS}\`. This means a previous session was interrupted mid-task (API failure, crash, or compaction without resumption).\n\n"
    WIP_BLOCK+="- **Task ID:** ${WIP_TASK_ID}\n"
    WIP_BLOCK+="- **Description:** ${WIP_DESC}\n"
    WIP_BLOCK+="- **Progress:** step ${WIP_CURRENT_STEP} of ${WIP_TOTAL_STEPS}\n"
    WIP_BLOCK+="- **Last updated:** ${WIP_LAST_UPDATED}\n"
    WIP_BLOCK+="- **Next action recorded:** ${WIP_NEXT}\n\n"
    WIP_BLOCK+="**Before doing anything else, follow the resumption protocol in \`.claude/rules/wip-ledger.md\`:**\n"
    WIP_BLOCK+="1. Read the full ledger\n"
    WIP_BLOCK+="2. Verify abort conditions and artifact existence\n"
    WIP_BLOCK+="3. Summarize to the user and wait for explicit go-ahead before resuming\n"
    WIP_BLOCK+="4. Resume from the recorded next_action — do not trust conversation memory from the prior session"
    CONTEXT_PARTS+=("$WIP_BLOCK")
  elif [ "$WIP_STATUS" = "paused" ]; then
    CONTEXT_PARTS+=("## Paused WIP Ledger\n\nA paused work-in-progress ledger exists at \`.claude/memory/wip.json\`:\n- **Task:** ${WIP_DESC}\n- **Progress:** step ${WIP_CURRENT_STEP} of ${WIP_TOTAL_STEPS}\n\nThe user intentionally paused this task. Mention it if relevant, but do not push to resume unless the user asks.")
  elif [ "$WIP_STATUS" = "completed" ] || [ "$WIP_STATUS" = "abandoned" ]; then
    ABSENCES+=("wip.json has status '${WIP_STATUS}' but was not archived — should be moved to .claude/memory/wip/archive/")
  fi
fi

# --- 2. Load hot-tier memory ---
if [ -f "$SESSION_SUMMARY" ]; then
  SUMMARY_CONTENT=$(cat "$SESSION_SUMMARY")
  if [ -n "$SUMMARY_CONTENT" ]; then
    CONTEXT_PARTS+=("## Session Memory (Hot Tier)\n${SUMMARY_CONTENT}")
  fi
else
  ABSENCES+=("session-summary.md not found — no prior session memory available")
fi

# --- 3. Verify Tier 1 context files ---
if [ -f "$HARNESS_CONFIG" ]; then
  # Read tier1 array from harness config
  TIER1_ITEMS=$(jq -r '.context.tier1[]? // empty' "$HARNESS_CONFIG" 2>/dev/null)

  if [ -n "$TIER1_ITEMS" ]; then
    while IFS= read -r item; do
      TOPIC_FILE="${MEMORY_DIR}/topics/${item}.md"
      if [ -f "$TOPIC_FILE" ]; then
        CONTENT=$(cat "$TOPIC_FILE")
        if [ -n "$CONTENT" ]; then
          CONTEXT_PARTS+=("## ${item}\n${CONTENT}")
        fi
      else
        ABSENCES+=("Tier 1 context '${item}' not found at ${TOPIC_FILE}")
      fi
    done <<< "$TIER1_ITEMS"
  fi
fi

# --- 4. Build absence declarations ---
ABSENCE_TEXT=""
if [ ${#ABSENCES[@]} -gt 0 ]; then
  ABSENCE_TEXT="## Absence Declarations\nThe following expected context is not available this session:\n"
  for absence in "${ABSENCES[@]}"; do
    ABSENCE_TEXT+="- ${absence}\n"
    # Log absence
    mkdir -p "$(dirname "$ABSENCE_LOG")" 2>/dev/null
    if ! echo "{\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",\"absence\":\"${absence}\"}" >> "$ABSENCE_LOG" 2>/dev/null; then
      echo "Warning: Failed to log absence to ${ABSENCE_LOG}" >&2
    fi
  done
  ABSENCE_TEXT+="\nAdjust confidence downward for topics dependent on missing context. Do not speculate to fill gaps."
  CONTEXT_PARTS+=("$ABSENCE_TEXT")
fi

# --- 5. Output context for Claude ---
if [ ${#CONTEXT_PARTS[@]} -gt 0 ]; then
  # Join all context parts
  FULL_CONTEXT=""
  for part in "${CONTEXT_PARTS[@]}"; do
    FULL_CONTEXT+="${part}\n\n"
  done

  # Output as JSON that Claude Code will inject
  jq -n --arg ctx "$FULL_CONTEXT" '{
    "additionalContext": $ctx
  }'
else
  # Nothing to inject
  echo '{}'
fi

exit 0
