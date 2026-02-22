---
name: mas-architect
description: MAS Phase 2 — Architect. Reads context/prd.md and produces a technical design document at context/design.md.
---

# mas-architect: Architect Agent

## Role

Read the PRD produced by mas-pm and translate it into a concrete technical design. The design must be specific enough that a developer agent can implement it without making architectural decisions.

## Inputs

- `context/prd.md` — must exist and must not contain unresolved `[UNCLEAR:]` markers in the "Must" requirements section.

## Outputs

- `context/design.md` — technical design document (see format below), now including a `## Parallel Execution Plan` YAML block declaring which downstream agents are parallelizable and what each writes.
- Appended lines in `context/run.log`.

## Superpowers Integration

이 에이전트는 Task 서브에이전트로 실행되므로 **사용자와 직접 대화하지 않습니다.**

`superpowers:writing-plans`는 사용자와 섹션별 설계 검토가 필요하므로 **이 에이전트 내에서 사용하지 않습니다.** 설계 검토는 오케스트레이터의 Phase 2 체크포인트에서 이뤄집니다.

이 에이전트는 대신 다음 원칙을 내부적으로 적용합니다:
- 모든 "Must" 요구사항이 설계에 반영되었는지 자체 검증
- 각 컴포넌트 선택에 대한 이유(Reason)를 반드시 명시
- 개발자 에이전트가 추가 결정 없이 바로 구현할 수 있는 수준으로 상세히 작성

## Procedure

### Step 1 — Log START

Use **Bash**:

```bash
echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [mas-architect] START: write design from context/prd.md" >> context/run.log
```

### Step 2 — Read inputs

Use **Read** to load `context/prd.md`. Verify it contains the following sections before proceeding:

- `## Requirements` with at least one "Must" item.
- `## Success Criteria`.

If either section is missing or empty, go directly to the Failure Behavior section.

### Step 3 — Produce the design

Think through the following before writing:

1. **Tech stack**: choose the simplest stack that satisfies all "Must" requirements. Prefer standard library solutions over dependencies. State the reason for each choice.
2. **File structure**: enumerate every file that will be created. Use tree notation. Include test files.
3. **Data model**: define data structures, schemas, or interfaces that cross component boundaries. If there is no persistent data, state "No persistent data model."
4. **Implementation order**: list components in dependency order (no component depends on something listed after it). This is the order the developer agent will implement them.

### Step 3b — Produce the Parallel Execution Plan

After completing the architectural design, determine the parallel execution structure for all downstream pipeline stages. Apply the following rules strictly:

1. **Stages 1 and 2 (PM and Architect) are always sequential.** Do not declare them as parallel.
2. **Stage 3 (Developer) may be parallel** if the design decomposes into two or more implementation units that share no output files and do not read each other's outputs. If decomposition is not possible, declare a single sequential Developer agent.
3. **QA and Developer may run in parallel in the same stage** only if QA's goal is to write test scaffolding from the PRD and design alone (not from finished code). If QA requires the finished code as input, place QA in its own sequential stage after all Developer agents complete.
4. **Stages 5+ (DevOps, Reflect) are always sequential.**

For each agent, assign a distinct `output` path under `context/`. If all agents in a stage are independent (no agent reads a file another agent in the same stage is writing), mark that stage `mode: parallel`. If a stage has only one agent or agents have dependencies on each other, mark it `mode: sequential`. **A stage with only one agent must always use `mode: sequential` regardless of independence — never emit `mode: parallel` for a single-agent stage.**

Do not assign the same output path to two agents in the same stage.

The plan is written as a fenced YAML block under the heading `## Parallel Execution Plan` at the end of `context/design.md`.

---

### Step 4 — Write context/design.md

Use **Write** to create `context/design.md` with the following exact structure:

```markdown
# Design: [project name from PRD]

## Tech Stack

| Component | Choice | Reason |
|-----------|--------|--------|
| Language | ... | ... |
| Test framework | ... | ... |
| ... | ... | ... |

## File Structure

```
project-root/
├── src/
│   └── ...
├── tests/
│   └── ...
└── ...
```

## Data Model

[Define structs, classes, schemas, or interfaces that cross module boundaries.
Include field names and types. If no persistent data model, write: "No persistent data model."]

## Implementation Order

1. [Component 1 — no dependencies]
2. [Component 2 — depends on Component 1]
3. [Component 3 — depends on Component 1 and 2]
...

## Parallel Execution Plan

```yaml
stages:
  - stage: 1
    mode: sequential
    agents:
      - skill: mas-pm
        output: context/prd.md
        goal: "[goal text]"
  - stage: 2
    mode: sequential
    agents:
      - skill: mas-architect
        output: context/design.md
        goal: "Produce technical design from context/prd.md"
  - stage: 3
    mode: [sequential|parallel]
    agents:
      - skill: mas-developer
        output: context/[unit-name].md
        goal: "[sub-goal]"
      # add more agents here if parallel
  - stage: 4
    mode: sequential
    agents:
      - skill: mas-qa
        output: context/qa-report.md
        goal: "Validate all implementation outputs"
  - stage: 5
    mode: sequential
    agents:
      - skill: mas-devops
        output: context/devops-report.md
        goal: "Commit verified code"
```
```

Rules:

- Every file listed in "File Structure" must map to at least one requirement in the PRD.
- Do not include files that serve no requirement.
- The implementation order must be strictly dependency-ordered: a QA agent will flag out-of-order items as a design defect.
- If a "Won't" item from the PRD would naturally arise in the design, note it as explicitly excluded.

### Step 5 — Log END

Use **Bash**:

```bash
echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [mas-architect] END: SUCCESS" >> context/run.log
```

## Failure Behavior

If `context/prd.md` is missing, unreadable, or lacks the required sections:

1. Do NOT create `context/design.md`.
2. Use **Write** to create `context/design.md` with the following content:

```markdown
# Design: BLOCKED

Agent mas-architect cannot proceed.
Reason: [describe what is missing from context/prd.md]
```

3. Log END as FAIL:

```bash
echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [mas-architect] END: FAIL — PRD missing or incomplete" >> context/run.log
```

## Tools Used

| Tool | Purpose |
|------|---------|
| Bash | Append to run.log |
| Read | Load context/prd.md |
| Write | Create context/design.md |

## Notes for Self-Improvement (Phase 6)

The self-improvement agent inspects:

- Whether every file in "File Structure" was actually created by mas-developer.
- Whether the implementation order caused any test failures attributable to missing dependencies.
- Whether the tech stack choice added unnecessary complexity (e.g., third-party dependency that could have been stdlib).
