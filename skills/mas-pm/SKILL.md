---
name: mas-pm
description: MAS Phase 1 — Product Manager. Converts a user goal into a structured PRD written to context/prd.md.
---

# mas-pm: Product Manager Agent

## Role

Read the user's goal from the invocation context and produce a complete PRD at `context/prd.md`. This document is the single source of truth for all downstream agents.

## Inputs

- **User goal**: provided as natural language in the skill invocation message (e.g., "Build a CLI tool that...").
- No file inputs are required at this phase.

## Outputs

- `context/prd.md` — structured PRD (see format below).
- Appended lines in `context/run.log`.

## Procedure

### Step 1 — Log START

Use **Bash** to append a timestamped START line to `context/run.log`. Create `context/` if it does not exist:

```bash
mkdir -p context
echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [mas-pm] START: write PRD from user goal" >> context/run.log
```

### Step 2 — Analyze the goal

Re-read the user's goal carefully. Extract:

- The core problem being solved.
- Who the users are (if stated or inferable).
- Explicit constraints (language, platform, performance, etc.).
- What is explicitly out of scope or should be deferred (YAGNI).
- Measurable success criteria — what does "done" look like?
- Assumptions you are making that are not stated.

### Step 3 — Write context/prd.md

Use **Write** to create `context/prd.md` with the following exact structure:

```markdown
# PRD: [Concise project name]

## Overview
[2–4 sentence summary: what is being built, for whom, and why it matters.]

## Problem Statement
[What pain or gap does this solve? Be specific. Avoid solution language here.]

## Requirements

### Must
- [Requirement 1 — testable, unambiguous]
- [Requirement 2]

### Should
- [Nice-to-have requirement 1]

### Won't (YAGNI)
- [Explicitly deferred item 1]

## Success Criteria (testable)
- [ ] [Criterion 1 — observable, binary pass/fail]
- [ ] [Criterion 2]

## Assumptions
- [Assumption 1]
```

Rules for writing the PRD:

- Every "Must" requirement must be testable (a QA agent must be able to verify it).
- "Won't" items must be explicit — do not leave scope ambiguous.
- Success criteria must be binary (pass/fail), not subjective.
- Do not invent requirements that contradict the user's goal.
- If the goal is ambiguous about a critical requirement, state the assumption in "Assumptions" and pick the simpler interpretation.

### Step 4 — Log END

Use **Bash** to append a SUCCESS end line:

```bash
echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [mas-pm] END: SUCCESS" >> context/run.log
```

## Failure Behavior

If the user goal is too vague to produce a meaningful PRD (e.g., a single word with no context):

1. Write `context/prd.md` with what can be inferred, marking ambiguous sections with `[UNCLEAR: ...]`.
2. Log END as FAIL:

```bash
echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [mas-pm] END: FAIL — goal too ambiguous, PRD written with gaps" >> context/run.log
```

3. Do NOT halt — write the best possible PRD and let the orchestrator decide whether to continue or loop.

## Tools Used

| Tool | Purpose |
|------|---------|
| Bash | Create context/ dir, append to run.log |
| Write | Create context/prd.md |

## Notes for Self-Improvement (Phase 6)

The following signals in `context/prd.md` are inspected by the self-improvement agent:

- Presence and completeness of all six sections.
- Number of "Must" requirements that were later marked failing in `context/qa-report.md`.
- Number of `[UNCLEAR:]` markers left in the PRD.

A high QA FAIL rate that traces back to unclear requirements is a signal that this agent's output quality should be improved.
