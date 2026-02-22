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

- If user replies `y`: proceed to pipeline execution.
- If user replies `수정: <새 목표>`: replace the goal with the new text and confirm again.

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
2. Load the pipeline definition from **mas-sdlc**.
3. Pass the confirmed goal text as input to Phase 1 (PM agent).
4. Execute the pipeline using **mas-core** according to its execution engine rules.

That is all. All orchestration logic lives in mas-core. All pipeline structure lives in mas-sdlc.

**Note on agent invocation:** Before constructing a Task prompt for any agent, read `skills/mas-[agent]/SKILL.md` and include its full content directly in the Task prompt. The orchestrator passes each agent's full skill file content directly — agents do not load their own skill files.
