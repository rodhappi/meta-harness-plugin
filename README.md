# Meta-Harness — Claude Code Plugin

A Claude Code plugin that provides the structural foundation any AI system needs to operate with integrity. Install it, run `/meta-harness:new-harness`, answer 13 questions about your domain, and get a fully configured system with hallucination prevention, memory management, learning governance, and observability — all inherited, all enforced, all structural.

## Why This Exists

Most AI systems fail in predictable ways: they hallucinate when they lack knowledge, they drift from their purpose over long sessions, they learn the wrong lessons from user feedback, and their guardrails can be prompt-injected away.

These failures share a root cause: **governance is instructional, not structural.** Telling a model "be honest" is an instruction. Gating every tool call through an external confidence check is a structure. Instructions can be forgotten, reasoned around, or compressed away. Structures cannot.

The meta-harness solves this by providing 6 structural primitives — enforced through Claude Code's native mechanisms (hooks, rules, skills, subagents) — that every domain system inherits without exception. You build your sales agent, research assistant, or code reviewer on top of these guarantees. You don't have to think about hallucination prevention or identity drift. It's already done.

## What It Provides

### The 6 Primitives

Every system instantiated from the meta-harness inherits all six. Extension is allowed; removal is forbidden.

| Primitive | Question It Answers | How It's Enforced |
|-----------|--------------------|--------------------|
| **Identity** | Who am I? | `CLAUDE.md` + `rules/identity.md` — character-driven (virtue ethics), not rule-driven |
| **Context Contract** | What do I know before acting? | `SessionStart` hook — loads context, verifies completeness, declares absences |
| **Honesty Protocol** | What do I declare about my limits? | `PreToolUse` hook — confidence gate before every tool call, 5 types of not-knowing |
| **Memory Protocol** | What do I remember between sessions? | `PreCompact` hook + file-based hot/warm/cold tiers + WIP ledger — assumes interruption by default, survives both compaction and API failures |
| **Learning Protocol** | What do I extract from what I did? | `Stop` hook + `/consolidate` — stages signals during sessions, consolidates between them |
| **Observability** | What is happening in the system? | `PostToolUse` + `SessionEnd` hooks — loop detection, metrics, external governance |

### What the Domain Builder Gets for Free

| Concern | Structural Mechanism |
|---------|---------------------|
| **Hallucination** | PreToolUse hook gates every tool call on confidence. Absence declarations prevent speculation on missing info. Five distinct types of not-knowing with calibrated language. |
| **Laziness** | Character-driven identity (intellectual rigor as a functional virtue). Anti-epistemic cowardice rule. Conflict resolution: honest > helpful. Loop detection. |
| **Memory loss** | Hot/warm/cold tiers. PreCompact safety net persists state before compression. Assume-interruption principle. |
| **Identity drift** | CLAUDE.md survives compaction (re-read from disk). Drift-checker subagent validates learnings against identity. |
| **Governance bypass** | Hooks are shell scripts outside the reasoning loop. They fire whether the model wants them to or not. |
| **Guarantee removal** | `/evolve-harness` enforces layered mutability — L1 elements are immutable, L2 requires confirmation, L3 is free. |
| **Interruption loss** | WIP ledger doctrine: multi-step tasks persist progress to `.claude/memory/wip.json` after each step. API failures and crashes do not lose in-flight state. |

### Two Layers: Scaffold and Product

The meta-harness is a **scaffolding generator**, not a runtime framework. A generated domain harness is a self-contained Claude Code project that runs without the plugin being installed. Understanding this distinction is important:

| | Meta-Harness Plugin (this repo) | Domain Harness (output of `/meta-harness:new-harness`) |
|---|---|---|
| **What it is** | The scaffold. Source-of-truth templates, rules, hooks, schemas, operational skills. | The product. A self-contained Claude Code project with its own copies of everything it needs. |
| **When it matters** | Needed to *create* a harness. | Needed to *run* a harness. |
| **Runtime dependency** | None — the harness has no reference to `${CLAUDE_PLUGIN_ROOT}`. | N/A — the harness IS the runtime. |
| **How it changes** | Manually: edit files, bump version, git commit. | Via `/evolve-harness` (copied into the harness) with L1/L2/L3 enforcement. |
| **How updates propagate** | Via dated patches in `primitives/patches/` that operators opt into. | Via `/evolve-harness` for config changes, or by applying patches for structural upgrades. |
| **Who changes it** | The meta-harness maintainer. | The domain harness operator. |

**A generated harness can be distributed as its own Claude Code project or plugin.** Because it has no runtime reference to `${CLAUDE_PLUGIN_ROOT}`, a user can clone the harness, uninstall the meta-harness plugin entirely, and the harness continues to function. Hooks fire, rules load, and `/health-check`, `/consolidate`, `/evolve-harness`, and `/context-status` all run from the harness's own `.claude/commands/` directory.

The only plugin-resident skill that remains addressable after instantiation is `/meta-harness:new-harness` — by definition, it runs *before* a harness exists.

**Plugin updates do not automatically reach existing harnesses.** This is intentional: it preserves each harness's ability to drift deliberately and to be distributed independently. When the plugin publishes a structural correction, it does so as a dated patch in `primitives/patches/`. Operators choose when and where to backport each patch. See "Patches" below.

### Patches — Corrective Backports

`primitives/patches/` contains dated, structural corrections to plugin primitives that were discovered through real domain-harness failures. Each file is a self-contained prompt designed to be applied to harnesses that predate the fix. Patches are never auto-applied — they are published so operators can choose when and where to backport.

**How to apply a patch to a harness:**

1. Open Claude Code in the harness's working directory
2. Ask Claude to read the patch file and apply it (e.g., `Apply the patch at /path/to/meta-harness-plugin/primitives/patches/2026-04-13-plugin-decoupling.md to this harness. Read the patch in full and follow its instructions exactly — confirm scope first, check for prior application, and wait for my approval before editing any files.`)
3. Claude will check the harness's `.claude/memory/patches-applied.md` for prior application, confirm scope, and only edit files with your explicit approval
4. Each patch is idempotent: running it a second time is a no-op

### Adaptation Governance (Domain Harness)

`/evolve-harness` modifies the domain harness in your working directory — never the plugin. This command lives inside the harness at `.claude/commands/evolve-harness.md`, copied there by `/meta-harness:new-harness` at instantiation time. Domain harness elements are classified by mutability:

- **L1 (Immutable)** — Conflict resolution order (`Safe > Honest > Compliant > Helpful`), authority hierarchy, hardcoded constraints, the 6 primitives, identity purpose. Cannot be changed by `/meta-harness:evolve-harness` under any circumstance.
- **L2 (Confirm)** — Confidence thresholds, abstention triggers, Goodhart's Law guards, domain calibration. Requires explicit human confirmation to change.
- **L3 (Free)** — Persona tone, memory categories, learning targets, external connections. Freely modifiable.

## Installation

### Prerequisites

- [Claude Code](https://docs.anthropic.com/en/docs/claude-code) 1.0.33+ (`claude --version` to check)
- `jq` available on your system (used by hook scripts)

### Option 1: Load Directly (Development / Testing)

Use the `--plugin-dir` flag to load the plugin for a single session:

```bash
claude --plugin-dir /path/to/meta-harness-plugin
```

Load alongside other plugins:

```bash
claude --plugin-dir ./meta-harness-plugin --plugin-dir ./another-plugin
```

This is the simplest approach — no installation needed. The plugin is active for that session only.

### Option 2: Install from GitHub (Recommended)

Add the marketplace from GitHub and install:

```bash
# Step 1: Add the marketplace (format: <owner>/<repo>)
claude plugin marketplace add rodhappi/meta-harness-plugin
# Registers as "rodhappi-plugins" (name from .claude-plugin/marketplace.json)

# Step 2: Install the plugin (format: <plugin>@<marketplace>)
claude plugin install meta-harness@rodhappi-plugins

# With a specific scope:
claude plugin install meta-harness@rodhappi-plugins --scope project   # shared via git
claude plugin install meta-harness@rodhappi-plugins --scope local     # gitignored
claude plugin install meta-harness@rodhappi-plugins --scope user      # all projects (default)
```

To update later:

```bash
claude plugin marketplace update rodhappi-plugins
claude plugin update meta-harness@rodhappi-plugins
```

### Option 3: Register as a Local Marketplace

For local development or testing, register the repo as a local marketplace:

```bash
# Step 1: Add the repo as a local marketplace
claude plugin marketplace add /path/to/meta-harness-plugin
# Registers as "rodhappi-plugins" (name from .claude-plugin/marketplace.json)

# Step 2: Install the plugin (format: <plugin>@<marketplace>)
claude plugin install meta-harness@rodhappi-plugins

# With a specific scope:
claude plugin install meta-harness@rodhappi-plugins --scope project   # shared via git
claude plugin install meta-harness@rodhappi-plugins --scope local     # gitignored
claude plugin install meta-harness@rodhappi-plugins --scope user      # all projects (default)
```

| Scope | Settings file | Use case |
|-------|--------------|----------|
| `user` | `~/.claude/settings.json` | Personal, all projects (default) |
| `project` | `.claude/settings.json` | Team, shared via version control |
| `local` | `.claude/settings.local.json` | Project-specific, gitignored |

### Validate

Before installing, you can validate the plugin manifest:

```bash
claude plugin validate /path/to/meta-harness-plugin
```

### Manage

```bash
claude plugin list                                    # List installed plugins
claude plugin enable meta-harness@rodhappi-plugins    # Enable
claude plugin disable meta-harness@rodhappi-plugins   # Disable (keeps installed)
claude plugin update meta-harness@rodhappi-plugins    # Update to latest version
claude plugin uninstall meta-harness@rodhappi-plugins # Remove completely
```

Scope can be specified for any command: `--scope user`, `--scope project`, `--scope local`.

Or use `/plugin` or `/plugins` interactively inside a Claude Code session (press `Space` to toggle, `I` to install).

> **Caching note:** Marketplace plugins are cached at `~/.claude/plugins/cache`. If you change plugin code but don't bump the version in `plugin.json`, existing users won't see the changes. Always bump the version before distributing updates.

### Option 4: Dev-Mode Symlink (Live-Reload While Iterating)

If you are actively editing the plugin and want every change to be live in your running Claude Code session without reinstalling, replace the cached copy with a symlink that points at your source repo.

**Why this is needed:** Claude Code copies `directory`-sourced plugins into `~/.claude/plugins/cache/{marketplace}/{plugin}/{version}/` at install time. The runtime resolves `${CLAUDE_PLUGIN_ROOT}` to that cache path, not your source. Editing the source has no effect on a running session — or any future session — until the cache is refreshed. For iterative development on hooks, skills, or rules, that round-trip is painful. Symlinking collapses the cache and the source into the same directory so every edit is live.

```bash
# Meta-harness plugin (adjust the source path to your checkout location)
rm -rf ~/.claude/plugins/cache/rodhappi-plugins/meta-harness/0.1.1
ln -s /path/to/meta-harness-plugin \
      ~/.claude/plugins/cache/rodhappi-plugins/meta-harness/0.1.1
```

Verify the symlink:

```bash
ls -la ~/.claude/plugins/cache/rodhappi-plugins/meta-harness/0.1.1
# Should show: 0.1.1 -> /path/to/meta-harness-plugin
```

**Why it works:** Hook scripts are standalone shell files, re-exec'd from disk on every invocation. There is no in-memory cache, no module system, no process restart required. The moment the symlinked file on disk changes, the next hook call runs the new code. No `/plugin` reinstall, no session restart.

**What this does NOT affect:**

- **Releases via git.** Publishing a new version by pushing to the git repo works identically with or without a local symlink. Users installing from git do a normal copy-based install into their own cache — your symlink is invisible to them.
- **Plugin distribution.** The symlink is a local, per-machine convenience. Other developers, CI, or production installs are unaffected.
- **Downstream consumers.** Anyone who installs this plugin from its git source gets a normal fresh copy in their cache, regardless of how you have your cache wired locally.

**What you need to remember:**

- **When you bump the version in `plugin.json` (0.1.1 → 0.1.2),** Claude Code will start looking for a `0.1.2` directory in the cache. Your `0.1.1` symlink becomes an orphan. Re-run the symlink command against the new version path:

  ```bash
  rm -rf ~/.claude/plugins/cache/rodhappi-plugins/meta-harness/0.1.2
  ln -s /path/to/meta-harness-plugin \
        ~/.claude/plugins/cache/rodhappi-plugins/meta-harness/0.1.2
  ```

- **If you ever run `/plugin update` on this marketplace,** Claude Code may `rm -rf` the symlinked directory and replace it with a fresh copy of the source contents. The `rm -rf` removes the symlink itself, not the source repo — so nothing is lost — but you will need to re-create the symlink after the update.

- **This is dev-only.** Do not use symlinks in shared CI, team environments, or production machines. The intended audience is a single developer actively iterating on plugin internals.

**To undo:** delete the symlink and let Claude Code re-populate the cache on next use, or reinstall the plugin via `/plugin`:

```bash
rm ~/.claude/plugins/cache/rodhappi-plugins/meta-harness/0.1.1
# Then either run /plugin from inside Claude Code, or:
claude plugin update meta-harness@rodhappi-plugins
```

### Verify Installation

Start a Claude Code session where the plugin is enabled. You should see one plugin-resident skill:

```
/meta-harness:new-harness       — Create a new domain harness (scaffolds a self-contained project)
```

This is the only command that lives in the plugin and stays plugin-prefixed. Every other operational skill (`/health-check`, `/consolidate`, `/evolve-harness`, `/context-status`) is copied into each generated harness at instantiation time and is invoked without a prefix from inside the harness.

> **Note:** Plugin skills are namespaced. The `meta-harness:` prefix comes from the plugin name in `plugin.json`. If you type `/new-` and press Tab, Claude Code will autocomplete to the full namespaced command.

## Two Ways to Use It

### Option A: Use the Plugin Repo Directly (Plugin Development or Lightweight Use)

Loading the plugin makes its rules and hooks active in whatever Claude Code session you start while inside its directory. This is useful for two things:

1. **Plugin development.** Editing the meta-harness itself. The plugin's own rules, hooks, and skills run against the plugin repo so you can iterate on them.
2. **Lightweight governed work that does not need a domain harness.** Brainstorming, general coding, discussions, analysis — with structural honesty and identity anchoring, but without a domain-specific configuration.

**What's working immediately:**
- **Rules** (identity, honesty, context-budget, wip-ledger, observability, learning) are loaded into every context window. They shape how Claude thinks — calibrated uncertainty, anti-sycophancy, intellectual rigor, anti-epistemic cowardice, interruption recovery.
- **Hooks** fire automatically: loop detection on every tool call, tool call logging, pre-compaction checkpoints, WIP ledger surfacing, learning signal staging, session metrics.
- **CLAUDE.md** sets the identity anchor and conflict resolution order.

Without a `harness-config.json`, the `session-start.sh` hook skips Tier 1 verification and absence declarations (it has nothing to check against), but everything else works.

**This is not the same as building a system.** For a domain-specific system with configured context tiers, calibrated confidence thresholds, memory categories, and learning governance — and that can be distributed independently of the plugin — you create a domain harness with Option B.

### Option B: Create a Domain Harness (Full Configuration, Self-Contained)

For a domain-specific system with configured context tiers, calibrated confidence thresholds, memory categories, and learning governance, run `/meta-harness:new-harness`. This generates a **self-contained Claude Code project** that has no runtime dependency on the meta-harness plugin — you can distribute it, version-control it, or run it on a machine that has never installed the plugin.

**Guided:** Run `/meta-harness:new-harness` and answer 13 questions:

```
/meta-harness:new-harness sales
```

The command copies every file the harness needs for runtime and management into the harness directory: hook scripts, schemas, rule files, operational skills (`/health-check`, `/consolidate`, `/evolve-harness`, `/context-status`), and memory initialization. After generation completes, the harness is independent of the plugin — you can uninstall the plugin and the harness continues to function.

**Manual start from a profile:** Copy a domain profile and use it as a starting point for manual configuration:

```bash
cp templates/domain-profiles/sales.json ./harness-config.json
# Edit to fit your needs
```

Note: the manual approach gives you a `harness-config.json` but does **not** copy hook scripts, schemas, or operational skills into your directory. To get a fully self-contained harness, use the guided command.

### What Is harness-config.json?

It's the file that tells the meta-harness what your specific system cares about. It captures the answers to the 13 discovery questions in a structured format that hooks and skills can read.

```json
{
  "meta": { "name": "my-system", "version": "0.1.0", "domain": "sales" },
  "identity": {
    "purpose": "Help sales teams prepare for meetings",
    "users": "B2B sales reps",
    "persona": { "name": "Scout", "tone": "direct, concise" },
    "hardcoded_constraints": ["Never fabricate company data"]
  },
  "context": {
    "tier1": ["customer-context", "product-catalog"],
    "tier2": ["crm-integration"],
    "external_systems": ["hubspot-crm"]
  },
  "honesty": {
    "domain_risk": "medium",
    "confidence_threshold": 0.7,
    "abstention_triggers": ["Legal advice about contracts"]
  },
  "memory": {
    "topic_categories": ["client-preferences", "objection-patterns"],
    "consolidation_frequency": "weekly"
  },
  "learning": {
    "learn": ["objection handling patterns"],
    "never_learn": ["to skip data verification for speed"]
  }
}
```

**What it enables:** When `harness-config.json` exists, the SessionStart hook verifies that Tier 1 context files are present and declares absences for anything missing. The honesty threshold calibrates how aggressively the system abstains. The learning guards prevent Goodhart drift. Without it, you still get the rules and hooks — but without domain-specific configuration.

**Where it lives:** In the root of your working directory (the project where you run Claude Code).

**Mutability:** Every field has a mutability classification (L1/L2/L3). See `schemas/mutability-tags.json` for the full map. `/evolve-harness` (running from inside the harness) enforces these when modifying the config.

Four ready-to-use profiles are available in `templates/domain-profiles/`: `sales.json`, `development.json`, `writing.json`, `research.json`.

## Full Setup: /meta-harness:new-harness Workflow

### The 13 Discovery Questions

```
/meta-harness:new-harness [domain-name]
```

The questions follow a dependency chain — each answer informs the next:

**Identity (Q1-4)**
1. What is this system's purpose? What problem does it solve?
2. Who will use this system? What is their role and expertise level?
3. What must this system NEVER do, regardless of context?
4. What name, tone, and expertise should this system project?

**Context (Q5-7)**
5. What information must this system always have loaded? (25KB budget)
6. What tools, integrations, or data sources should be available on demand?
7. What external systems does this connect to?

**Honesty (Q8-9)**
8. How costly is a wrong answer in this domain? (low/medium/high)
9. In what specific situations should this system refuse to answer?

**Memory (Q10-11)**
10. What types of information should this system remember between sessions?
11. How often will this system be used?

**Learning (Q12-13)**
12. What should this system get better at over time?
13. What must this system never learn to prioritize?

### Generated Output

After discovery, `/meta-harness:new-harness` generates a complete, self-contained Claude Code project:

```
your-domain-harness/
├── CLAUDE.md                    # Identity anchor with @imports of copied rules
├── harness-config.json          # Full config with mutability tags
├── hooks/
│   ├── hooks.json               # 7 hook handlers, commands use $CLAUDE_PROJECT_DIR
│   └── scripts/                 # 7 hook scripts, copied from the plugin
│       ├── session-start.sh     # Load context, surface WIP ledger, declare absences
│       ├── pre-tool-check.sh    # Confidence gate + loop detection
│       ├── post-tool-log.sh     # Tool call logging
│       ├── pre-compact-save.sh  # Pre-compaction safety net
│       ├── on-stop-stage.sh     # Learning signal staging
│       ├── session-end-metrics.sh  # Session metrics
│       └── on-tool-failure.sh   # Failure logging
├── schemas/
│   ├── harness-config.schema.json  # Schema for config validation
│   └── mutability-tags.json        # L1/L2/L3/L4 classification (read by /evolve-harness)
├── .claude/
│   ├── commands/                # Operational slash commands (copied from plugin)
│   │   ├── health-check.md      # 36-point validation
│   │   ├── consolidate.md       # Learning synthesis
│   │   ├── evolve-harness.md    # L1/L2/L3 adaptation governance
│   │   └── context-status.md    # Context budget monitor
│   ├── rules/                   # 6 primitive rule files (copied from plugin)
│   │   ├── identity.md
│   │   ├── honesty.md
│   │   ├── context-budget.md
│   │   ├── wip-ledger.md
│   │   ├── observability.md
│   │   └── learning.md
│   ├── memory/                  # Initialized memory structure
│   │   ├── session-summary.md   # Hot tier
│   │   ├── topics/              # Warm tier (per discovery answers)
│   │   ├── learnings/           # Staged signals
│   │   ├── checkpoints/         # Pre-compaction snapshots
│   │   ├── logs/                # Tool call logs
│   │   ├── metrics/             # Session metrics
│   │   └── patches-applied.md   # Log of patches opted into
│   └── settings.json            # Domain-appropriate permissions
└── .mcp.json                    # If external systems were declared
```

After generation, grep `CLAUDE_PLUGIN_ROOT` across the harness directory. It must return zero results — this is what "self-contained" means concretely.

### 3. Validate

From inside the harness:

```
/health-check
```

Runs 36 checks (6 primitive categories + self-containment). All must pass.

### 4. Build On Top

Add your domain-specific logic:

- **Skills** — `/prepare-meeting`, `/analyze-competitor`, whatever your domain needs
- **Hooks** — CRM logging, custom validation gates (live alongside the copied primitive hooks in `hooks/scripts/`)
- **Rules** — "Never cold-email without approval", domain-specific constraints (extend the copied primitive rules)
- **MCP servers** — Connect to external systems

All additions extend the copied primitives. Nothing copied in can be removed — it is the structural foundation.

### 5. Maintain

From inside the harness:

```
/consolidate          # Run between sessions — synthesizes learnings, checks for drift
/health-check         # Verify primitives are intact after changes
/evolve-harness       # Modify the harness (L1 protected, L2 confirmed, L3 free)
/context-status       # Check what's loaded, what's absent, budget utilization
```

These commands live in the harness's own `.claude/commands/` directory and run independently of the meta-harness plugin. You can uninstall the plugin and they continue to work.

### 6. Opt Into Patches (When the Plugin Publishes Them)

When the meta-harness plugin publishes a structural correction in `primitives/patches/`, it does not flow automatically into your harness. Review the patch file and, if it applies to your harness, ask Claude to apply it (see "Patches — Corrective Backports" above). Each application is logged to your harness's own `.claude/memory/patches-applied.md`.

## Available Domain Profiles

Pre-filled starting configurations in `templates/domain-profiles/`:

| Profile | Risk | Confidence Threshold | Use Case |
|---------|------|---------------------|----------|
| `sales.json` | Medium | 0.7 | Sales intelligence, meeting prep, CRM integration |
| `development.json` | Low | 0.5 | Code assistant, debugging, architecture |
| `writing.json` | Low | 0.5 | Content writing, editorial, brand voice |
| `research.json` | High | 0.9 | Research analysis, source evaluation, synthesis |

These are starting points. Every value is customizable during discovery.

## Repository Structure

```
meta-harness-plugin/
├── .claude-plugin/
│   ├── plugin.json              # Plugin manifest (name, metadata)
│   └── marketplace.json         # Marketplace registry (version, source, distribution)
├── .claude/
│   └── rules/                   # 6 always-active rule files (source for every generated harness)
│       ├── identity.md          # Authority, character, constraints
│       ├── honesty.md           # 7 properties, confidence gating, anti-hallucination, source provenance
│       ├── context-budget.md    # Tier budgets, absence protocol
│       ├── wip-ledger.md        # Interruption recovery doctrine
│       ├── observability.md     # Progress tracking, stall detection
│       └── learning.md          # Signal classification, Goodhart guards
├── CLAUDE.md                    # Identity anchor (for the plugin itself and as reference)
├── agents/
│   └── drift-checker.md         # Read-only subagent for learning validation
├── hooks/
│   ├── hooks.json               # 7 hook handlers — uses ${CLAUDE_PLUGIN_ROOT} for the plugin's own
│   │                            #   development sessions. When /new-harness copies this into a
│   │                            #   generated harness, every command is rewritten to $CLAUDE_PROJECT_DIR.
│   └── scripts/                 # Shell scripts — external governance (source, copied into each harness)
│       ├── session-start.sh     # Load context, surface WIP ledger, declare absences
│       ├── pre-tool-check.sh    # Confidence gate + loop detection
│       ├── post-tool-log.sh     # Tool call logging
│       ├── pre-compact-save.sh  # Pre-compaction safety net
│       ├── on-stop-stage.sh     # Learning signal staging
│       ├── session-end-metrics.sh  # Session metrics
│       └── on-tool-failure.sh   # Failure logging
├── primitives/
│   ├── constitution.md          # Ranked design principles (design-time only)
│   └── patches/                 # Dated corrective backports for existing harnesses
│       └── YYYY-MM-DD-*.md      # Each patch is a self-contained, idempotent prompt
├── schemas/
│   ├── harness-config.schema.json  # Domain harness config schema (copied into each harness)
│   └── mutability-tags.json        # L1/L2/L3/L4 classification (copied into each harness)
├── skills/                      # Slash commands that live in the plugin
│   ├── new-harness/             # Plugin-resident — only skill that stays plugin-prefixed
│   ├── evolve-harness/          # Source — /new-harness copies this into each harness as .claude/commands/
│   ├── health-check/            # Source — copied into each harness
│   ├── consolidate/             # Source — copied into each harness
│   └── context-status/          # Source — copied into each harness
└── templates/
    ├── claude-md.template.md    # Template for generated CLAUDE.md
    ├── memory-init/             # Memory directory structure template (copied into each harness)
    └── domain-profiles/         # sales, development, writing, research
```

Everything in `hooks/scripts/`, `schemas/`, `.claude/rules/`, `skills/{evolve-harness,health-check,consolidate,context-status}/`, and `templates/memory-init/` is a **source** for the scaffold — `/meta-harness:new-harness` reads from these locations and writes copies into each generated harness. After generation, the harness has its own copies at `hooks/scripts/`, `schemas/`, `.claude/rules/`, `.claude/commands/`, and `.claude/memory/` respectively, and no longer references the plugin.

## The Core Idea

The 6 primitives operating together produce one structural guarantee:

**A system that is structurally incapable of pretending to be more competent than it is.**

Not a system that is told to be honest. Not a system that tries to be honest. A system where dishonesty about its own competence is architecturally prevented — by external hooks that gate action on confidence, by absence declarations that make knowledge gaps visible, by identity anchoring that survives compression, and by governance that lives outside the reasoning loop.

Intelligence can be added. Integrity must be built in from the start.

## Research Foundation

This plugin is the implementation of 13 research documents covering identity, context engineering, memory architecture, honesty protocols, learning governance, observability, activation protocols, primitive synthesis, implementation architecture, instantiation workflow, emergent properties, and comparative analysis. The research is available in the parent `meta-harness/research/` directory.

## License

alt_FWD Lab
