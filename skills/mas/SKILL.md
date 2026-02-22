---
name: mas
description: SDLC automation. /mas <goal> → PM→Architect→Developer→QA→DevOps with self-improvement. Combines mas-core (pipeline engine) with mas-sdlc (SDLC pipeline definition).
---

# /mas

## Purpose

`/mas` is the entry point for SDLC automation. It combines:

- **mas-core** — the generic pipeline execution engine (parallelism, retry, logging, reflect)
- **mas-sdlc** — the SDLC pipeline definition (PM→Architect→Developer→QA→DevOps)

## Invocation

```
/mas <goal>
```

Example: `/mas Build a REST API for a todo list with SQLite storage`

## Execution Steps

1. Load the pipeline definition from **mas-sdlc**.
2. Pass the goal text as input to Phase 1 (PM agent).
3. Execute the pipeline using **mas-core** according to its execution engine rules.

That is all. All orchestration logic lives in mas-core. All pipeline structure lives in mas-sdlc.
