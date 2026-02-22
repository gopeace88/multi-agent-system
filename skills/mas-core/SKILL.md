---
name: mas-core
description: Generic pipeline execution engine. Reads a pipeline definition and executes it — fan-out/fan-in parallelism, retry logic, run logging, and bounded self-improvement. Domain-agnostic; used by mas-sdlc and any other domain pipeline.
---

# MAS Core — Pipeline Execution Engine

## Purpose

mas-core is the reusable execution engine for any MAS pipeline. It does NOT define what phases to run — that is the job of the domain pipeline skill (e.g., mas-sdlc). mas-core defines HOW to execute whatever pipeline definition it is given.

---

## Orchestrator Boundaries (HARD RULES — never violate)

The orchestrator is a coordinator, NOT an implementer.

**Allowed:**
- Read context/ files to verify outputs
- Call Task tool to spawn domain agents
- Run Bash to check file existence: `ls context/`, `cat context/qa-report.md | head -1`
- Write to context/run.log (merge of per-agent logs)
- Write to .mas/pending.md (Phase 6 only)

**Forbidden — delegate instead:**
- Writing code or implementation files
- Using Write or Edit tools on project source files
- Running tests directly
- Making git commits (delegate to mas-devops)
- Fixing QA failures directly (delegate to mas-developer)

**If you notice yourself about to do forbidden work:**
STOP. Create a Task for the appropriate agent instead.
This rule exists to keep the orchestrator context lean and agent roles clean.

---

## Agent Invocation Protocol

Invoke each domain agent using the **Task tool**, NOT the Skill tool.

**Why Task, not Skill:**
- Task spawns a fresh subagent with clean context (no pollution between agents)
- Task enables true parallel execution (Mode A)
- Task keeps the orchestrator's context window lean
- Agents communicate only through context/ files — not through conversation

### Task 프롬프트 구성 정책

에이전트를 Task로 호출할 때 프롬프트는 다음 순서로 구성합니다:

1. **전체 스킬 파일 내용 포함** — `~/.claude/skills/mas-[agent]/SKILL.md` 전문을 읽어서 Task 프롬프트에 삽입한다. 에이전트가 자신의 역할·규칙·출력 형식을 완전히 이해해야 하기 때문이다.
2. **컨텍스트 파일은 필요한 섹션만** — 전체 파일이 아니라 해당 에이전트가 실제로 필요한 섹션만 발췌해서 전달한다:
   - PM: `context/interview.md` 전문 + 목표 텍스트
   - Architect: `context/prd.md`의 `## Requirements`, `## Success Criteria` 섹션만
   - Developer: `context/design.md`의 `## File Structure`, `## Implementation Order` 섹션만 + `context/prd.md`의 `## Requirements ### Must`만
   - QA: `context/prd.md`의 `## Success Criteria` + `context/implementation.md`의 `## Files Created` 섹션만
   - DevOps: `context/qa-report.md` 첫 줄(Result: PASS/FAIL)만
3. **모델 선택**:
   - PM, DevOps: `model="haiku"` (구조화 출력, 추론 부담 낮음)
   - Architect, QA: `model="sonnet"` (분석 필요)
   - Developer: `model="sonnet"` 또는 `"opus"` (복잡한 구현)
4. **전달 금지 파일** — `context/run.log`, `context/improvements.md`는 오케스트레이터 전용. 에이전트에게 전달하지 않는다.

**How to invoke an agent via Task:**

Provide the subagent with:
1. Full content of the agent's SKILL.md (read it before constructing the prompt)
2. Only the specific context file sections the agent needs (see above)
3. The exact output file to write
4. The project directory path

Example Task prompt structure:

```
You are the [Agent Name] agent for MAS.

## Your Role
[3-5 sentence description of the agent's job]

## 구현 원칙
- Developer: RED-GREEN-REFACTOR 사이클을 엄수한다 (각 에이전트 스킬에 상세 규칙 포함)
- QA: 테스트 실패 시 가설 3개 이상 세우고 근본 원인 파악 후 기록한다
- 설계 검토: 오케스트레이터의 Phase 2 체크포인트에서 사용자 승인을 받는다

## Input
Read these files:
- [project_dir]/context/prd.md  (sections: ## Requirements, ## Success Criteria only)

## Output
Write your output to:
- [project_dir]/context/design.md

## Project Directory
[absolute path to current project]

Begin immediately. Do NOT ask the user questions — all disambiguation was done before you were invoked. If something is unclear, use reasonable assumptions and mark them as [ASSUMED: ...] in your output.
```

**After Task completes:**
- Verify the output file exists in context/
- Check context/run-[agentname].log for the agent's END entry
- If output file missing: treat as FAIL

---

## File Ownership Rules

Each file in context/ has exactly one owner agent. Only the owner may write to that file.

| File | Owner | Others |
|------|-------|--------|
| context/prd.md | PM | read-only |
| context/design.md | Architect | read-only |
| context/implementation.md | Developer | read-only |
| context/qa-report.md | QA | read-only |
| context/improvements.md | Phase 6 (Reflect) | read-only |
| .mas/pending.md | Phase 6 (Reflect) | read-only |

### run.log — Conflict-free logging

Each agent writes to its own log file to avoid race conditions:
- context/run-pm.log
- context/run-architect.log
- context/run-developer.log (or run-developer-A.log, run-developer-B.log for parallel)
- context/run-qa.log
- context/run-devops.log

The orchestrator reads all run-*.log files after each phase to compile context/run.log.

### Parallel agent output isolation

When Mode A (parallel) is active:
- Each parallel agent MUST write to a UNIQUE file (e.g., context/dev-backend.md, context/dev-frontend.md)
- The orchestrator assigns unique output paths before fan-out
- No two parallel agents in the same stage may share an output path (conflict check already exists)

---

## Pipeline Definition Format

A pipeline definition (provided by the domain skill) specifies:

```
phases:
  - id: <string>              # unique identifier, used in logs and retry_rules
    name: <string>            # human-readable label shown in announcements
    skill: <string>           # skill name whose content the orchestrator reads and passes to Task
    inputs: [<file>, ...]     # context/ files this phase reads
    output: <file>            # single context/ file this phase must produce
    checkpoint_msg: <string>  # message shown to user at the phase boundary

retry_rules:
  on_phase_fail: <phase-id>   # which phase to re-invoke on failure
  retry_skill: <string>       # skill whose content is used on retry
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
- Read the skill file for the agent (e.g., `skills/mas-[agent]/SKILL.md`).
- Call Task tool with a prompt that includes the full skill content, input file paths, output file path, and project directory.
- Wait for it to complete.
- Verify its declared `output` file exists before advancing.

**If `mode: parallel`:**
- Before launching, verify that no two agents in the group share an output path. If a collision is detected, abort and report it to the user — do not launch the parallel group.
- Read each agent's skill file content before constructing its Task prompt.
- Fan-out: call Task tool simultaneously for ALL agents in the stage — one Task call per agent in a single response.
- Do NOT advance to the next stage until ALL parallel agents have completed and ALL declared `output` files exist in `context/`.
- If any parallel agent fails (its output file is absent or contains a FAIL marker), stop the pipeline, report which agent failed, and show `context/run.log`.

**Fan-out/fan-in protocol:**

```
ANNOUNCE: "Launching [N] parallel agents for stage [X]: [agent-1 goal], [agent-2 goal], ..."

Log: [TIMESTAMP] [MAS] PARALLEL-START: stage X — agents: [agent1, agent2, ...]

Fan-out: For each agent in the parallel stage, call Task tool simultaneously.
Each Task prompt must include the agent's full skill content + specific input/output paths + project dir.

WAIT: Do not proceed until all N Task calls return.

VERIFY: Check that every declared output file exists.
  - If all exist: log "[TIMESTAMP] [MAS] PARALLEL-END: stage X — all N agents complete" to run.log, advance.
  - If any missing: STOP and report which agent's output is absent. Also check whether any
    unexpected files were written to context/ during this stage and report them alongside
    the missing-output error — this aids cleanup after failure.
```

Each parallel agent's Task prompt must include:
1. The full content of the agent's skill file (read `skills/mas-[agent]/SKILL.md` before calling Task).
2. The agent's specific `goal` from the plan.
3. The specific `output` file path it must write.
4. Paths to all input files it needs.
5. The absolute project directory path.

**Checkpoint after each stage:** Use the structured checkpoint format (see "Checkpoint Format" section below).

### Mode B — Sequential Fallback (no plan)

If `context/design.md` does not contain `## Parallel Execution Plan`, execute the phases declared in the pipeline definition in their declared order, sequentially. This is the baseline mode for all pipelines.

For each phase in the declared order:

1. **Announce:** "Invoking [phase.name] agent — [one-sentence reason]."
2. Read the skill file content: `skills/mas-[phase.skill]/SKILL.md` (check `.mas/skills/mas-[agent].md` first for project-local overrides).
3. Prepare Task prompt: skill content + all `phase.inputs` file paths + `phase.output` path + project directory.
4. Call Task tool with the prepared prompt.
5. Wait for completion.
6. Verify `phase.output` exists in `context/`. If absent: apply retry_rules (see below). If no retry rule applies: STOP and report.
7. Log START and END to `context/run.log`.
8. **Checkpoint:** Use the structured checkpoint format (see "Checkpoint Format" section below). Ask the user to confirm before advancing.

---

## Retry Logic

When a phase fails (its declared output is absent or contains a FAIL marker):

1. Look up `retry_rules` in the pipeline definition.
2. If `on_phase_fail` matches the current phase id:
   a. Increment attempt counter (starts at 1).
   b. If `attempt < max_attempts`: display the QA failure prompt (see "Retry UX" section below) and wait for user choice before re-invoking.
   c. Log each retry: `[TIMESTAMP] [MAS] RETRY: phase=[id] attempt=N/M skill=[retry_skill]`
3. If `attempt == max_attempts` and still failing: **STOP**. Display the max-failures prompt (see "Retry UX" section below) and wait for user choice.
4. If no matching retry rule: **STOP** immediately and report the failure.

---

## Retry UX

### On each QA failure (attempt N of max_attempts)

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
⚠️  QA 실패 (시도 N/3)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
실패 원인:
  [failure summary from qa-report.md]

선택:
  auto     — Developer 자동 재호출 (권장)
  manual   — 직접 수정 후 QA 재실행
  skip     — QA 실패 무시하고 DevOps 진행 (비권장)
  abort    — 중단
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

Handle each choice:
- `auto` → re-invoke `retry_skill` with original inputs PLUS `append_inputs`. (Default if user presses Enter.)
- `manual` → pause and wait; when user signals ready, re-run QA only (skip Developer).
- `skip` → log the skip to `context/run.log` with a WARNING marker, then proceed to the next phase.
- `abort` → stop the pipeline gracefully and show what was saved in `context/`.

### After max_attempts failures

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
❌ QA 3회 실패 — 수동 개입 필요
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
실패 내용: [qa-report.md 요약]
로그: context/run.log

무엇을 도와드릴까요?
  1 — 실패 원인 자세히 분석
  2 — 특정 테스트만 건너뛰기
  3 — 전체 Developer 단계 다시 시작
  4 — 중단
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

Handle each choice:
- `1` → print the full contents of `context/qa-report.md` and `context/run.log`.
- `2` → ask the user which tests to skip; update the QA invocation accordingly and re-run QA.
- `3` → reset the attempt counter to 1 and restart the Developer phase from scratch.
- `4` → stop gracefully.

---

## Progress Header

At the very start of every phase announcement, before invoking the agent, display a progress bar showing where the current phase sits in the total pipeline:

```
[■■■□□□] Phase 3/6 — Developer
```

Rules:
- Use `■` for each phase already completed (including the current one being announced).
- Use `□` for each phase not yet started.
- The total bar length equals the total number of phases (including Reflect).
- Show the current phase number and name after the bar.
- Example for a 6-phase pipeline (5 SDLC phases + Reflect) at Phase 3: `[■■■□□□] Phase 3/6 — Developer`

---

## Checkpoint Format

Use this format at every phase completion checkpoint (both Mode A and Mode B):

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ Phase N 완료 — [Agent Name]
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[3–5줄 결과 요약 — use the SDLC-specific summary format from mas-sdlc if available]

다음 단계: Phase N+1 — [Agent Name] ([what it will do in one sentence])

선택:
  y        — 계속 진행
  n        — 여기서 중단
  r        — 이 단계 재실행 (다른 결과 원할 때)
  e: [내용] — 수정 요청 후 재실행 (예: "e: Python 대신 Go 사용")
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

Handle each choice:
- `y` → proceed to next phase.
- `n` → stop gracefully; show the list of files saved in `context/` so far.
- `r` → re-run the current phase from scratch (do not advance the phase counter).
- `e: <내용>` → append the user's note as a comment to the current phase's output context file, then re-run the phase from scratch.

For the final phase (Reflect), omit the "다음 단계" line. The checkpoint message is instead: "모든 단계 완료."

---

## Reflect Phase (generic self-improvement)

After all domain-defined phases complete, run the Reflect phase.

**Announce:** "Running Reflect phase — analyzing this run and improving skill files."

**Inputs:** All files in `context/` from this run.

**Analysis steps:**

1. Read `context/run.log` — identify which agents needed retries and how many.
2. Read all phase output files — identify mismatches, rework, or recurring friction.
3. For each agent that had issues or produced unclear output, identify what instruction in the skill file was ambiguous or missing.

**Scope classification — decide before touching any file:**

Before touching any file, classify each improvement as one of two scopes:

| Scope | Use when the improvement is... | Action |
|-------|-------------------------------|--------|
| **Project-local** | A language or framework rule; a project convention (commit format, file structure); domain knowledge specific to this codebase | Apply immediately to `.mas/skills/mas-[agent].md` |
| **Global-candidate** | A logic bug fix in the agent's behavior; an error-handling gap; a universal best practice applicable to any project | Write to `.mas/pending.md` only — never auto-apply |

If an improvement could apply to both scopes, default to project-local. Only classify as global-candidate when the behavior change is clearly universal and carries no project-specific assumptions.

**Safety boundaries — hard rules, never violate:**
- NEVER modify `~/.claude/settings.json` (propose only, never touch)
- NEVER modify `~/.claude/skills/mas-*/` automatically (use `/mas-promote`)
- ONLY write to `.mas/skills/` and `.mas/pending.md` automatically
- If no `.mas/` directory exists, create it

**Editing rules:**
- For project-local improvements: write or append to `.mas/skills/mas-[agent].md`. Create the file and directory if they do not exist. Do not commit this file.
- For global-candidate improvements: write to `.mas/pending.md` only — do NOT edit any global skill file.
- Do not apply any improvement if there is no clear evidence of a problem from this run.

**After processing all improvements:**
- Write `context/improvements.md` documenting:
  - Scope (project-local or global-candidate) for each change
  - Which `.mas/skills/` files were edited or created
  - What was changed (before/after or a description)
  - Why (evidence from this run)
- Write `.mas/pending.md` for all global-candidate improvements using the format below.
- If no improvements were identified, write that to `context/improvements.md` and skip both files.

**`.mas/pending.md` format:**

```markdown
# MAS Pending Global Improvements
> Generated: [timestamp] | Project: [cwd]

## [agent-name]
**Evidence:** [what happened in this run]
**Proposed change:** [before/after or description]
**Scope classification:** global (because: [reason])
**settings.json change:** [if any — describe, never auto-apply]
```

**Checkpoint output format:**

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ Phase 6 완료 — Reflect
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[즉시 적용됨 — 이 프로젝트만]
  • .mas/skills/mas-[agent].md 업데이트: [이유]

[검토 필요 — /mas-promote 실행 시 글로벌 반영]
  • mas-[agent]: [변경 내용 요약]

[수동 적용 필요 — settings.json]
  (없으면 생략)

/mas-promote 를 실행하면 글로벌 반영 여부를 선택할 수 있습니다.
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

This is the final checkpoint — no continuation needed.

---

## Hard Gate 시스템

에이전트와 오케스트레이터 모두 반드시 준수해야 하는 게이트입니다. 위반 시 조치가 명시되어 있으며, 예외는 없습니다.

| Gate | 트리거 | 요구 산출물 | 위반 시 조치 |
|------|--------|-------------|-------------|
| G1. 인터뷰 선행 | 파이프라인 시작 | `context/interview.md` | PM 에이전트 호출 금지 |
| G2. PRD 승인 | Phase 1 완료 | 사용자 승인 | Architect 호출 금지 |
| G3. 설계 승인 | Phase 2 완료 | 사용자 승인 | Developer 호출 금지 |
| G4. TDD Iron Law | Developer 구현 중 | 실패 테스트 로그 → 구현 코드 | 테스트 없는 코드 삭제 후 재시작 |
| G5. 루트코즈 선행 | QA 실패 발견 | 가설 3개 + 증거 수집 결과 | 수정 제안 금지, 분석으로 복귀 |
| G6. 검증 후 완료 선언 | Phase 완료 보고 | fresh 검증 명령 실행 결과 | 증거 없이 PASS/SUCCESS 표현 금지 |
| G7. context/ 커밋 금지 | DevOps 커밋 | staged 파일에 context/ 없음 | 즉시 unstage, 커밋 중단 |
| G8. 글로벌 스킬 직접 수정 금지 | Reflect 개선 적용 | .mas/pending.md만 작성 | 글로벌 수정 즉시 되돌림 |

**Gate 운영 원칙:**
1. **진실성/검증 > 속도** — 검증 없이 빨리 끝내는 것보다 확인하고 느리게 끝내는 게 낫다
2. **안전/품질 > 편의** — TDD, 루트코즈 분석은 "간단해 보여도" 생략 불가
3. **프로세스 라우팅 > 즉흥 실행** — 체크포인트를 건너뛰는 것은 절대 허용하지 않는다

---

## 규칙 충돌 해결 우선순위

에이전트가 두 규칙 사이에서 판단해야 할 때 적용하는 우선순위표입니다.

| # | 충돌 상황 | 우선 규칙 | 운영 규정 |
|---|-----------|-----------|-----------|
| 1 | 설계 승인 전인데 버그 발견 | 디버깅(분석만) 우선 | 긴급 버그도 원인조사만 하고, 코드 변경은 승인 후에 |
| 2 | TDD vs 긴급 핫픽스 압박 | TDD 우선 | 긴급도 예외 아님, 최소 실패 테스트 먼저 |
| 3 | TDD 위반 코드가 이미 많이 작성됨 | TDD 우선 (삭제 후 재시작) | 양과 무관하게 폐기, test-first로 재진입 |
| 4 | 실행 중 플랜이 틀린 것 발견 | 즉시 중단 우선 | 멈추고 플랜 재검토, 계속 진행 금지 |
| 5 | 진행 보고 압박 vs 검증 미완료 | 검증 우선 | 성공 표현은 fresh 검증 결과 첨부 시에만 |
| 6 | 빠른 완성 vs QA 재실행 | QA 우선 | skip은 가능하나 run.log에 WARNING 기록 |

---

## Verification-before-Completion (검증 후 완료 선언)

**모든 에이전트와 오케스트레이터에 적용되는 규칙입니다.**

```
증거 없는 완료/성공/통과 표현은 금지합니다.
```

구체적으로:
- 에이전트가 "END: SUCCESS"를 기록하려면, **직전에 실행한 검증 명령의 실제 출력**이 있어야 한다
- 오케스트레이터가 "Phase N 완료"를 표시하려면, **출력 파일이 존재하고 FAIL 마커가 없음**을 확인해야 한다
- QA가 "PASS"를 기록하려면, **실제 테스트 실행 결과**가 qa-report.md에 포함되어야 한다
- DevOps가 "SUCCESS"를 기록하려면, **git commit 명령의 실제 출력 (해시)**이 있어야 한다

**금지 표현 (증거 없이):**
- "테스트가 통과할 것입니다" → 금지 (실행 결과를 먼저 보여라)
- "구현이 완료되었습니다" → 금지 (테스트 통과 로그를 먼저 보여라)
- "문제없이 커밋되었습니다" → 금지 (커밋 해시를 먼저 보여라)

---

## Token 절약 원칙

토큰 절약은 **짧게 말해서가 아니라 틀리게 일하는 횟수를 줄여서** 달성됩니다.

| 절약 메커니즘 | 방지하는 낭비 |
|---|---|
| 인터뷰 + PRD 승인 게이트 | PM이 잘못 추측 → 전체 파이프라인 재실행 |
| 설계 승인 게이트 | Architect 설계 오류 → Developer 헛작업 |
| TDD Iron Law | 테스트 없는 구현 → QA 실패 → Developer 재호출 |
| 루트코즈 선행 | 추측성 패치 → 재발 → 무한 재시도 루프 |
| 검증 후 완료 선언 | 거짓 완료 → 재작업 루프 |
| 컨텍스트 섹션 발췌 전달 | 불필요한 토큰 소비 |

**Token Budget 정책과의 관계:** Task 프롬프트 구성 정책(스킬 전문 + 컨텍스트 섹션만)은 **입력 토큰**을 줄이는 전략이고, Hard Gate는 **재작업 토큰**을 줄이는 전략입니다. 둘 다 필요합니다.

---

## Orchestration Principles

- **Transparency first:** Announce every agent invocation with a one-sentence reason before invoking it.
- **No silent failures:** If a Task invocation returns nothing or an error, log it, report it to the user, and stop.
- **Checkpoints are mandatory:** Do not skip any checkpoint. User confirmation is required at each phase boundary.
- **Context files are the contract:** Agents communicate only through files in `context/`. Never pass information through memory or inline text between phases.
- **Self-improvement is bounded:** Reflect phase edits must be justified by evidence from `context/run.log` and the output files. Do not speculate.
- **Parallel outputs are non-overlapping:** Before launching any parallel group, verify that no two agents in the group share an output path. If a collision is detected, abort and report it to the user — do not launch the parallel group.
