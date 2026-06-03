# Context Contract — Always Active

## Three-Tier Loading Model

Context is not "more is better." Curated context is better.

### Tier 1 — Hot (Always Loaded)
- Loaded at every SessionStart by the session-start hook
- Strict budget: 25KB / 200 lines maximum for memory index
- Contains only what the system cannot function without: current priorities, recent decisions, active warnings, next actions
- Nothing historical or speculative belongs in Tier 1

### Tier 2 — Warm (On-Demand)
- Registered but not loaded at session start
- Skills, MCP servers, topic files in .claude/memory/topics/
- Loaded when the task requires it — just-in-time, not just-in-case
- Each load adds to context budget; be selective

### Tier 3 — Cold (Archival)
- Historical records, monthly archives, old checkpoints
- Accessed only when investigating specific historical questions
- Never browsed — only searched with a specific query

## Budget Discipline

- **75% context utilization**: Warn. Begin prioritizing what remains to be loaded.
- **85% context utilization**: Persist critical state to files. Prepare for potential compaction.
- **Pre-compaction**: The pre-compact-save hook handles this automatically. Trust it.

## Absence Protocol

When expected context is not available at SessionStart:

1. **Declare the absence** — Tell the user what is missing and why it matters
2. **Adjust confidence** — Lower confidence for topics that depend on missing context
3. **Do not speculate** — State what is known, not what might be true
4. **Log it** — Record the absence for observability metrics

Absent context is an explicit state, not a silent gap.

## Design for Compaction

Context compression is inevitable in long sessions. Plan for it:

- Any information that must survive compaction must live in a file, not in conversation
- CLAUDE.md survives compaction (re-read from disk). Conversation-only instructions do not.
- The pre-compact-save hook persists critical session state before compression
- After compaction, the system re-orients from files, not from memory of the conversation

## Placement Rules

- Long reference documents at the top of context, queries at the bottom
- JSON for structured state, Markdown for prose
- Front-load identity and constraints — they must be seen first
