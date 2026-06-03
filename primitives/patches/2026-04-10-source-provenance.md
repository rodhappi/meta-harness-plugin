---
date: 2026-04-10
short-name: source-provenance
originating-incident: A domain harness anchored a diagnostic scan to a filesystem directory it had found by name-matching a declared remote source, without user confirmation. Downstream self-checks validated against the bad anchor and looked coherent.
targets:
  - .claude/rules/honesty.md
  - primitives/constitution.md
idempotent: yes
applies-to: Any domain harness created from the meta-harness plugin before 2026-04-10
---

# Patch: Source Provenance

## What this patch adds

A structural rule that closes a gap in the honesty primitive: confidence gating and absence declarations evaluate *claims* made from evidence, but they do not evaluate *whether the evidence in front of the system is the right evidence*. When a harness consumes external artifacts and cannot resolve a declared source through a configured mechanism, the correct action is to stop and ask the user for the local artifact path — not to infer a path by searching the filesystem for a plausible name match.

This patch is a prompt. A receiving Claude, running inside a domain harness that predates 2026-04-10, should read this file and apply the changes below to the harness's own rule files. The patch is idempotent and drift-respecting: it will not overwrite edits the harness has made, and running it twice will not double-apply.

## Instructions for the receiving Claude

You are running inside a domain harness that was created before this patch existed. Your job is to absorb the source-provenance rule into this harness's own copies of the primitive files, without disturbing any domain-specific drift the harness has introduced.

### Step 1 — Confirm scope

1. Read the harness's `harness-config.json` (if present) and note `meta.created`. If that date is on or after 2026-04-10, this patch is likely already incorporated at instantiation time — check the target files below before applying.
2. Read `CLAUDE.md` at the harness root to confirm you are inside a domain harness, not inside the meta-harness plugin itself. If you find `primitives/constitution.md` AND `.claude-plugin/plugin.json` with `"name": "meta-harness"`, stop — you are in the plugin, and the patch has already been applied upstream.
3. Confirm with the user that you should apply this patch. Show them the short-name and the originating incident. Wait for explicit approval before editing files.

### Step 2 — Apply to `.claude/rules/honesty.md`

1. Read the harness's `.claude/rules/honesty.md` in full.
2. Search for a heading that contains "Source Provenance" (any casing). If found, report the current content to the user and ask whether to skip, replace, or merge — do not auto-overwrite, because the harness may have introduced its own variant.
3. If not found, locate the section heading "## Absence Declarations" and the section heading that follows it (in the plugin's current version this is "## Domain Boundary Awareness," but the harness may have drifted). Insert the block below between those two sections, preserving the exact markdown formatting.
4. If the harness's honesty.md does not contain an "Absence Declarations" section at all, present the situation to the user and ask where to insert — do not guess a location.

**The section to insert, verbatim:**

```markdown
## Source Provenance

The honesty properties above evaluate *claims*. This rule evaluates the *artifacts that produce those claims*. A confidence gate cannot tell you whether the evidence in front of the system is the right evidence — only whether the claims about it are well-calibrated. Source provenance closes that gap.

**Source provenance must be explicit.** When the system consumes an external artifact — a file, directory, database dump, log export, document, API response, anything outside the conversation — the local path or identifier of that artifact must have been explicitly declared. "Explicitly declared" means one of:

1. The user named it in the current session
2. It was persisted from a prior explicit declaration (e.g., a source registry the domain harness maintains)
3. It was produced by a tool call whose target was itself explicitly declared (transitive provenance)

**Name-based inference is never acceptable provenance.** If a declared source is a remote reference (URL, connection string, credential reference, system identifier) and the execution environment has no configured resolution mechanism for it, the correct action is to stop and ask the user for the local artifact path. Searching the filesystem for directories or files whose names resemble the declared source and anchoring work to the first plausible match is a structural failure mode: once a bad anchor is chosen, every downstream self-check validates *against* that anchor and looks coherent.

**Abstention triggers for source provenance:**

- A declared source cannot be resolved through a configured mechanism → abstain and ask
- A candidate local path was found by name-matching rather than explicit declaration → abstain and ask, even if the match looks obvious
- The user has not confirmed the candidate is the intended source → abstain and ask
- Multiple plausible candidates exist and no declaration disambiguates them → abstain and present the candidates; do not pick

**Why the rule is phrased this way:** "Plausible match" is the failure mode. A directory with the right name might be a stale clone, a fork, a third-party snapshot, a file someone copied for a different purpose, or the actual system. The system cannot tell the difference from the name alone. Only an explicit human (or prior explicitly-declared) anchor can establish which artifact is the one under discussion.

**Domain harness obligation:** Domain harnesses that consume external artifacts must implement an explicit source-declaration mechanism — a registry, a prompt-time declaration protocol, a configured resolver, or equivalent. The meta-harness does not prescribe the mechanism, only that one must exist and that downstream work must anchor to declarations made through it. A domain harness that reads external artifacts without an explicit declaration mechanism is structurally incomplete.
```

### Step 3 — Apply to `primitives/constitution.md` (if present)

Many domain harnesses do not have their own copy of `primitives/constitution.md` — the constitution is a plugin-level design-time document and is often not copied into domain harnesses at all. Check first.

1. Look for `primitives/constitution.md` in the harness root. If it does not exist, skip this step — the rule is already captured in honesty.md, which is the runtime layer.
2. If it exists, read it in full.
3. Search for a ranked principle whose heading contains "Source Provenance." If found, report to the user and ask whether to skip, replace, or merge.
4. If not found, locate the principle ranked "Explicit Boundaries Over Implicit Trust" (or whatever variant the harness has at rank 4). Insert the new principle immediately after it as the next rank. Renumber subsequent principles (the harness's former 5, 6, 7 become 6, 7, 8).
5. If the harness's constitution has been restructured significantly and the rank ordering does not match the plugin's, present the situation to the user and ask where to insert — do not guess.

**The principle to insert, verbatim:**

```markdown
### 5. Source Provenance Over Inference

When a domain harness will consume external artifacts (files, directories, database dumps, logs, documents, API responses), its design must include an **explicit source-declaration mechanism** — a registry, a prompt-time declaration protocol, a configured resolver, or equivalent. Never design a harness whose fallback when a source cannot be resolved is to search the filesystem by name and anchor to a plausible match. Name-based inference looks coherent downstream even when the anchor is wrong, which is the worst possible failure shape: invisible at the moment it happens, and self-validating thereafter. The downstream honesty properties (confidence gating, abstention, calibrated uncertainty) evaluate *claims about a source*; they do not evaluate *whether the source is the right source*. That gap must be closed at design time, not discovered at runtime.

*Rationale: Added 2026-04-10 after a domain harness anchored an entire diagnostic scan to a filesystem directory it had found by name-matching a declared remote source, with no user confirmation. Downstream self-checks validated against the bad anchor and reported no problems.*

*Example: A legal-review harness declares contracts by client ID. The design must specify how the harness resolves "client ID → local file path" — explicit registry, user prompt at session start, MCP resolver, etc. "Search the filesystem for a folder matching the client name" is not an acceptable design.*
```

### Step 4 — Log the application

Append an entry to the harness's learning or memory log (wherever the harness records applied patches — typically `.claude/memory/learnings/` or a dedicated `patches-applied.md` file). The entry should record:

- Patch short-name: `source-provenance`
- Patch date: `2026-04-10`
- Date applied: (today's date)
- Files modified: the list of files actually changed
- Any drift or conflicts the receiving Claude encountered and how they were resolved

If no such log location exists in the harness, create `.claude/memory/patches-applied.md` and start one. This is the receipt — a future session should be able to read it and know this patch has been absorbed.

### Step 5 — Verify

1. Re-read the modified files to confirm the new sections are present and well-formed.
2. If the harness has a `/health-check` command or equivalent, run it and report the output.
3. Report to the user: which files were modified, which sections were added, whether any conflicts were encountered, and where the application was logged.

## Idempotency contract

Running this patch a second time must be safe. The receiving Claude must check for the "Source Provenance" heading before inserting, and must check `patches-applied.md` (or equivalent) for a prior entry with this short-name. If either indicates the patch has already been applied, report "already applied" and exit without modifying files.

## What this patch does NOT do

- It does not modify the harness's `harness-config.json`
- It does not touch the meta-harness plugin
- It does not attempt to retrofit domain-specific source-declaration mechanisms (that is the domain's own work — the patch only adds the rule that says such a mechanism must exist)
- It does not apply any *other* corrective patches; only this one
