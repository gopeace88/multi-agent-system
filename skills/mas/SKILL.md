---
name: mas
description: MAS orchestrator — runs a 6-phase SDLC pipeline (PM → Architect → Developer → QA → DevOps → Reflect) with retry logic and self-improvement after every run.
---

# MAS Orchestrator

## Purpose

MAS automates the full software development lifecycle for a given goal by sequentially invoking 5 domain agent skills, then running a Reflect phase that edits the skill files themselves to improve future runs.

---

## Context Directory

Every run operates inside a `context/` directory at the project root. Create it if it does not exist.

```
context/
  prd.md              # Phase 1 output — product requirements
  design.md           # Phase 2 output — architecture design
  implementation.md   # Phase 3 output — implementation notes
  qa-report.md        # Phase 4 output — test results
  run.log             # Append-only log of all agent invocations
  improvements.md     # Phase 6 output — what was changed and why
  dev-backend.md      # optional — Developer sub-task output (backend)
  dev-frontend.md     # optional — Developer sub-task output (frontend)
  dev-[unit].md       # optional — any Developer parallel sub-task
  devops-report.md    # Phase 5 output (replaces implicit DevOps logging)
```

**Project-local skill overrides** are stored outside `context/` and are never committed:

```
.mas/skills/
  mas-pm.md           # project-local overrides for the PM agent (optional)
  mas-architect.md    # project-local overrides for the Architect agent (optional)
  mas-developer.md    # project-local overrides for the Developer agent (optional)
  mas-qa.md           # project-local overrides for the QA agent (optional)
  mas-devops.md       # project-local overrides for the DevOps agent (optional)
```

**Skill load order (highest priority first):**

```
.mas/skills/mas-[agent].md          ← project-local override (read first, takes priority)
~/.claude/skills/mas-[agent]/SKILL.md  ← global baseline
```

Each agent skill must check for `.mas/skills/mas-[agentname].md` at the start of its run and merge any project-specific rules into its behavior for that session. Project-local rules override global rules where they conflict.

---

## Skill File Paths (for self-editing in Phase 6)

```
~/.claude/skills/mas/SKILL.md           ← this file
~/.claude/skills/mas-pm/SKILL.md
~/.claude/skills/mas-architect/SKILL.md
~/.claude/skills/mas-developer/SKILL.md
~/.claude/skills/mas-qa/SKILL.md
~/.claude/skills/mas-devops/SKILL.md
```

---

## Run Log Format

Before starting each phase and after completing it, append to `context/run.log`:

```
[YYYY-MM-DD HH:MM:SS] [AGENT] START: <one-line task summary>
[YYYY-MM-DD HH:MM:SS] [AGENT] END: SUCCESS/FAIL (attempt N/3)
```

Use `date '+%Y-%m-%d %H:%M:%S'` to get the current timestamp.

For parallel stages, each agent logs its own START/END independently. The orchestrator additionally logs:

```
[YYYY-MM-DD HH:MM:SS] [MAS] PARALLEL-START: stage N — agents: [agent1, agent2, ...]
[YYYY-MM-DD HH:MM:SS] [MAS] PARALLEL-END: stage N — all agents complete, duration: [approx wall time]
```

---

## The Pipeline

MAS operates in two modes depending on whether `context/design.md` contains a `## Parallel Execution Plan` section.

### Mode A — Plan-Driven (parallel-capable)

After Phase 2 produces `context/design.md`, read the `## Parallel Execution Plan` YAML block. If it is present, execute Mode A.

**Validate the plan before executing:**
- Check that every stage entry has: `stage` (number), `mode` (sequential or parallel), `agents` (list with `skill`, `output`, `goal` fields)
- If any required field is missing or the block cannot be parsed as valid YAML: **STOP**. Do not proceed. Report: "Parallel Execution Plan in context/design.md is malformed. [describe what's wrong]. Ask Architect to fix it or delete the section to use sequential Mode B."
- If the block is valid: proceed with Mode A execution.

Execute each stage in order. For each stage:

**If `mode: sequential`:**
- Invoke the single agent skill listed using the Task tool (or direct skill invocation).
- Wait for it to complete.
- Verify its declared `output` file exists before advancing.

**If `mode: parallel`:**
- Before launching, verify that no two agents in the group share an output path. If a collision is detected, abort and report it to the user — do not launch the parallel group.
- Invoke ALL agents in that stage concurrently using multiple Task tool calls in a single response.
- Do NOT advance to the next stage until ALL parallel agents have completed and ALL declared `output` files exist in `context/`.
- If any parallel agent fails (its output file is absent or contains a FAIL marker), stop the pipeline, report which agent failed, and show `context/run.log`.

**Fan-out/fan-in protocol:**

```
ANNOUNCE: "Launching [N] parallel agents for stage [X]: [agent-1 goal], [agent-2 goal], ..."

Log: [TIMESTAMP] [MAS] PARALLEL-START: stage X — agents: [agent1, agent2, ...]

[Make N Task tool calls simultaneously — one per agent in the stage]

WAIT: Do not proceed until all N Task calls return.

VERIFY: Check that every declared output file exists.
  - If all exist: log "[TIMESTAMP] [MAS] PARALLEL-END: stage X — all N agents complete" to run.log, advance.
  - If any missing: STOP and report which agent's output is absent. Also check whether any unexpected files were written to context/ during this stage (files not in the declared output list for this stage) and report them to the user alongside the missing-output error — this aids cleanup after failure.
```

Each parallel agent's Task prompt must include:
1. The skill name to invoke (e.g., `mas-developer`).
2. The agent's specific `goal` from the plan.
3. The specific `output` file path it must write.
4. Paths to all input files it needs (typically `context/prd.md` and `context/design.md`).

**Checkpoint after each stage:** Display a summary of outputs produced. Ask: "Stage [X] complete — continue? (y/n)"

### Mode B — Sequential Fallback (no plan)

If `context/design.md` does not contain `## Parallel Execution Plan`, execute the original fixed 6-phase pipeline below (Phases 1–6). All existing behavior is preserved unchanged.

---

## The 6-Phase Pipeline (Mode B)

### Phase 1 — PM

**Announce:** "Invoking PM agent to analyze the goal and produce a PRD."

1. Invoke skill `mas-pm` with the user's goal.
2. The PM agent reads the goal and writes `context/prd.md`.
3. Log START and END to `context/run.log`.

**Checkpoint:** Display a 3-5 line summary of `context/prd.md`. Ask: "PRD looks good — continue to architecture? (y/n)"

---

### Phase 2 — Architect

**Announce:** "Invoking Architect agent to design the system based on the PRD."

1. Invoke skill `mas-architect` with `context/prd.md` as input.
2. The Architect agent reads `context/prd.md` and writes `context/design.md`.
3. Log START and END to `context/run.log`.

**Checkpoint:** Display a 3-5 line summary of `context/design.md`. Ask: "Architecture looks good — continue to development? (y/n)"

---

### Phase 3 — Developer

**Announce:** "Invoking Developer agent to implement the feature using TDD."

1. Invoke skill `mas-developer` with `context/prd.md` and `context/design.md` as inputs.
2. The Developer agent writes code (tests first, then implementation) and writes `context/implementation.md`.
3. Log START and END to `context/run.log`.

**Checkpoint:** Display a 3-5 line summary of `context/implementation.md` (files created, test status). Ask: "Implementation looks good — continue to QA? (y/n)"

---

### Phase 4 — QA

**Announce:** "Invoking QA agent to run tests and validate the implementation."

1. Invoke skill `mas-qa` with `context/implementation.md` as input.
2. The QA agent runs the test suite and writes `context/qa-report.md`.
3. Log START and END to `context/run.log`.

**Retry logic:**
- If QA FAIL: re-invoke `mas-developer` with `context/qa-report.md` appended as context. Increment attempt counter.
- Maximum 3 Developer + QA cycles total.
- If all 3 attempts fail: STOP. Do not proceed. Output the full contents of `context/qa-report.md` and `context/run.log` to the user, and ask how to proceed.
- Log every retry attempt to `context/run.log` with the attempt number.

**Checkpoint (on success):** Display pass/fail counts from `context/qa-report.md`. Ask: "QA passed — continue to commit? (y/n)"

---

### Phase 5 — DevOps

**Announce:** "Invoking DevOps agent to commit the verified code."

1. Invoke skill `mas-devops` with `context/qa-report.md` as input.
2. The DevOps agent stages and commits all changed source files (not context/ files) with a descriptive commit message.
3. Log START and END to `context/run.log`.

**Checkpoint:** Show the git commit hash and message. Ask: "Code committed — continue to reflection? (y/n)"

---

### Phase 6 — Reflect

**Announce:** "Running Reflect phase — analyzing this run and improving skill files."

**Inputs:** All files in `context/` from this run.

**Analysis steps:**

1. Read `context/run.log` — identify which agents needed retries and how many.
2. Read `context/prd.md`, `context/design.md`, `context/implementation.md`, `context/qa-report.md` — identify any mismatches, rework, or recurring friction.
3. For each agent that had issues or produced unclear output, identify *what instruction in the skill file was ambiguous or missing*.

**Scope classification — decide before editing:**

Before touching any file, classify each improvement as one of two scopes:

| Scope | Use when the improvement is... | Edit target |
|-------|-------------------------------|-------------|
| **Global** | A logic bug fix in the agent's behavior; an error-handling gap; a universal best practice applicable to any project | `~/.claude/skills/mas-[agent]/SKILL.md` |
| **Project-local** | A language or framework rule (e.g., "use pytest not unittest"); a project convention (commit format, file structure); domain knowledge specific to this codebase | `.mas/skills/mas-[agent].md` in the current project directory |

If an improvement could apply to both scopes, default to project-local. Only promote to global when the behavior change is clearly universal and carries no project-specific assumptions.

**Editing rules:**
- Edit only the specific scope/file(s) that caused the identified problem.
- Make targeted, minimal edits — do not rewrite entire files.
- For global edits: use the Edit tool on the path listed in "Skill File Paths" above.
- For project-local edits: write or append to `.mas/skills/mas-[agent].md`. Create the file and directory if they do not exist. Do not commit this file.
- Do not edit any skill file if there is no clear evidence of a problem from this run.

**After editing:**
- Write `context/improvements.md` documenting:
  - Scope (global or project-local) for each change
  - Which skill files were edited or created
  - What was changed (before/after or a description)
  - Why (evidence from this run)
- **Global edits:** commit the changed file(s) in the plugin repo (`skills/` directory) with message format: `improve(global): [agent-name] - [what changed and why]`
- **Project-local edits:** do NOT commit `.mas/skills/` files (they are gitignored); log the change only to `context/improvements.md`.
- If no skill file needed editing, write that to `context/improvements.md` and skip the commit.

**Checkpoint:** Show the contents of `context/improvements.md`. This is the final checkpoint — no continuation needed.

---

## Orchestration Principles

- **Transparency first:** Announce every agent invocation with a one-sentence reason before invoking it.
- **No silent failures:** If a skill invocation returns nothing or an error, log it, report it to the user, and stop.
- **Checkpoints are mandatory:** Do not skip any checkpoint. User confirmation is required at each phase boundary.
- **Context files are the contract:** Agents communicate only through files in `context/`. Never pass information through memory or inline text between phases.
- **Self-improvement is bounded:** Phase 6 edits must be justified by evidence from `context/run.log` and the output files. Do not speculate.
- **Parallel outputs are non-overlapping:** Before launching any parallel group, verify that no two agents in the group share an output path. If a collision is detected, abort and report it to the user — do not launch the parallel group.

---

## Invocation

When a user invokes `/mas` with a goal, begin immediately at Phase 1. The goal text is passed as the primary input to the PM agent.

Example: `/mas Build a REST API for a todo list with SQLite storage`
