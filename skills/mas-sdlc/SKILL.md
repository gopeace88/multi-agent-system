---
name: mas-sdlc
description: SDLC pipeline definition for mas-core. Defines the 5-phase PM→Architect→Developer→QA→DevOps pipeline with retry rules and checkpoint messages.
---

# MAS SDLC — Pipeline Definition

## Purpose

mas-sdlc defines the software development lifecycle pipeline that mas-core executes. This skill contains WHAT to run; mas-core defines HOW to run it.

**Instruction to mas-core:** Load this pipeline definition and execute it according to the mas-core execution engine rules.

**Agent invocation:** The orchestrator invokes each agent via Task tool (fresh subagent). The skill content for each agent is passed directly in the Task prompt. Agents do not load their own skill files — the orchestrator reads `skills/mas-[agent]/SKILL.md` and provides the instructions inline.

---

## Pipeline Definition

```yaml
context_dir: context/

phases:
  - id: pm
    name: PM
    skill: mas-pm
    inputs:
      - goal
    output: context/prd.md
    checkpoint_msg: "PRD ready — continue to architecture?"

  - id: architect
    name: Architect
    skill: mas-architect
    inputs:
      - context/prd.md
    output: context/design.md
    checkpoint_msg: "Architecture ready — continue to development?"

  - id: developer
    name: Developer
    skill: mas-developer
    inputs:
      - context/prd.md
      - context/design.md
    output: context/implementation.md
    checkpoint_msg: "Implementation ready — continue to QA?"

  - id: qa
    name: QA
    skill: mas-qa
    inputs:
      - context/implementation.md
    output: context/qa-report.md
    checkpoint_msg: "QA passed — continue to commit?"

  - id: devops
    name: DevOps
    skill: mas-devops
    inputs:
      - context/qa-report.md
    output: context/devops-report.md
    checkpoint_msg: "Code committed — continue to reflection?"

retry_rules:
  on_phase_fail: qa
  retry_skill: mas-developer
  append_inputs:
    - context/qa-report.md
  max_attempts: 3
```

---

## Phase Descriptions

### Phase 1 — PM

The PM agent reads the user's goal and produces a product requirements document.

- Input: the user's goal text
- Output: `context/prd.md` — product requirements (user stories, acceptance criteria, scope boundaries)
- Log: `context/run-pm.log`
- Context slice: user goal text only (no files)
- Checkpoint: "PRD ready — continue to architecture?"

### Phase 2 — Architect

The Architect agent reads the PRD and produces a system design document.

- Input: `context/prd.md`
- Output: `context/design.md` — system architecture, component breakdown, technology choices
- Log: `context/run-architect.log`
- Context slice: extract from prd.md — sections "## Requirements" and "## Success Criteria" only
- The Architect MAY include a `## Parallel Execution Plan` YAML block in `context/design.md`. If present, mas-core switches to Mode A (plan-driven parallel execution) for Phase 3 onward.
- Checkpoint: "Architecture ready — continue to development?"

**Checkpoint 역할 (오케스트레이터 담당):** Phase 2 체크포인트에서 오케스트레이터는 `context/design.md`의 핵심 내용(기술 스택, 파일 구조, 구현 순서)을 사용자에게 요약 표시하고 승인을 받습니다. 사용자가 수정을 요청하면 `e: <내용>` 옵션으로 Architect를 재실행합니다. 이것이 `superpowers:writing-plans`의 설계 검토 역할을 대신합니다.

### Phase 3 — Developer

The Developer agent implements the feature using TDD (tests first, then implementation).

- Inputs: `context/prd.md`, `context/design.md`
- Output: `context/implementation.md` — list of files created/changed, test status summary
- Log: `context/run-developer.log` (or `run-developer-A.log`, `run-developer-B.log` for parallel agents)
- Context slice: extract from design.md — sections "## File Structure" and "## Implementation Order" only; also pass prd.md "## Requirements ### Must" section only
- On QA failure: re-invoked with `context/qa-report.md` appended as additional context (up to 3 total attempts)
- Checkpoint: "Implementation ready — continue to QA?"

### Phase 4 — QA

The QA agent runs the test suite and validates the implementation against the PRD acceptance criteria.

- Input: `context/implementation.md`
- Output: `context/qa-report.md` — pass/fail counts, failure details, recommendation (PASS/FAIL)
- Log: `context/run-qa.log`
- Context slice: prd.md "## Success Criteria" + implementation.md "## Files Created" section only
- On FAIL: triggers retry of the Developer phase (see retry_rules above)
- Checkpoint (on PASS): "QA passed — continue to commit?"

### Phase 5 — DevOps

The DevOps agent stages and commits all verified source files with a descriptive commit message.

- Input: `context/qa-report.md`
- Output: `context/devops-report.md` — git commit hash, message, files committed
- Log: `context/run-devops.log`
- Context slice: first line of qa-report.md (## Result: PASS/FAIL) only
- Does NOT commit `context/` files
- Checkpoint: "Code committed — continue to reflection?"

---

## Checkpoint Summary Format (SDLC-specific)

These definitions tell mas-core what a "good summary" looks like for each SDLC phase checkpoint. Use these as the 3–5 line body of the structured checkpoint block.

### Phase 1 — PM

```
Must 요구사항: N개
Won't (범위 밖): [항목 목록 또는 "없음"]
성공 기준: N개
```

### Phase 2 — Architect

```
기술 스택: [언어, 프레임워크, DB 등]
파일/컴포넌트 수: N개
구현 순서: [1→2→3 순서 요약]
```

### Phase 3 — Developer

```
생성/수정된 파일: N개 ([대표 파일 1~3개 나열])
테스트: N개 통과 / N개 실패
```

### Phase 4 — QA

```
통과: N개 / 실패: N개
[실패 항목이 있으면 한 줄씩: "- [테스트명]: [실패 원인 한 줄]"]
판정: PASS / FAIL
```

### Phase 5 — DevOps

```
커밋 해시: [short hash]
커밋 메시지: "[message]"
커밋된 파일: N개
```

### Phase 6 — Reflect

```
개선 사항: [변경 내용 요약, 또는 "변경 없음"]
수정된 스킬 파일: [파일 목록, 또는 "없음"]
```

---

## Retry Rules (SDLC-specific)

```
On QA FAIL:
  Re-invoke mas-developer
  Append context/qa-report.md to inputs
  Maximum 3 total Developer + QA cycles (including the first attempt)

On max attempts exceeded:
  STOP — output full context/qa-report.md and context/run.log to user
  Ask: "All 3 Developer+QA cycles failed. How would you like to proceed?"
```

---

## Context Files Produced by This Pipeline

```
context/
  prd.md              # Phase 1 output — product requirements
  design.md           # Phase 2 output — architecture design
  implementation.md   # Phase 3 output — implementation notes
  qa-report.md        # Phase 4 output — test results
  devops-report.md    # Phase 5 output — commit confirmation
  run.log             # Append-only log compiled by orchestrator from per-agent logs
  run-pm.log          # Phase 1 agent log
  run-architect.log   # Phase 2 agent log
  run-developer.log   # Phase 3 agent log (run-developer-A.log etc. for parallel)
  run-qa.log          # Phase 4 agent log
  run-devops.log      # Phase 5 agent log
  improvements.md     # Reflect phase output — what was changed and why
  dev-backend.md      # optional — Developer parallel sub-task output (backend)
  dev-frontend.md     # optional — Developer parallel sub-task output (frontend)
  dev-[unit].md       # optional — any Developer parallel sub-task
```
