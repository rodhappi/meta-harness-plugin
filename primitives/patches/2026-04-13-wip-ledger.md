---
date: 2026-04-13
short-name: wip-ledger
originating-incident: A Claude API failure interrupted a multi-step analysis mid-task. The PreCompact hook did not fire (no compaction occurred — the connection simply died), so no checkpoint was written. On resumption via `claude --resume`, conversation history was present but in-flight tool state and partial analysis outputs were lost, forcing a restart from scratch. The meta-harness had no doctrine for persisting task-level progress outside of compaction events.
targets:
  - .claude/rules/wip-ledger.md (new file)
  - .claude/rules/context-budget.md (cross-reference)
  - hooks/scripts/session-start.sh (WIP detection block — harness-local, requires plugin-decoupling patch first)
  - .claude/commands/health-check.md (2 new checks — harness-local, requires plugin-decoupling patch first)
  - CLAUDE.md (primitive table row update)
  - .claude/memory/patches-applied.md (log application)
idempotent: yes
applies-to: Any domain harness created from the meta-harness plugin before 2026-04-13
prerequisites:
  - 2026-04-13-plugin-decoupling — must be applied first on any harness that still uses ${CLAUDE_PLUGIN_ROOT} in hooks.json or that has no harness-local hooks/scripts/ directory
---

## Prerequisite: plugin-decoupling

**This patch cannot be applied cleanly to a harness that is still in the coupled layout.** Step 3 (update the session-start hook) edits the harness's own `hooks/scripts/session-start.sh` — but in a pre-decoupling harness, that file does not exist; the hook lives in the plugin. Step 4 (update health-check) edits the harness's own `.claude/commands/health-check.md` — which also does not exist in a pre-decoupling harness.

**Before applying this patch, verify that `2026-04-13-plugin-decoupling` has been applied.** Read `.claude/memory/patches-applied.md` and look for an entry with short-name `plugin-decoupling`. If it is not present:

1. Stop.
2. Tell the user: "This patch depends on `plugin-decoupling` being applied first. The harness currently has no local hook scripts or operational commands — they live in the plugin. I need to apply `2026-04-13-plugin-decoupling` before this patch can proceed."
3. Offer to apply the decoupling patch now (if the user approves). Do not apply it silently.
4. Only proceed with this patch after decoupling has completed successfully.

If `plugin-decoupling` was applied but `hooks/scripts/session-start.sh` or `.claude/commands/health-check.md` are still missing from the harness, the decoupling application was incomplete — stop and ask the user to investigate before touching anything.

# Patch: Work-In-Progress Ledger

## What this patch adds

A structural rule and accompanying hook logic that close a gap in the memory primitive: the existing `PreCompact` hook persists critical state *before context compression*, but it does not fire on API failures, crashes, or other interruptions that kill a session without triggering compaction. An interrupted multi-step task can lose all in-flight reasoning and partial outputs even though `claude --resume` restores conversation history, because tool state and intermediate decisions are not captured anywhere on disk.

The WIP ledger is the discipline of writing a small, structured "where am I in this task" record to `.claude/memory/wip.json` after each meaningful step of a multi-step, non-idempotent task. On session start, a hook surfaces any active ledger so the receiving Claude knows a prior session did not close cleanly and follows an explicit resumption protocol before starting new work.

This patch is a prompt. A receiving Claude, running inside a domain harness that predates 2026-04-13, should read this file and apply the changes below to the harness's own files. The patch is idempotent and drift-respecting: it will not overwrite edits the harness has made, and running it twice will not double-apply.

## Instructions for the receiving Claude

You are running inside a domain harness that was created before this patch existed. Your job is to absorb the WIP ledger primitive into this harness's own files, without disturbing any domain-specific drift the harness has introduced.

### Step 1 — Confirm scope and verify prerequisites

1. Read the harness's `harness-config.json` (if present) and note `meta.created`. If that date is on or after 2026-04-13, this patch and its prerequisite are likely already incorporated at instantiation time — check the target files below before applying.
2. Read `CLAUDE.md` at the harness root to confirm you are inside a domain harness, not inside the meta-harness plugin itself. If you find `primitives/constitution.md` AND `.claude-plugin/plugin.json` with `"name": "meta-harness"`, stop — you are in the plugin, and the patch has already been applied upstream.
3. Check `.claude/memory/patches-applied.md` for a prior entry with short-name `wip-ledger`. If found, report "already applied" and exit.
4. **Verify the prerequisite.** Check `.claude/memory/patches-applied.md` for an entry with short-name `plugin-decoupling`. If it is NOT present, follow the prerequisite instructions at the top of this file — do not proceed with this patch until decoupling is applied.
5. **Verify prerequisite state.** Confirm that `<harness>/hooks/scripts/session-start.sh` exists and is executable, and that `<harness>/.claude/commands/health-check.md` exists. If either is missing, the decoupling application was incomplete — stop and ask the user to investigate.
6. Confirm with the user that you should apply this patch. Show them the short-name and the originating incident. Wait for explicit approval before editing files.

### Step 2 — Create `.claude/rules/wip-ledger.md`

1. Check whether `.claude/rules/wip-ledger.md` already exists in the harness. If it does, read it, report the current content to the user, and ask whether to skip, replace, or merge — do not auto-overwrite.
2. If it does not exist, create it with the exact content in **Appendix A** of this patch file.
3. Confirm the file was written and is readable.

### Step 3 — Update `.claude/rules/context-budget.md` (cross-reference only)

The WIP ledger should be recognized as a Tier 1 file when it exists. Most harnesses will have a `context-budget.md` that lists Tier 1 items by pattern rather than by name — you do not need to modify the tier definitions. You only need to add a short cross-reference so a future reader understands where the ledger fits.

1. Read the harness's `.claude/rules/context-budget.md`.
2. Search for any existing mention of "wip-ledger" or "work-in-progress ledger". If present, skip this step.
3. If not present, locate the "Design for Compaction" section (or the nearest equivalent if the harness has drifted). After its final bullet, add the following paragraph verbatim:

```markdown
Compaction is not the only failure mode. API errors, process crashes, and network failures can interrupt the system without firing the PreCompact hook. The work-in-progress ledger (see @.claude/rules/wip-ledger.md) is the complementary discipline: for multi-step, non-idempotent tasks, persist progress to `.claude/memory/wip.json` after each step, so a resumed session can re-orient explicitly rather than silently losing in-flight state.
```

4. If the harness's context-budget.md has no recognizable section structure, present the situation to the user and ask where to insert — do not guess.

### Step 4 — Update the session-start hook

The harness's own `hooks/scripts/session-start.sh` (placed there by the `plugin-decoupling` patch) needs to detect an active WIP ledger and surface it as the first thing the receiving Claude sees.

1. Read `<harness>/hooks/scripts/session-start.sh` in full. If this file does not exist, the prerequisite was not met — stop and ask the user to apply `plugin-decoupling` first.
2. Search for any existing reference to `wip.json` or `wip-ledger` in the script. If present, skip this step — the hook already has WIP surfacing logic (likely inherited at decoupling time from a post-2026-04-13 plugin version).
3. If not present, locate the section of the script that loads hot-tier memory. In the canonical plugin version, this is marked by a comment `# --- 1. Load hot-tier memory ---` (or similar numbering). Insert the block in **Appendix B** *before* that section, and renumber the subsequent sections if the comments include numbers.
4. The block assumes the following variables are already defined by the hook: `MEMORY_DIR`, `CONTEXT_PARTS` (a bash array), and `ABSENCES` (a bash array). The decoupled hook script uses exactly these names, so no adaptation is required unless the harness operator has drifted the script independently.
5. If the harness's hook has been modified by the operator (content differs from the plugin's canonical version), present the diff to the user and ask whether to apply the WIP block, skip, or merge manually. Do not overwrite operator edits.
6. After editing, ensure the script is still executable (`chmod +x` if needed — the file should already be executable from the decoupling patch).

**Verification:** After writing, grep `<harness>/hooks/scripts/session-start.sh` for `WIP_LEDGER`. If the grep does not match, the insertion failed — stop and report.

### Step 5 — Update the health-check command

The harness's own `.claude/commands/health-check.md` (placed there by the `plugin-decoupling` patch) needs the two WIP checks added to its Memory Protocol section.

1. Read `<harness>/.claude/commands/health-check.md`. If this file does not exist, the prerequisite was not met — stop and ask the user to apply `plugin-decoupling` first.
2. Search for existing checks named `M6`, `M7`, or any mention of "wip-ledger" or "WIP ledger". If present, skip this step — the health-check already has WIP checks (likely inherited at decoupling time from a post-2026-04-13 plugin version).
3. If not present, locate the Memory Protocol section of the checks. It typically has 5 checks (M1–M5). Append the two new checks in **Appendix C** as M6 and M7. Update the section header from "5 checks" to "7 checks" in the Memory Protocol section only.
4. Update the total check count if the command file mentions one. Post-decoupling, the canonical count is 36 (including the 4 SC checks). Adding M6 and M7 raises it to 38. Update any "36-Point Primitive Validation" or "36/36 PASS" strings to "38-Point Primitive Validation" and "38/38 PASS" respectively. Only update numeric totals that refer to the full count of checks — do not touch numbers in unrelated contexts.
5. If the harness's `health-check.md` has drifted from the canonical plugin version (operator-added checks, customizations), present the diff and ask the user before editing — do not silently renumber or rewrite operator checks.

### Step 6 — Update `CLAUDE.md`

The harness's root `CLAUDE.md` typically has a primitives table. Add a reference to the WIP ledger in the Memory Protocol row.

1. Read the harness's root `CLAUDE.md`.
2. Search for a markdown table row referencing "Memory Protocol". If found, check whether it already mentions `wip-ledger.md`. If so, skip.
3. If not, update the "Enforced By" cell of that row to append ` + @.claude/rules/wip-ledger.md` (preserving whatever the row already contains).
4. If the harness does not use the table structure or has drifted significantly, present the situation and ask where to record the reference — do not force a structure.

### Step 7 — Log the application

Append an entry to the harness's patches-applied log. If no such log exists, create `.claude/memory/patches-applied.md`. The entry should record:

- Patch short-name: `wip-ledger`
- Patch date: `2026-04-13`
- Date applied: (today's date)
- Files modified: the list of files actually changed
- Any drift or conflicts the receiving Claude encountered and how they were resolved

### Step 8 — Verify

1. Re-read each modified file to confirm changes are present and well-formed.
2. Verify `.claude/rules/wip-ledger.md` exists and is complete.
3. Grep `<harness>/hooks/scripts/session-start.sh` for `WIP_LEDGER` — must match.
4. Grep `<harness>/.claude/commands/health-check.md` for `WIP ledger rule present` — must match.
5. Run `/health-check` from inside the harness. The new M6 check should pass, M7 should pass if no stale ledger exists, and the total count should be 38.
6. Report to the user: which files were modified, which sections were added, whether any conflicts were encountered, and where the application was logged.

## Idempotency contract

Running this patch a second time must be safe. The receiving Claude must:
- Check `patches-applied.md` for a prior `wip-ledger` entry before doing anything
- Check each target file for existing WIP ledger references before inserting
- Prefer "already applied, skipping" over any action when evidence of prior application exists

## What this patch does NOT do

- It does not modify the harness's `harness-config.json`
- It does not touch the meta-harness plugin
- It does not retroactively create a WIP ledger for tasks already in progress — the ledger is a going-forward discipline
- It does not change how existing tasks are tracked (todo lists, plans) — the ledger is a distinct concept for interruption recovery only
- It does not apply any *other* corrective patches; only this one

## Appendix A — Contents of `.claude/rules/wip-ledger.md`

Write this file verbatim (no edits):

```markdown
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

`.claude/memory/wip.json`

Exactly one active ledger may exist at a time. When a task completes, the ledger must be archived (see "Closing the Ledger" below). The format is:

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
    }
  ],
  "next_action": "Complete cross-reference for signatures 100-247, then move to step 4",
  "resumption_notes": "Registry is at .claude/memory/registry.json — already loaded and verified.",
  "abort_conditions": [
    "Registry file missing or modified since started_at"
  ]
}

### Required fields

`task_id`, `task_description`, `started_at`, `last_updated`, `status`, `current_step`, `next_action`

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
3. **Before a step with significant side effects or cost** — mark the upcoming step `in_progress` *before* starting it
4. **On pause** — flip `status` to `paused` and record why in `resumption_notes`
5. **On completion** — set `status: completed` and archive

Do not update the ledger more than once per step in normal operation. The goal is "if we die right now, the next session can pick up" — not "every intermediate thought is recorded."

## Resumption Protocol

When SessionStart surfaces a ledger with `status: in_progress` or `status: interrupted`:

1. **Stop and read the full ledger before doing anything else.**
2. **Verify abort conditions.** Check each entry in `abort_conditions`. If any hold, the ledger is no longer safe to resume — declare this to the user and ask.
3. **Verify artifacts exist.** For each completed step, check that its referenced artifacts still exist and are readable.
4. **Summarize to the user.** Report: task description, which steps are done, which step was in progress, what `next_action` says. Wait for explicit go-ahead before resuming.
5. **Resume from `next_action`, not from memory.** Do not trust any conversational context from the prior session. Re-read the referenced artifacts.

If the ledger has `status: paused`, resumption is the user's call.

## Closing the Ledger

When a task completes successfully:

1. Set `status: completed`, update `last_updated`
2. Move the ledger from `.claude/memory/wip.json` to `.claude/memory/wip/archive/<task_id>-<YYYYMMDD>.json`
3. Clean up ephemeral step artifacts that are no longer needed
4. Leave `.claude/memory/wip.json` absent — its absence is the signal that there is no active task

When a task is abandoned: set `status: abandoned`, add `abandon_reason`, archive. Do not delete step artifacts silently.

## What the Ledger Is Not

- **Not a task list.** In-session task tracking is ephemeral; the ledger is strictly for work whose state must survive interruption.
- **Not a log.** Logs are append-only history in `.claude/memory/logs/`; the ledger is curated state.
- **Not a replacement for files.** Substantive output lives in its own file; the ledger only points to it.
- **Not required for every task.** Over-use creates noise.

## Relationship to Other Primitives

- **Context Contract** — the ledger is a Tier 1 file when it exists. SessionStart loads it before anything else.
- **Memory Protocol** — the ledger sits alongside `session-summary.md` but has a distinct purpose: session-summary is "what has the system been doing across sessions," the ledger is "what is the system doing right now."
- **Honesty Protocol** — resumption protocol requires abstention when abort conditions hold or artifacts are missing.
- **Observability** — a stale ledger (last_updated > 24h, status still in_progress) is evidence of an unrecovered interruption and should be flagged by health-check.
```

> Note to the receiving Claude: the JSON example above is rendered as plain text intentionally, so it does not interfere with this patch file's own code fences. When writing the actual `.claude/rules/wip-ledger.md`, wrap the JSON example in a `json` fenced code block for readability.

## Appendix B — session-start hook block

Insert this block before the hot-tier memory load. It assumes bash and jq are available. If the harness's hook is in another language, translate the logic faithfully per Step 4.

```bash
WIP_LEDGER="${MEMORY_DIR}/wip.json"

# Surface active WIP ledger (interruption recovery)
# If wip.json exists with status in_progress or interrupted, a prior session
# did not close cleanly. The receiving Claude must follow the resumption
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
```

## Appendix C — health-check additions

Append these two checks to the Memory Protocol section of the harness's health-check skill, and update the section header from "5 checks" to "7 checks":

```markdown
- [ ] **M6: WIP ledger rule present** — `.claude/rules/wip-ledger.md` exists. If absent, the harness predates the WIP ledger primitive and should be backported via the `2026-04-13-wip-ledger` patch.
- [ ] **M7: WIP ledger not stale** — If `.claude/memory/wip.json` exists, its `status` must not be `in_progress` or `interrupted` with a `last_updated` older than 24 hours. A stale active ledger is evidence of an unrecovered interruption — the user should be told and asked whether to resume, archive, or abandon. Ledgers with `status` of `completed` or `abandoned` must have been archived to `.claude/memory/wip/archive/`; if present at the active path, this is a fail.
```
