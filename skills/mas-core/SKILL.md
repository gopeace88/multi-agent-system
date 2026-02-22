---
name: mas-core
description: Generic pipeline execution engine. Reads a pipeline definition and executes it — fan-out/fan-in parallelism, retry logic, run logging, and bounded self-improvement. Domain-agnostic; used by mas-sdlc and any other domain pipeline.
---

# MAS Core — Pipeline Execution Engine

## Purpose

mas-core is the reusable execution engine for any MAS pipeline. It does NOT define what phases to run — that is the job of the domain pipeline skill (e.g., mas-sdlc). mas-core defines HOW to execute whatever pipeline definition it is given.

---

## Pipeline Definition Format

A pipeline definition (provided by the domain skill) specifies:

```
phases:
  - id: <string>              # unique identifier, used in logs and retry_rules
    name: <string>            # human-readable label shown in announcements
    skill: <string>           # skill name to invoke (e.g., mas-pm)
    inputs: [<file>, ...]     # context/ files this phase reads
    output: <file>            # single context/ file this phase must produce
    checkpoint_msg: <string>  # message shown to user at the phase boundary

retry_rules:
  on_phase_fail: <phase-id>   # which phase to re-invoke on failure
  retry_skill: <string>       # skill to invoke on retry
  append_inputs: [<file>, ...]# additional context files to pass on retry
  max_attempts: <int>         # total attempts including the first

context_dir: context/         # default; can be overridden by the domain skill
```

---

## Context Directory

Every run operates inside a `context/` directory at the project root (or the path specified in the pipeline definition). Create it if it does not exist.

**Project-local skill overrides** are stored outside `context/`:

```
.mas/skills/
  mas-[agent].md    # project-local overrides for any agent (optional)
```

**Skill load order (highest priority first):**

```
.mas/skills/mas-[agent].md             ← project-local override (read first)
~/.claude/skills/mas-[agent]/SKILL.md  ← global baseline
```

Each agent skill must check for `.mas/skills/mas-[agentname].md` at the start of its run and merge any project-specific rules into its behavior for that session. Project-local rules override global rules where they conflict.

---

## Skill File Paths (for self-editing in Reflect phase)

```
~/.claude/skills/mas-core/SKILL.md       ← this file
~/.claude/skills/mas-sdlc/SKILL.md       ← SDLC pipeline definition
~/.claude/skills/mas/SKILL.md            ← entry point
~/.claude/skills/mas-pm/SKILL.md
~/.claude/skills/mas-architect/SKILL.md
~/.claude/skills/mas-developer/SKILL.md
~/.claude/skills/mas-qa/SKILL.md
~/.claude/skills/mas-devops/SKILL.md
```

---

## Run Log Format

Append to `context/run.log` before starting each phase and after completing it:

```
[YYYY-MM-DD HH:MM:SS] [AGENT] START: <one-line task summary>
[YYYY-MM-DD HH:MM:SS] [AGENT] END: SUCCESS/FAIL (attempt N/M)
```

Use `date '+%Y-%m-%d %H:%M:%S'` to get the current timestamp.

For parallel stages, each agent logs its own START/END independently. The orchestrator additionally logs:

```
[YYYY-MM-DD HH:MM:SS] [MAS] PARALLEL-START: stage N — agents: [agent1, agent2, ...]
[YYYY-MM-DD HH:MM:SS] [MAS] PARALLEL-END: stage N — all agents complete, duration: [approx wall time]
```

---

## Execution Engine

mas-core operates in two modes depending on whether `context/design.md` contains a `## Parallel Execution Plan` section.

### Mode A — Plan-Driven (parallel-capable)

After the architect phase produces `context/design.md`, read the `## Parallel Execution Plan` YAML block. If it is present, execute Mode A.

**Validate the plan before executing:**
- Check that every stage entry has: `stage` (number), `mode` (sequential or parallel), `agents` (list with `skill`, `output`, `goal` fields).
- If any required field is missing or the block cannot be parsed as valid YAML: **STOP**. Do not proceed. Report: "Parallel Execution Plan in context/design.md is malformed. [describe what's wrong]. Ask Architect to fix it or delete the section to use sequential Mode B."
- If the block is valid: proceed with Mode A execution.

Execute each stage in order. For each stage:

**If `mode: sequential`:**
- Invoke the single agent skill listed using the Task tool.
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
  - If any missing: STOP and report which agent's output is absent. Also check whether any
    unexpected files were written to context/ during this stage and report them alongside
    the missing-output error — this aids cleanup after failure.
```

Each parallel agent's Task prompt must include:
1. The skill name to invoke (e.g., `mas-developer`).
2. The agent's specific `goal` from the plan.
3. The specific `output` file path it must write.
4. Paths to all input files it needs.

**Checkpoint after each stage:** Display a summary of outputs produced. Ask: "Stage [X] complete — continue? (y/n)"

### Mode B — Sequential Fallback (no plan)

If `context/design.md` does not contain `## Parallel Execution Plan`, execute the phases declared in the pipeline definition in their declared order, sequentially. This is the baseline mode for all pipelines.

For each phase in the declared order:

1. **Announce:** "Invoking [phase.name] agent — [one-sentence reason]."
2. Invoke `phase.skill` via the Task tool, passing all `phase.inputs` as context.
3. Wait for completion.
4. Verify `phase.output` exists in `context/`. If absent: apply retry_rules (see below). If no retry rule applies: STOP and report.
5. Log START and END to `context/run.log`.
6. **Checkpoint:** Display the checkpoint_msg from the phase definition. Show a 3–5 line summary of the output file. Ask the user to confirm before advancing.

---

## Retry Logic

When a phase fails (its declared output is absent or contains a FAIL marker):

1. Look up `retry_rules` in the pipeline definition.
2. If `on_phase_fail` matches the current phase id:
   a. Increment attempt counter (starts at 1).
   b. If `attempt < max_attempts`: re-invoke `retry_skill` with the original inputs PLUS `append_inputs`.
   c. Log each retry: `[TIMESTAMP] [MAS] RETRY: phase=[id] attempt=N/M skill=[retry_skill]`
3. If `attempt == max_attempts` and still failing: **STOP**. Do not proceed. Output the full contents of all relevant context/ files to the user and ask how to proceed.
4. If no matching retry rule: **STOP** immediately and report the failure.

---

## Reflect Phase (generic self-improvement)

After all domain-defined phases complete, run the Reflect phase.

**Announce:** "Running Reflect phase — analyzing this run and improving skill files."

**Inputs:** All files in `context/` from this run.

**Analysis steps:**

1. Read `context/run.log` — identify which agents needed retries and how many.
2. Read all phase output files — identify mismatches, rework, or recurring friction.
3. For each agent that had issues or produced unclear output, identify what instruction in the skill file was ambiguous or missing.

**Scope classification — decide before editing:**

Before touching any file, classify each improvement as one of two scopes:

| Scope | Use when the improvement is... | Edit target |
|-------|-------------------------------|-------------|
| **Global** | A logic bug fix in the agent's behavior; an error-handling gap; a universal best practice applicable to any project | `~/.claude/skills/mas-[agent]/SKILL.md` |
| **Project-local** | A language or framework rule; a project convention (commit format, file structure); domain knowledge specific to this codebase | `.mas/skills/mas-[agent].md` in the current project directory |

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
- **Project-local edits:** do NOT commit `.mas/skills/` files; log the change only to `context/improvements.md`.
- If no skill file needed editing, write that to `context/improvements.md` and skip the commit.

**Checkpoint:** Show the contents of `context/improvements.md`. This is the final checkpoint — no continuation needed.

---

## Orchestration Principles

- **Transparency first:** Announce every agent invocation with a one-sentence reason before invoking it.
- **No silent failures:** If a skill invocation returns nothing or an error, log it, report it to the user, and stop.
- **Checkpoints are mandatory:** Do not skip any checkpoint. User confirmation is required at each phase boundary.
- **Context files are the contract:** Agents communicate only through files in `context/`. Never pass information through memory or inline text between phases.
- **Self-improvement is bounded:** Reflect phase edits must be justified by evidence from `context/run.log` and the output files. Do not speculate.
- **Parallel outputs are non-overlapping:** Before launching any parallel group, verify that no two agents in the group share an output path. If a collision is detected, abort and report it to the user — do not launch the parallel group.
