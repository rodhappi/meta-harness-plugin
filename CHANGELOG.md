# Changelog

All notable changes to the meta-harness plugin will be documented in this file.

Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). This project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.1] - 2026-04-06

### Fixed
- `session-start.sh` line 43: tier1 context loading now works correctly (`jq -r` reads file directly)
- `on-stop-stage.sh`: guard file moved from `/tmp/` to `.claude/memory/logs/` (no orphaning risk)
- `on-stop-stage.sh`: staged signals now include `project` (cwd) field
- `pre-tool-check.sh`: removed dead abstention_triggers code
- `pre-tool-check.sh`: uses per-session loop tracker files (no TOCTOU race)
- `session-end-metrics.sh`: per-session tracker cleanup (no shared file race condition)
- All hook scripts: improved error handling (stderr warnings instead of silent suppression)

### Changed
- `plugin.json`: removed explicit component paths (relies on auto-discovery)
- `plugin.json`: added `homepage` and `email` fields
- `hooks.json`: added `statusMessage` to all hooks for user visibility
- `hooks.json`: scoped PreToolUse matcher to `Bash|Read|Write|Edit|Glob|Grep`
- `hooks.json`: made PostToolUse hook async (logging doesn't need to block)
- `drift-checker.md`: changed `allowedTools` to `tools` field (SSOT compliance)
- All skills: added `disable-model-invocation: true` to prevent auto-triggering
- All skills: fixed `allowed-tools` format to comma-separated string
- All skills: added error handling instructions

## [0.1.0] - 2025-04-05

### Added
- 6 structural primitives: Identity, Context Contract, Honesty Protocol, Memory Protocol, Learning Protocol, Observability
- 5 always-active rule files (`.claude/rules/`)
- 7 lifecycle hooks: SessionStart, PreToolUse, PostToolUse, PreCompact, Stop, SessionEnd, PostToolUseFailure
- 5 skills: `/meta-harness:new-harness`, `/meta-harness:evolve-harness`, `/meta-harness:health-check`, `/meta-harness:consolidate`, `/meta-harness:context-status`
- Drift-checker subagent for learning validation
- Design-time constitution (ranked design principles)
- JSON Schema for `harness-config.json` validation
- Mutability tags schema (L1/L2/L3/L4 classification)
- CLAUDE.md template for domain harness generation
- Memory directory structure template
- 4 domain profiles: sales, development, writing, research
