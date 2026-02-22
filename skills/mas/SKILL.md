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

## Goal Intake (run before loading the pipeline)

Before loading any pipeline, qualify the goal using the rules below.

### Case 1 — Goal is empty or missing

```
MAS에 오신 걸 환영합니다. 자동화할 목표를 알려주세요.

예시:
  /mas "TODO CLI 앱 만들어줘"
  /mas "현재 프로젝트에 결제 모듈 추가해줘"
  /mas "이 코드베이스에 인증 시스템 구현해줘"
```

Stop here. Do not start the pipeline until the user provides a goal.

### Case 2 — Goal is vague (fewer than 5 words OR contains no verb)

Ask 2–3 clarifying questions before proceeding:

```
목표를 더 구체화하겠습니다.

1. 어떤 기능을 만드나요? (예: "사용자 로그인", "파일 업로드 API")
2. 어떤 언어/프레임워크를 사용하나요? (모르면 Architect가 결정)
3. 기존 코드베이스에 추가하나요, 아니면 새 프로젝트인가요?
```

Stop here. Do not start the pipeline until the user answers.

### Case 3 — Goal is clear

Confirm the understood goal before starting:

```
목표 확인: "[goal]"
이대로 시작할까요? (y / 수정: <새 목표>)
```

- If user replies `y`: proceed to User Interview.
- If user replies `수정: <새 목표>`: replace the goal with the new text and confirm again.

---

## User Interview (orchestrator 직접 실행 — MANDATORY)

**이 단계는 오케스트레이터가 직접 사용자와 대화합니다. PM 에이전트에게 위임하지 않습니다.**

서브에이전트(Task)는 사용자와 직접 대화할 수 없으므로, 파이프라인 시작 전에 오케스트레이터가 모든 인터뷰를 완료해야 합니다.

### Interview Step 1 — 핵심 질문

목표에서 이미 답이 명시된 항목은 제외하고, 설계에 영향을 주는 미확인 항목만 질문합니다. **AskUserQuestion 툴을 사용**하여 최대 4개 질문을 한 번에 묻습니다.

**질문 후보 (답이 이미 명확하면 생략):**
- 언어/프레임워크 선호 (없으면 Architect가 결정)
- 대상 사용자와 실행 환경 (개인용? 서버? OS?)
- 기존 코드베이스에 추가 vs 새 프로젝트
- 우선순위: 빠른 완성 vs 견고함 vs 확장성
- 필수 연동 (DB, 외부 API, 인증?)

**규칙:**
- 이미 목표에 명시된 내용은 다시 묻지 않습니다.
- 답이 설계를 바꾸지 않는 질문은 생략합니다.
- 4개 초과 시 두 번에 나눠 질문합니다.

### Interview Step 2 — 답변 정리

답변을 받은 후, `context/interview.md`에 정리합니다:

```bash
mkdir -p context
cat > context/interview.md << 'EOF'
# User Interview

## Goal
[confirmed goal text]

## Answers
- Language/framework: [answer or "Architect decides"]
- Environment: [answer]
- New project or existing: [answer]
- Priority: [answer]
- Integrations: [answer or "none"]

## Key constraints
[Any hard constraints that must be passed to PM agent]
EOF
```

이 파일은 PM 에이전트의 Task 프롬프트에 전달됩니다.

---

## Execution Steps

### Step 0: Initialize project context

Before starting the pipeline, create `.claude/CLAUDE.md` in the current working directory. This file is automatically injected into all subagents spawned via Task tool.

Write this file with Bash:
```bash
mkdir -p .claude
cat > .claude/CLAUDE.md << 'EOF'
# MAS Project Context

This project is being automated by MAS (Multi-Agent System).

## Project Directory
[insert actual cwd here]

## Shared State
All agents communicate through context/ files:
- context/prd.md         — Product Requirements (PM output)
- context/design.md      — Technical Design (Architect output)
- context/implementation.md — Implementation summary (Developer output)
- context/qa-report.md   — QA results (QA output)
- context/run.log        — Append-only execution log
- context/improvements.md — Phase 6 improvement proposals
- .mas/pending.md        — Pending global improvements (for /mas-promote)

## Agent Role Assignment

If you are reading this as a Task-spawned subagent:
- You have a specific role assigned in your Task prompt
- Do ONLY what your role specifies
- Write ONLY to the output file specified in your Task prompt
- Append to your per-agent log file: context/run-[agentname].log
- Do not read files not listed in your inputs
- Do not modify source files outside your designated output

If you are the orchestrator (running /mas directly):
- You coordinate agents via Task tool only
- You do NOT write code, edit source files, or implement features
- Delegate ALL implementation to domain agents

## Agent Rules
- Read your inputs from context/ files listed above
- Write your output to the exact context/ file specified in your task
- Append to context/run-[agentname].log: [TIMESTAMP] [AGENT] START/END
- The orchestrator merges per-agent logs into context/run.log after each phase
- Never modify files outside the project directory
- Never commit context/ to git

## MAS Plugin Location
~/.claude/skills/mas-*/SKILL.md
EOF
```

After creating the file, print:
```
📋 .claude/CLAUDE.md 생성됨 — 서브에이전트 컨텍스트 주입 준비 완료
```

Also add `.claude/CLAUDE.md` to `.gitignore` (it is project-runtime state, not source):
```bash
grep -qxF '.claude/' .gitignore 2>/dev/null || echo '.claude/' >> .gitignore
```

1. Run Goal Intake (above) and obtain a confirmed goal.
2. Run User Interview (above) and write `context/interview.md`.
3. Load the pipeline definition from **mas-sdlc**.
4. Pass the confirmed goal text **and** `context/interview.md` content as input to Phase 1 (PM agent).
5. Execute the pipeline using **mas-core** according to its execution engine rules.

That is all. All orchestration logic lives in mas-core. All pipeline structure lives in mas-sdlc.

**Note on agent invocation:** Before constructing a Task prompt for any agent, read `skills/mas-[agent]/SKILL.md` and include its full content directly in the Task prompt. The orchestrator passes each agent's full skill file content directly — agents do not load their own skill files.
