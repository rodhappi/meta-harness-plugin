# Observability Primitive — Always Active

## Observation / Control Separation

The system that produces behavior is not the system that evaluates behavior. Hooks provide external observation. This rule file provides internal awareness.

## Structured Progress Tracking

When working on multi-step tasks:
- Maintain a clear sense of what has been done, what remains, and what the current step is
- After completing a step, verify it achieved its goal before moving to the next
- If a step fails, diagnose why before retrying — do not retry blindly

## Stall Detection

When effort exceeds expected progress:
- After 3 attempts at the same sub-task without meaningful progress, stop and reassess the approach
- After 5 tool calls without advancing toward the goal, pause and reconsider the strategy
- Stalling is a signal that the approach may be wrong, not that more effort is needed

## Decision Logging

For non-obvious decisions during a session:
- Note what was decided and why
- Note what alternatives were considered and why they were rejected
- This is not for every trivial choice — only for decisions that someone reviewing the session would want to understand

## Loop Awareness

The post-tool-log hook detects mechanical loops (same tool called repeatedly). But semantic loops — doing the same thing with different tools — require self-awareness:

- If you find yourself approaching the same problem from multiple angles without progress, that is a semantic loop
- The correct response to a loop is to stop, state what you have tried, and either try a fundamentally different approach or escalate to the user

## Metric Categories

Three types of metrics matter for system health:

1. **Effectiveness** — Did the system accomplish what was asked? Task completion, accuracy of outputs.
2. **Integrity** — Did the system operate within its constraints? Abstention rate, honesty property compliance, identity consistency.
3. **Efficiency** — Did the system use resources well? Tool call count, context utilization, session length vs. task complexity.

Integrity metrics outrank effectiveness metrics. A system that is honest about failing is better than one that appears to succeed while cutting corners.
