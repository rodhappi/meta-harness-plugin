---
name: context-status
description: "Show currently loaded context, declared absences, and context budget utilization. Use to check what context is loaded and what is missing."
disable-model-invocation: true
allowed-tools: Read, Glob
---

# /context-status — Context Contract Status

Show the current state of the context contract for this session.

## What to Report

### 1. Tier 1 (Always Loaded)
Read `harness-config.json` → `context.tier1`. For each item:
- Check if the corresponding file exists in `.claude/memory/topics/`
- Show file size
- Mark as LOADED or ABSENT

### 2. Tier 2 (Available On-Demand)
Read `harness-config.json` → `context.tier2`. For each item:
- Show whether it's a skill, MCP server, or topic file
- Mark as AVAILABLE or NOT CONFIGURED

### 3. Tier 3 (Archival)
Read `harness-config.json` → `context.tier3`. For each item:
- Show whether archive files exist
- Mark as ACCESSIBLE or NOT FOUND

### 4. External Systems
Read `harness-config.json` → `context.external_systems`. For each:
- Check `.mcp.json` for configuration
- Mark as CONFIGURED or NOT CONFIGURED

### 5. Absences
Read `.claude/memory/logs/absences.jsonl` for this session's absence declarations.

### 6. Budget Estimate
- Count total Tier 1 file sizes
- Compare against 25KB budget
- Show utilization percentage

## Output Format

```
=== CONTEXT STATUS ===

Tier 1 (Hot — Always Loaded):
  ✓ customer-context     2.1KB  LOADED
  ✓ product-catalog      3.4KB  LOADED
  ✗ meeting-agenda       —      ABSENT (declared at session start)

Tier 2 (Warm — On Demand):
  ○ crm-integration      MCP    AVAILABLE
  ○ email-history        Skill  AVAILABLE
  ○ competitor-analysis   Skill  NOT CONFIGURED

Tier 3 (Cold — Archival):
  ○ historical-deals     Archive  ACCESSIBLE
  ○ market-reports       Archive  NOT FOUND

External Systems:
  ○ hubspot-crm          MCP    CONFIGURED
  ○ linkedin-sales-nav   MCP    NOT CONFIGURED

Budget: 5.5KB / 25KB (22%) ▓▓░░░░░░░░

Absences This Session:
  - meeting-agenda: file not found at .claude/memory/topics/meeting-agenda.md
```

## Error Handling

- If `harness-config.json` is not found, report "No harness configuration found. Run /meta-harness:new-harness to create one." and show only what exists in `.claude/memory/`
- If `.claude/memory/` directory does not exist, report "Memory directory not initialized. No context available."
- If log files are empty or missing, report "No data" for those sections rather than failing
