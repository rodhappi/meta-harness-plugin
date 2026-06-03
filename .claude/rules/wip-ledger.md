# Work-In-Progress Ledger — Always Active

## Why This Rule Exists

The memory protocol already handles context compaction: the PreCompact hook writes a checkpoint and the SessionStart hook reloads critical files. But compaction is not the only failure mode. An API error, a network failure, a crashed process, or a killed terminal can interrupt the system mid-task *without* firing any hook. Whatever was in the conversation is lost, and there is no checkpoint.

The work-in-progress ledger closes this gap. It is the discipline of persisting a minimal, structured "where am I in this task" record to disk after each meaningful step, so that a resumed session (or a fresh session after a crash) can re-orient and either finish the interrupted work or declare that it was interrupted.

This rule is a doctrine for the system (the model's own behavior), not a hook (hooks cannot detect "a step finished" — only the system itself knows when a step is semantically complete).

## When the Ledger Is Required

The WIP ledger is required for any task that meets **both** of the following:

1. **Multi-step** — the task has at least 3 distinct steps that each produce state the next step depends on, *or* each step is individually expensive enough (long-running tool calls, large reads, analysis over many files) that losing it would be costly.
2. **Non-idempotent or order-dependent** — re-running from scratch is either impossible, costly, or would produce a different result (e.g., because earlier tool calls had side effects).

The ledger is **not required** for:

- Single-shot tool calls or simple Q&A
- Idempotent one-shots where re-running the whole thing is free
- Exploration and discovery without a commitment to a specific outcome
- Any task the user has explicitly said is throwaway

When in doubt, write the ledger. An unused ledger is cheap. A missing ledger during an interruption is expensive.

## Ledger Location and Format

The ledger lives at a fixed path so the SessionStart hook can find it without configuration:

```
.claude/memory/wip.json
```

Exactly one active ledger may exist at a time. When a task completes, the ledger must be archived (see "Closing the Ledger" below). The format is:

```json
{
  "task_id": "short-kebab-case-identifier",
  "task_description": "One-sentence plain description of what the system is doing",
  "started_at": "2026-04-13T14:32:00Z",
  "last_updated": "2026-04-13T14:41:17Z",
  "status": "in_progress",
  "current_step": 3,
  "total_steps_estimated": 7,
  "steps": [
    {
      "n": 1,
      "name": "load source files",
      "status": "completed",
      "output_summary": "loaded 14 files from /path/to/source",
      "artifacts": [".claude/memory/wip/step-1-manifest.json"]
    },
    {
      "n": 2,
      "name": "extract signatures",
      "status": "completed",
      "output_summary": "extracted 247 signatures",
      "artifacts": [".claude/memory/wip/step-2-signatures.json"]
    },
    {
      "n": 3,
      "name": "cross-reference against registry",
      "status": "in_progress",
      "output_summary": null,
      "artifacts": []
    }
  ],
  "next_action": "Complete cross-reference for signatures 100-247, then move to step 4 (generate diff report)",
  "resumption_notes": "Registry is at .claude/memory/registry.json — already loaded and verified. Do not re-verify.",
  "abort_conditions": [
    "Registry file missing or modified since started_at",
    "Source files modified since step 1 completed"
  ]
}
```

### Required fields

- `task_id`, `task_description`, `started_at`, `last_updated`, `status`, `current_step`, `next_action`

### Status values

- `in_progress` — actively being worked on
- `paused` — intentionally suspended by the user; safe to resume
- `interrupted` — discovered on session start from a prior session that did not close cleanly
- `completed` — final step finished successfully; ledger should be archived
- `abandoned` — task was deliberately stopped before completion; archived with reason

### Step artifacts

Any output a step produces that a future resume would need must be written to a file under `.claude/memory/wip/` and referenced in the step's `artifacts` array. The ledger itself must stay small (pointers, not payloads). A ledger over 50KB is a smell — move bulky content into step artifacts.

## Update Cadence

Write the ledger:

1. **At task start** — before the first step, with `current_step: 1` and `status: in_progress`
2. **After each step completes** — mark the step `completed`, record its `output_summary` and `artifacts`, increment `current_step`, update `last_updated`
3. **Before a step with significant side effects or cost** — mark the upcoming step `in_progress` *before* starting it, so an interruption during the step is visible
4. **On pause** — if the user asks to pause or the system decides to stop mid-task, flip `status` to `paused` and record why in `resumption_notes`
5. **On completion** — set `status: completed` and archive (see below)

Do not update the ledger more than once per step in normal operation. Over-writing creates noise and wastes tool calls. The goal is "if we die right now, the next session can pick up" — not "every intermediate thought is recorded."

## Resumption Protocol

When SessionStart surfaces a ledger with `status: in_progress` or `status: interrupted`:

1. **Stop and read the full ledger before doing anything else.** Do not start new work until the ledger has been processed.
2. **Verify abort conditions.** Check each entry in `abort_conditions`. If any hold, the ledger is no longer safe to resume — declare this to the user and ask whether to restart the task from scratch, archive the ledger as `abandoned`, or investigate the condition.
3. **Verify artifacts exist.** For each completed step, check that its referenced artifacts still exist and are readable. If an artifact is missing, declare it and ask the user whether to re-run the affected step or abandon the ledger.
4. **Summarize to the user.** Report: task description, which steps are done, which step was in progress at interruption, what `next_action` says, and what the system proposes to do. Wait for explicit go-ahead before resuming.
5. **Resume from `next_action`, not from memory.** Do not trust any conversational context from the prior session. Re-read the referenced artifacts and proceed from the ledger's recorded state.

If the ledger has `status: paused`, resumption is the user's call — the system should mention the paused ledger at session start but not push to resume it.

## Closing the Ledger

When a task completes successfully:

1. Set `status: completed`, update `last_updated`
2. Move the ledger from `.claude/memory/wip.json` to `.claude/memory/wip/archive/<task_id>-<YYYYMMDD>.json`
3. Clean up ephemeral step artifacts under `.claude/memory/wip/` that are no longer needed (keep anything the user asked to preserve)
4. Leave `.claude/memory/wip.json` absent — its absence is the signal that there is no active task

When a task is abandoned:

1. Set `status: abandoned`, add a top-level `abandon_reason` field
2. Archive to `.claude/memory/wip/archive/` as above
3. Do not delete step artifacts silently — if the user abandoned work, they may still want the partial outputs

## What the Ledger Is Not

- **Not a task list.** The system's in-session task tracking (todo lists, plans) is ephemeral. The ledger is strictly for work whose state must survive interruption.
- **Not a log.** Tool-call logs and decision logs belong in `.claude/memory/logs/` and are managed by hooks. The ledger is curated state, not append-only history.
- **Not a replacement for files.** Any substantive output must still live in its own file. The ledger only *points* to those files — it does not contain them.
- **Not required for every task.** Over-using the ledger creates noise and trains the system to write meaningless entries. Use it when an interruption would actually hurt.

## Relationship to Other Primitives

- **Context Contract** — the ledger is a Tier 1 file when it exists. SessionStart loads it before anything else.
- **Memory Protocol** — the ledger sits alongside `session-summary.md` but has a distinct purpose: session-summary is "what has the system been doing across sessions," the ledger is "what is the system doing *right now*."
- **Honesty Protocol** — resumption protocol requires abstention when abort conditions hold or artifacts are missing. The system must not guess at interrupted state.
- **Observability** — the ledger is also an observability signal. A ledger that is stale (last_updated more than 24 hours old, status still `in_progress`) is evidence of an unrecovered interruption and should be flagged by health-check.
