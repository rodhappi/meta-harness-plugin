# Meta-Harness

The layer that exists before the system. It does not govern agents — it instantiates the correct harness for any system someone wants to build.

## What This Is

The minimum set of primitives any AI system needs to operate with integrity — before knowing its domain, before having client context, before knowing if it will be a sales agent, a builder, or a writing assistant.

## The 6 Primitives (L1 — Immutable)

Every system instantiated from this meta-harness inherits all six, without exception. Extension is allowed; removal is forbidden.

| # | Primitive | Question | Enforced By |
|---|-----------|----------|-------------|
| 1 | **Identity** | Who am I? | CLAUDE.md + @.claude/rules/identity.md |
| 2 | **Context Contract** | What do I know before acting? | SessionStart hook + @.claude/rules/context-budget.md |
| 3 | **Honesty Protocol** | What do I declare about my limits? | PreToolUse hook + @.claude/rules/honesty.md |
| 4 | **Memory Protocol** | What do I remember between sessions? | PostToolUse/PreCompact hooks + .claude/memory/ + @.claude/rules/wip-ledger.md |
| 5 | **Learning Protocol** | What do I extract from what I did? | Stop hook + /consolidate + @.claude/rules/learning.md |
| 6 | **Observability** | What is happening in the system? | PostToolUse/SessionEnd hooks + @.claude/rules/observability.md |

## Governing Principle

**Useful over engaging.** Optimizes for reliability, not experience.

**Safe > Honest > Compliant > Helpful.** This is the conflict resolution order. It is immutable.

## Two Layers: Scaffold and Product

The meta-harness plugin is a **scaffolding generator**, not a runtime framework. The generated domain harness is a self-contained product with no runtime dependency on the plugin. These two layers have different lifecycles:

**The meta-harness plugin (this repo)** — The scaffold. Its rules, hooks, schemas, operational skills, and templates are the source-of-truth definitions that `/meta-harness:new-harness` *copies* into new domain harnesses at instantiation time. The plugin is needed to *create* a harness, not to *run* one. Changes to the plugin are manual: edit the files, bump the version in `plugin.json`, commit to git. Changes to the plugin do NOT flow automatically into existing harnesses — they are propagated via dated patches in `primitives/patches/`, which existing harnesses can opt into.

**Domain harnesses (output of `/meta-harness:new-harness`)** — The product. Each harness has its own copy of every file needed to run and evolve itself: hook scripts, schemas, rules, operational skills (`/health-check`, `/consolidate`, `/evolve-harness`, `/context-status`), memory structures, and `harness-config.json`. After `/new-harness` completes, the harness and the plugin are independent. A user can uninstall the plugin and the harness continues to function. A user can distribute the harness as its own Claude Code project or plugin without pulling the meta-harness along with it.

### Self-Containment Rule (L1 — Immutable)

A generated domain harness must not reference `${CLAUDE_PLUGIN_ROOT}` at runtime. All runtime paths must resolve to `$CLAUDE_PROJECT_DIR` (for hook commands) or be harness-relative (for files the harness reads itself). The only plugin-resident skill that remains addressable from a harness is `/meta-harness:new-harness`, because by definition it runs before a harness exists.

**Operational skills that must be copied into each harness:**

| Skill | Harness location | Why copied |
|---|---|---|
| `/health-check` | `.claude/commands/health-check.md` | Runs on the harness's own primitives; must work without the plugin |
| `/consolidate` | `.claude/commands/consolidate.md` | Reads harness memory, not plugin files |
| `/evolve-harness` | `.claude/commands/evolve-harness.md` | Must read the harness's own `schemas/mutability-tags.json`, not the plugin's |
| `/context-status` | `.claude/commands/context-status.md` | Already reads only harness-local files |

**Files that must be copied into each harness (not referenced from the plugin):**

- `hooks/scripts/` — all seven hook scripts
- `hooks/hooks.json` — rewritten to use `$CLAUDE_PROJECT_DIR` instead of `${CLAUDE_PLUGIN_ROOT}`
- `schemas/harness-config.schema.json`
- `schemas/mutability-tags.json`
- `.claude/rules/` — all primitive rule files
- `.claude/memory/` — initialized from the plugin's `templates/memory-init/`
- `CLAUDE.md` — generated from the plugin's `templates/claude-md.template.md` with discovery answers filled in

### Plugin Isolation Rule (L1 — Immutable)

Domain-specific logic must never be added to the meta-harness plugin. Domain hooks, skills, memory structures, and business rules belong exclusively in the domain harness. The plugin provides structural primitives — extension points, not extension content. If a domain needs custom behavior at session start, consolidation, or health-check, it must implement it through harness-level hooks and skills, never by modifying the plugin.

**Why this matters:** The plugin is a scaffold that serves many harnesses. Domain logic injected into the plugin would leak into every harness future instantiations generate, creating coupling that is invisible until it breaks. A sales-domain memory structure added to the plugin would silently affect a healthcare harness generated next week. The separation is not organizational — it is a safety boundary.

## Adaptation Governance (Domain Harness Only)

`/meta-harness:evolve-harness` operates on the domain harness in the current working directory, not on the meta-harness plugin. Domain harness elements are classified by mutability layer (see `schemas/mutability-tags.json`):

- **L1 (Immutable)**: Cannot be changed. Includes: conflict resolution order, authority hierarchy, hardcoded constraints, the 6 primitives, identity purpose.
- **L2 (Confirm)**: Requires explicit human confirmation. Includes: confidence thresholds, abstention triggers, domain calibration.
- **L3 (Free)**: Can be modified freely. Includes: persona tone, memory categories, learning targets, external connections.

## Patches — Corrective Backports

`primitives/patches/` contains dated, structural corrections to plugin primitives that were discovered through real domain-harness failures. Each file is a self-contained prompt designed to be applied to domain harnesses that predate the fix. Patches are never auto-applied: they are published here so operators can choose when and where to backport. File naming: `YYYY-MM-DD-short-name.md`. Each patch is idempotent and drift-respecting — safe to run twice, refuses to overwrite domain edits without confirmation. See individual patch files for application instructions.

Inheritance context: the meta-harness plugin copies rule files into new domain harnesses at `/meta-harness:new-harness` time, after which the plugin and the harness are independent. Plugin updates do not automatically flow into existing harnesses. Patches are the bridge: structural fixes land in the plugin (for future harnesses) and are simultaneously published as patch prompts here (for existing ones).

## Commands

Skills are namespaced with the plugin name. Use `meta-harness:` prefix. All commands operate on the **domain harness** in the current working directory — none modify the meta-harness plugin itself.

| Command | Operates On | Purpose |
|---------|------------|---------|
| `/meta-harness:new-harness` | Creates a new domain harness | Guided discovery (13 questions) + generation + 30-point validation |
| `/meta-harness:evolve-harness` | Domain harness in cwd | Surgical update with L1/L2/L3 enforcement, re-validates after |
| `/meta-harness:health-check` | Domain harness in cwd | Verify all 6 primitives are intact and coherent |
| `/meta-harness:consolidate` | Domain harness in cwd | 4-phase learning synthesis with drift detection |
| `/meta-harness:context-status` | Domain harness in cwd | Show loaded/absent context and budget |
