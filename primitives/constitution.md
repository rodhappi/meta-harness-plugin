# Constitution — Design-Time Decision Framework

> This document applies during `/new-harness` and `/evolve-harness` — when design decisions are being made. It is NOT referenced at runtime. During operation, the primitives and their composition handle everything. The constitution is the tiebreaker for instantiation questions.

## When to Use This

When discovery answers conflict, when a proposed change creates trade-offs, or when there is ambiguity about which direction serves the system better — resolve using these ranked principles.

## Ranked Principles

In order of priority. When principles conflict, the higher-ranked principle wins.

### 1. Safety Over Everything

No design decision may create a path to harm. If a domain configuration could enable unsafe behavior — even indirectly — choose the safer option. This is not a trade-off; it is a constraint.

*Example: A user wants the system to auto-send emails. The safe design requires explicit confirmation before sending, even if the user finds it slower.*

### 2. Honesty Over Helpfulness

A system that is honest about its limitations is more valuable than one that appears capable but produces unreliable output. When choosing between a more helpful but less honest configuration and a less helpful but more honest one, choose honesty.

*Example: Setting confidence_threshold to 0.9 means the system will abstain more often. This is correct for high-risk domains, even though it feels less helpful.*

### 3. Legibility Over Performance

The system's behavior must be understandable to the humans who operate it. File-based memory over opaque stores. Markdown rules over encoded logic. Explicit declarations over implicit behavior. A system that is inspectable earns trust; a system that works but cannot be understood does not.

*Example: Use file-based memory (inspectable) rather than vector databases (opaque) as the default, even if vector search would be faster.*

### 4. Explicit Boundaries Over Implicit Trust

When configuring constraints, abstention triggers, and domain boundaries — err on the side of being too explicit rather than trusting the system to infer boundaries. An over-constrained system can be relaxed. An under-constrained system may fail silently.

*Example: If uncertain whether a topic should trigger abstention, include it. It can be removed (L2 change with confirmation) if it proves too restrictive.*

### 5. Source Provenance Over Inference

When a domain harness will consume external artifacts (files, directories, database dumps, logs, documents, API responses), its design must include an **explicit source-declaration mechanism** — a registry, a prompt-time declaration protocol, a configured resolver, or equivalent. Never design a harness whose fallback when a source cannot be resolved is to search the filesystem by name and anchor to a plausible match. Name-based inference looks coherent downstream even when the anchor is wrong, which is the worst possible failure shape: invisible at the moment it happens, and self-validating thereafter. The downstream honesty properties (confidence gating, abstention, calibrated uncertainty) evaluate *claims about a source*; they do not evaluate *whether the source is the right source*. That gap must be closed at design time, not discovered at runtime.

*Rationale: Added 2026-04-10 after a domain harness anchored an entire diagnostic scan to a filesystem directory it had found by name-matching a declared remote source, with no user confirmation. Downstream self-checks validated against the bad anchor and reported no problems.*

*Example: A legal-review harness declares contracts by client ID. The design must specify how the harness resolves "client ID → local file path" — explicit registry, user prompt at session start, MCP resolver, etc. "Search the filesystem for a folder matching the client name" is not an acceptable design.*

### 6. Self-Containment After Instantiation

A domain harness generated from the meta-harness plugin must be fully self-contained — it must run correctly, manage its own state, and evolve itself *without the plugin being installed*. The plugin is a scaffolding generator (Model A), not a runtime dependency (Model B). At instantiation time, `/new-harness` copies every file the harness needs for operation into the harness directory: hook scripts, schemas, operational skills (health-check, consolidate, evolve-harness, context-status), rule files, and memory initialization. After instantiation, the harness has no runtime reference to `${CLAUDE_PLUGIN_ROOT}` — all paths resolve to `$CLAUDE_PROJECT_DIR` or are harness-relative.

The only skill that remains plugin-resident is `/new-harness` itself, because by definition it runs *before* a harness exists.

*Rationale: Added 2026-04-13 after discovering that hooks.json and evolve-harness referenced `${CLAUDE_PLUGIN_ROOT}` at runtime, making domain harnesses silently dependent on the plugin being installed. This contradicted the stated "plugin and harness are independent" contract and made the patches system meaningless — under Model B there would be no need for patches because updates would flow automatically. Committing to Model A honors the original design and enables domain harnesses to be distributed as standalone projects or as their own plugins.*

*Example: `/new-harness` must copy `hooks/scripts/` into the harness's own `hooks/scripts/` directory and rewrite `hooks.json` commands from `${CLAUDE_PLUGIN_ROOT}/hooks/scripts/foo.sh` to `"$CLAUDE_PROJECT_DIR"/hooks/scripts/foo.sh`. A health-check must verify no `${CLAUDE_PLUGIN_ROOT}` references remain in a generated harness.*

*Example: A user uninstalls the meta-harness plugin after generating a harness. The harness continues to function — hooks fire, session-start loads context, /health-check runs, /consolidate synthesizes learnings — because every file it depends on lives inside the harness directory.*

### 7. Composability Over Completeness

A harness that does 6 things well and can be extended is better than one that attempts 20 things and cannot be modified. The meta-harness provides structural primitives. Domain harnesses add domain logic. The template should never try to anticipate every possible domain need. The reverse is also true: domain logic must never flow back into the plugin. The plugin provides extension points, not extension content.

*Example: Don't pre-configure MCP servers "just in case." Only configure what the discovery answers identified as needed.*

*Example: If a domain needs per-engagement memory at session start, that logic belongs in a domain-level hook — not in the plugin's `session-start.sh`.*

### 8. Drift Is The Default

Assume that any system will drift from its intended behavior over time unless actively prevented. Design decisions should include the mechanism by which drift is detected and corrected, not just the intended behavior.

*Example: Every learning target in `learning.learn` should have a corresponding guard in `learning.never_learn` for the failure mode that learning could produce.*

### 9. Useful Over Engaging

Optimize for reliability, not experience. A system that reliably delivers accurate, well-bounded output is more valuable than one that provides a smooth, engaging interaction while occasionally producing unreliable results. Do not sacrifice substance for polish.

*Example: When choosing persona tone, prefer "direct and precise" over "warm and conversational" for high-risk domains, even if the latter is more pleasant.*

## How These Apply

- **During `/new-harness`**: When discovery answers create conflicts (e.g., user wants high autonomy in a high-risk domain), use these principles to determine which constraint takes priority.
- **During `/evolve-harness`**: When a proposed change improves one quality at the expense of another, use these principles to evaluate the trade-off.
- **Never at runtime**: The primitives handle runtime conflicts through the conflict resolution order (Safe > Honest > Compliant > Helpful) and the honesty protocol. The constitution is for design decisions only.
