---
date: 2026-04-13
short-name: plugin-decoupling
originating-incident: A domain harness (plumita) was discovered to have hooks.json commands still referencing ${CLAUDE_PLUGIN_ROOT}/hooks/scripts/*.sh, with no harness-local hook scripts. The harness had a silent runtime dependency on the meta-harness plugin being installed. Investigation revealed the same pattern across every harness generated before this date — they were missing copied hook scripts, schemas (harness-config.schema.json, mutability-tags.json), operational commands (health-check, consolidate, evolve-harness, context-status), and their hooks.json still used plugin-root variables instead of project-root variables. This contradicted the stated design of the meta-harness as a scaffold (Model A) and made every harness non-portable — unable to be distributed independently, unable to run if the plugin was uninstalled.
targets:
  - hooks/scripts/*.sh (copy from plugin)
  - hooks/hooks.json (rewrite ${CLAUDE_PLUGIN_ROOT} → $CLAUDE_PROJECT_DIR)
  - schemas/harness-config.schema.json (copy from plugin)
  - schemas/mutability-tags.json (copy from plugin)
  - .claude/commands/health-check.md (copy from plugin skills)
  - .claude/commands/consolidate.md (copy from plugin skills)
  - .claude/commands/evolve-harness.md (copy from plugin skills)
  - .claude/commands/context-status.md (copy from plugin skills)
  - .claude/memory/patches-applied.md (create if absent, log application)
idempotent: yes
applies-to: Any domain harness created from the meta-harness plugin before 2026-04-13, or any harness where grep for CLAUDE_PLUGIN_ROOT in hooks/hooks.json, .claude/commands/, or schemas/ returns a match
---

# Patch: Plugin Decoupling — Migrate to Self-Contained Layout

## What this patch adds

This patch migrates an existing domain harness from the **coupled layout** (runtime dependency on the meta-harness plugin via `${CLAUDE_PLUGIN_ROOT}`) to the **self-contained layout** (Model A) required by constitution principle 6 (Self-Containment After Instantiation). After successful application, the harness will run and manage itself without the plugin being installed.

**Concretely, the patch:**

1. Copies all seven hook scripts from `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/` into `<harness>/hooks/scripts/`
2. Rewrites `<harness>/hooks/hooks.json` so every `command` field uses `$CLAUDE_PROJECT_DIR` instead of `${CLAUDE_PLUGIN_ROOT}`
3. Copies `harness-config.schema.json` and `mutability-tags.json` from the plugin's `schemas/` into `<harness>/schemas/`
4. Copies the four operational skills (`health-check`, `consolidate`, `evolve-harness`, `context-status`) into `<harness>/.claude/commands/` as project-local slash commands
5. Rewrites any `${CLAUDE_PLUGIN_ROOT}` references inside copied files (specifically in `evolve-harness.md`) to `$CLAUDE_PROJECT_DIR`
6. Creates or updates `.claude/memory/patches-applied.md` with a log entry

This patch is a prompt. A receiving Claude, running inside a domain harness that predates 2026-04-13 (or any harness that still has plugin-root references), should read this file and apply the changes below to the harness's own files. The patch is idempotent and drift-respecting: it checks for prior application, verifies each copy before proceeding, and never overwrites files the harness operator has intentionally edited.

## Why this patch is non-trivial

Unlike smaller patches that update a single rule file, this one touches the runtime structure of the harness. If it fails partway through, the harness could end up in an inconsistent state — some hook scripts copied but hooks.json still pointing at the plugin, or schemas copied but commands missing. The instructions below are designed to be **atomic per step and verifiable after each step**. The receiving Claude must not continue past a failed verification.

## Prerequisites

Before applying this patch, the receiving Claude must verify:

1. **The meta-harness plugin is currently installed and accessible.** This patch needs to read source files from `${CLAUDE_PLUGIN_ROOT}`. If the plugin is not installed, you cannot apply this patch — you would have nothing to copy from. Report this to the user and ask them to install the plugin temporarily so the patch can run. After application completes, they can uninstall the plugin if they wish — that is the whole point of self-containment.
2. **The plugin version is 2026-04-13 or later.** Read `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json` and check the version. Older plugin versions do not contain the self-contained source files (notably, `.claude/rules/wip-ledger.md` and the updated `session-start.sh` with WIP surfacing). If the plugin version is older, warn the user and ask whether to proceed with an earlier baseline — in most cases they should update the plugin first.
3. **You are inside a domain harness, not the plugin itself.** Check: `CLAUDE.md` exists at the harness root AND `.claude-plugin/plugin.json` does NOT exist at the same root AND `primitives/constitution.md` does NOT exist at the same root. If any of those conditions fail, you are probably inside the plugin repo — stop and report to the user.

## Instructions for the receiving Claude

### Step 0 — Confirm scope and announce the plan

1. Read the harness's `harness-config.json` (if present) and note `meta.created` and `meta.plugin_version` (if either exists). Include them in your scope report to the user.
2. Check `.claude/memory/patches-applied.md` for a prior entry with short-name `plugin-decoupling`. If found, report "already applied, skipping" and exit without modifying anything.
3. Verify the prerequisites above. If any fail, stop and report.
4. **Present the full plan to the user** before touching any file. The user must see: which hook scripts will be copied, which files will be rewritten, where schemas will go, which operational commands will be added, and whether any existing harness files will be overwritten or merged. **Wait for explicit approval before proceeding to Step 1.**

### Step 1 — Detect the coupling state

Before doing anything, characterize the current coupling. This determines how much work the patch actually needs to do and helps detect partial prior applications.

Check each of the following and record the result:

1. **Does `<harness>/hooks/hooks.json` exist?** If yes, grep it for `CLAUDE_PLUGIN_ROOT`. If the grep matches, the harness is coupled at the hook layer (expected case).
2. **Does `<harness>/hooks/scripts/` exist?** If yes, list its contents. If all seven plugin hook scripts are already present AND executable, skip to Step 3 (the rewrite) — no copy needed.
3. **Does `<harness>/schemas/` exist?** If yes, check for `harness-config.schema.json` and `mutability-tags.json`. If both are present, skip Step 4.
4. **Does `<harness>/.claude/commands/` exist?** If yes, check for `health-check.md`, `consolidate.md`, `evolve-harness.md`, `context-status.md`. For each that is present, note that Step 5 should skip it.

Report this state to the user before editing. They should see a summary like: "Harness has coupled hooks.json, no local hook scripts, no schemas, no operational commands. This patch will copy 7 hook scripts, rewrite hooks.json, copy 2 schemas, and copy 4 operational commands. 14 files will be created, 1 will be rewritten."

### Step 2 — Copy hook scripts

For each of the following seven scripts, read from the plugin and write to the harness:

- `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/session-start.sh` → `<harness>/hooks/scripts/session-start.sh`
- `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/pre-tool-check.sh` → `<harness>/hooks/scripts/pre-tool-check.sh`
- `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/post-tool-log.sh` → `<harness>/hooks/scripts/post-tool-log.sh`
- `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/pre-compact-save.sh` → `<harness>/hooks/scripts/pre-compact-save.sh`
- `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/on-stop-stage.sh` → `<harness>/hooks/scripts/on-stop-stage.sh`
- `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/session-end-metrics.sh` → `<harness>/hooks/scripts/session-end-metrics.sh`
- `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/on-tool-failure.sh` → `<harness>/hooks/scripts/on-tool-failure.sh`

Create the `<harness>/hooks/scripts/` directory if it does not already exist. If a script already exists at the destination AND its contents differ from the plugin source, **do not overwrite**. Present the diff to the user and ask whether to replace, skip, or merge. Silent overwrite would destroy intentional harness-level customizations.

After copying each script, ensure it is executable:

```bash
chmod +x "<harness>/hooks/scripts/<script-name>.sh"
```

**Verification:** After this step, list `<harness>/hooks/scripts/` and confirm all seven scripts are present and executable. If any is missing or not executable, stop and report — do not proceed to Step 3.

### Step 3 — Rewrite hooks.json

Read `<harness>/hooks/hooks.json` as text. For each line containing `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/`, replace `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/` with `"$CLAUDE_PROJECT_DIR"/hooks/scripts/` — note the surrounding double quotes on `$CLAUDE_PROJECT_DIR` to handle paths containing spaces. Keep the filename and any other parts of the command line unchanged. Keep every other field (`matcher`, `type`, `timeout`, `async`, `statusMessage`) untouched.

**Example rewrite:**

Before:
```json
"command": "${CLAUDE_PLUGIN_ROOT}/hooks/scripts/session-start.sh"
```

After:
```json
"command": "\"$CLAUDE_PROJECT_DIR\"/hooks/scripts/session-start.sh"
```

**If the harness's `hooks/hooks.json` does not exist at all**, the harness was relying entirely on the plugin's registration. In that case, read `${CLAUDE_PLUGIN_ROOT}/hooks/hooks.json` as the template, apply the same rewrite rule to every command, and write the result to `<harness>/hooks/hooks.json`. Do this even if it means creating `<harness>/hooks/` for the first time.

**If the harness has a `hooks/hooks.json` with drift** — entries the plugin's version does not have, or entries the harness operator has customized — do NOT overwrite. Present the situation to the user and ask how to proceed. The safe default is to rewrite only the `command` fields that contain `${CLAUDE_PLUGIN_ROOT}` and leave everything else untouched.

**Verification:** After writing, grep the resulting `hooks.json` for `CLAUDE_PLUGIN_ROOT`. Zero matches expected. If any remain, stop and report — the rewrite failed.

### Step 4 — Copy schemas

Read from the plugin and write to the harness:

- `${CLAUDE_PLUGIN_ROOT}/schemas/harness-config.schema.json` → `<harness>/schemas/harness-config.schema.json`
- `${CLAUDE_PLUGIN_ROOT}/schemas/mutability-tags.json` → `<harness>/schemas/mutability-tags.json`

Create the `<harness>/schemas/` directory if it does not exist. If a schema already exists at the destination with different contents, show the diff and ask the user before replacing — the harness may have customized the mutability classification.

**Verification:** Both files must exist in `<harness>/schemas/` after this step. Parse `mutability-tags.json` as JSON to confirm it is valid.

### Step 5 — Copy operational commands

The four operational skills from the plugin become project-local Claude Code commands inside the harness. They live at `<harness>/.claude/commands/` and are invoked without a prefix (`/health-check`, `/consolidate`, `/evolve-harness`, `/context-status`).

For each of the four, read the plugin source and write to the harness:

- `${CLAUDE_PLUGIN_ROOT}/skills/health-check/SKILL.md` → `<harness>/.claude/commands/health-check.md`
- `${CLAUDE_PLUGIN_ROOT}/skills/consolidate/SKILL.md` → `<harness>/.claude/commands/consolidate.md`
- `${CLAUDE_PLUGIN_ROOT}/skills/evolve-harness/SKILL.md` → `<harness>/.claude/commands/evolve-harness.md`
- `${CLAUDE_PLUGIN_ROOT}/skills/context-status/SKILL.md` → `<harness>/.claude/commands/context-status.md`

Create `<harness>/.claude/commands/` if it does not exist.

**Adjust the frontmatter.** The plugin's `SKILL.md` files use a plugin-skill frontmatter schema. Project-local commands use a slightly different schema. For each copied file:

1. Keep the `name`, `description`, and `argument-hint` (if present) fields
2. Keep `allowed-tools` (if present)
3. **Remove** any `context: fork` directive — that is plugin-specific and is not meaningful for project-local commands
4. **Keep** `disable-model-invocation` if present

The body of each file (everything below the frontmatter) can be copied unchanged, with the exception of plugin-root references.

**Rewrite `${CLAUDE_PLUGIN_ROOT}` references inside copied bodies.** Only `evolve-harness.md` should have any — specifically the line instructing it to read the mutability schema. Rewrite any occurrence of `${CLAUDE_PLUGIN_ROOT}/schemas/mutability-tags.json` to `$CLAUDE_PROJECT_DIR/schemas/mutability-tags.json`. Apply the same rewrite rule to every occurrence of `${CLAUDE_PLUGIN_ROOT}` in any copied command file.

**Verification:** After writing each file, grep it for `CLAUDE_PLUGIN_ROOT`. Zero matches expected across all four files. If any remain, stop and report. Also confirm all four files exist at their expected paths.

### Step 6 — Create or update patches-applied.md

Read `.claude/memory/patches-applied.md`. If it does not exist, create it with the following header:

```markdown
# Patches Applied

This file records which meta-harness patches have been applied to this harness. Patches are published in the meta-harness plugin at `primitives/patches/` and are never auto-applied — each entry below represents an explicit decision by the harness operator.
```

Append a section for this patch:

```markdown
## plugin-decoupling (2026-04-13)

- **Applied:** <today's date in YYYY-MM-DD format>
- **Plugin version at application time:** <value read from ${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json>
- **Files created:**
  - hooks/scripts/session-start.sh
  - hooks/scripts/pre-tool-check.sh
  - hooks/scripts/post-tool-log.sh
  - hooks/scripts/pre-compact-save.sh
  - hooks/scripts/on-stop-stage.sh
  - hooks/scripts/session-end-metrics.sh
  - hooks/scripts/on-tool-failure.sh
  - schemas/harness-config.schema.json
  - schemas/mutability-tags.json
  - .claude/commands/health-check.md
  - .claude/commands/consolidate.md
  - .claude/commands/evolve-harness.md
  - .claude/commands/context-status.md
- **Files rewritten:**
  - hooks/hooks.json (all command fields rewritten from ${CLAUDE_PLUGIN_ROOT} to $CLAUDE_PROJECT_DIR)
- **Drift or conflicts encountered:** <any notes from steps 2-5, or "none">
- **Outcome:** Harness is now self-contained and no longer has a runtime dependency on the meta-harness plugin. /health-check's SC1-SC4 checks should now pass.
```

Only include the files that were *actually* modified. If a step was skipped because the target already existed with matching content, note that in "Drift or conflicts encountered" and do not list the file under "created" or "rewritten."

### Step 7 — Verify the result

Run the verification queries below and report the results to the user:

1. **Self-containment grep:** Grep for `CLAUDE_PLUGIN_ROOT` across `<harness>/hooks/`, `<harness>/.claude/rules/`, `<harness>/.claude/commands/`, and `<harness>/schemas/`. Expected: zero matches.
2. **Hook script inventory:** List `<harness>/hooks/scripts/`. Expected: seven `.sh` files, all executable.
3. **Hooks.json command paths:** Parse `<harness>/hooks/hooks.json`. For each `command` field, confirm it starts with `"$CLAUDE_PROJECT_DIR"/hooks/scripts/` and the referenced filename exists in the harness.
4. **Schemas present:** Confirm `<harness>/schemas/harness-config.schema.json` and `<harness>/schemas/mutability-tags.json` exist and are valid JSON.
5. **Operational commands present:** Confirm all four files under `<harness>/.claude/commands/`.
6. **If the harness has `/health-check` available** (now that it was just copied in): run it. The 4 Self-Containment checks (SC1-SC4) should pass. If any fail, report which ones and do not declare the patch complete.

Report to the user a concise summary: files created, files rewritten, verification results, and whether the harness is now self-contained.

### Step 8 — Advise next steps

Tell the user:

- The harness is now self-contained and can run without the meta-harness plugin being installed. They can verify this by uninstalling the plugin (if they want) and confirming the harness still functions.
- The harness's operational commands are now `/health-check`, `/consolidate`, `/evolve-harness`, `/context-status` — unnamespaced, invoked from inside the harness. The old `/meta-harness:*` equivalents still work from within Claude Code but now resolve to the plugin version, not the harness's local copy. Prefer the unnamespaced versions inside the harness.
- If the plugin publishes additional patches (e.g., `2026-04-13-wip-ledger.md`), they can now be applied cleanly because the harness has its own hook scripts and commands to edit.

## Idempotency contract

Running this patch a second time must be safe. The receiving Claude must:

1. Check `.claude/memory/patches-applied.md` for a prior `plugin-decoupling` entry before doing anything. If found, report "already applied" and exit.
2. In each copy step, check whether the destination file already exists and matches the source. If it matches, skip (do not re-copy, do not report as modified).
3. In the rewrite step, check whether `hooks.json` already uses `$CLAUDE_PROJECT_DIR` exclusively. If so, skip.
4. Prefer "already in target state, skipping" over any action when the target state is detected.

## What this patch does NOT do

- It does not modify `harness-config.json`. The harness's discovery answers are preserved exactly.
- It does not modify `CLAUDE.md` (other patches handle that; this one is concerned with runtime file layout).
- It does not modify `.claude/rules/` files (other patches handle rule updates).
- It does not touch the meta-harness plugin. It reads from the plugin's source files but never writes to them.
- It does not apply any *other* corrective patches. Each patch is independent. Notably, `2026-04-13-wip-ledger.md` exists as a separate patch and should be applied after this one if the harness needs WIP ledger support.

## Relationship to other patches

This patch is a **structural prerequisite** for several other patches that assume the harness has its own hook scripts and operational commands. Specifically:

- `2026-04-13-wip-ledger.md` — requires `hooks/scripts/session-start.sh` to exist inside the harness so it can be edited to add WIP ledger surfacing. **Apply `plugin-decoupling` first, then `wip-ledger`.**
- Any future patch that targets hook scripts or operational commands — same reasoning.

The receiving Claude should check `patches-applied.md` before applying any patch from 2026-04-13 or later. If `plugin-decoupling` has not been applied yet, apply it first.

## Why a patch, not a `/new-harness` rerun

The obvious alternative to this patch would be "regenerate the harness from scratch with the updated `/new-harness`." That is not acceptable because:

1. **Discovery answers would need to be re-entered.** A harness that has been running for weeks or months has drifted from its original discovery answers — memory has accumulated, config has been evolved, domain skills have been added. Regenerating would discard all of that.
2. **Memory would be lost.** `.claude/memory/session-summary.md`, topic files, checkpoints, logs — none of this would survive a regeneration.
3. **Domain customizations would be lost.** Any skills, hooks, rules, or MCP configs the harness operator added on top of the meta-harness primitives would be discarded.

This patch is surgical: it adds the files that should have been there from the start and rewrites the two or three references that should have been rewritten at instantiation time. Everything else the harness has accumulated remains untouched.
