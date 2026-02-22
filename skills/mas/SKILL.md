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

## Phase 0: Brainstorming & Planning (orchestrator 직접 실행)

**이 단계는 오케스트레이터가 사용자와 직접 대화합니다. 서브에이전트에게 위임하지 않습니다.**

서브에이전트(Task)는 사용자와 직접 대화할 수 없으므로, 파이프라인 시작 전에 오케스트레이터가 충분한 대화를 통해 요구사항을 확정합니다. 이 과정을 생략하거나 축소하면 안 됩니다 — **여기서 투자한 시간이 이후 Phase 전체의 재작업을 방지합니다.**

---

### Step 0-1: Goal Intake

#### Goal이 없거나 비어 있으면:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🚀 MAS — Multi-Agent SDLC Automation
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
자동화할 목표를 알려주세요.

예시:
  /mas "TODO CLI 앱 만들어줘"
  /mas "현재 프로젝트에 결제 모듈 추가해줘"
  /mas "이 코드베이스에 인증 시스템 구현해줘"
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

Stop. 목표가 제공될 때까지 진행하지 않습니다.

#### Goal이 모호하면 (5단어 미만 또는 동사 없음):

바로 다음 단계(Step 0-2)로 진행합니다. 모호한 목표는 탐색 질문으로 구체화됩니다.

#### Goal이 명확하면:

바로 다음 단계(Step 0-2)로 진행합니다.

---

### Step 0-2: 탐색적 대화 (Brainstorming)

**한 번에 질문 하나.** AskUserQuestion 대량 배치가 아니라, 자연스러운 대화로 진행합니다.

#### 1) 프로젝트 컨텍스트 파악

먼저 현재 프로젝트 상태를 확인합니다:
- `ls`, `git log --oneline -5`, 주요 파일/디렉토리 구조를 Bash/Glob으로 빠르게 읽는다
- 기존 코드베이스가 있으면 그 패턴을 존중한다

그 다음, 목표에서 아직 불명확한 **가장 중요한 한 가지**를 질문합니다:

```
[목표 이해 요약 1-2줄]

확인하고 싶은 게 있습니다:
[질문 — 가능하면 선택지 2-3개 제시]
```

**질문 순서 가이드 (상황에 따라 건너뛰기 가능):**
1. 누가 쓰나요? (대상 사용자, 실행 환경)
2. 어떤 기술 스택을 선호하나요? (또는 Architect에게 맡길까요?)
3. 기존 코드에 추가인가요, 새 프로젝트인가요?
4. 우선순위는? (빠른 완성 / 견고함 / 확장성)
5. 필수 연동이 있나요? (DB, 외부 API, 인증)
6. 절대 하지 말아야 할 것은? (명시적 제외 범위)

**규칙:**
- 한 메시지에 질문 하나만 한다. 사용자 답변을 듣고 다음 질문을 결정한다.
- 이미 목표에 명시된 내용은 묻지 않는다.
- 사용자가 "알아서 해" 또는 "Architect가 결정해"라고 하면 즉시 해당 항목을 넘긴다.
- 3~6개 질문이면 충분하다. 과도하게 묻지 않는다.

#### 2) 접근법 제안

충분한 정보가 모이면, **2-3가지 접근법**을 간결하게 제시합니다:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📋 접근법 제안
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

**A) [접근법 이름]** (권장)
- [핵심 기술/구조 1줄]
- 장점: [1줄]
- 단점: [1줄]

**B) [접근법 이름]**
- [핵심 기술/구조 1줄]
- 장점: [1줄]
- 단점: [1줄]

권장 이유: [왜 A를 추천하는지 1-2줄]

어떤 접근법이 좋을까요? (A / B / 다른 제안)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

사용자가 선택하면 다음으로 진행합니다.

**접근법이 하나만 명확할 때:** 대안이 의미 없는 단순 프로젝트라면 접근법 제안을 생략하고 바로 설계 요약으로 진행합니다.

---

### Step 0-3: 설계 요약 및 승인

선택된 접근법을 바탕으로 **200-300자 이내의 설계 요약**을 보여줍니다:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📐 설계 요약
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

**프로젝트:** [이름]
**목표:** [1줄]
**기술 스택:** [언어, 프레임워크, 주요 라이브러리]
**구조:**
  [핵심 컴포넌트 3-5개, 각 1줄]

**Must:**
  - [핵심 요구사항 1]
  - [핵심 요구사항 2]
  ...

**Won't (YAGNI):**
  - [명시적 제외 1]

**예상 파일 수:** ~[N]개
**예상 복잡도:** [낮음/중간/높음]

이대로 진행할까요?
  y — 파이프라인 시작
  e: [수정] — 수정 후 다시 보기
  q — 중단
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

- **y**: `context/interview.md` 작성 후 파이프라인 시작
- **e: [내용]**: 피드백 반영하여 설계 요약 재표시
- **q**: 중단

**Hard Gate (G2 전제조건):** 이 승인 없이 Phase 1 (PM)을 시작하면 안 됩니다.

---

### Step 0-4: context/interview.md 작성

승인 후, 대화 내용 전체를 구조화하여 `context/interview.md`에 기록합니다:

```bash
mkdir -p context
```

Use **Write** to create `context/interview.md`:

```markdown
# User Interview & Design Brief

## Goal
[confirmed goal text]

## Context
- Project type: [new / existing codebase]
- Target users: [answer]
- Environment: [answer]

## Design Decisions
- Language/framework: [answer or "Architect decides"]
- Architecture approach: [selected approach name + 1줄 설명]
- Priority: [빠른 완성 / 견고함 / 확장성]

## Requirements (user-confirmed)
### Must
- [requirement 1]
- [requirement 2]

### Won't (YAGNI)
- [excluded item 1]

## Constraints
- [hard constraint 1, if any]

## Open Questions (Architect가 결정)
- [architect에게 위임된 항목, if any]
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

1. Run **Phase 0: Brainstorming & Planning** (above):
   - Step 0-1: Goal Intake
   - Step 0-2: 탐색적 대화 (한 번에 질문 하나, 접근법 제안)
   - Step 0-3: 설계 요약 및 사용자 승인
   - Step 0-4: `context/interview.md` 작성
2. Load the pipeline definition from **mas-sdlc**.
3. Pass the confirmed goal text **and** `context/interview.md` content as input to Phase 1 (PM agent).
4. Execute the pipeline using **mas-core** according to its execution engine rules.

That is all. All orchestration logic lives in mas-core. All pipeline structure lives in mas-sdlc.

**Note on agent invocation:** Before constructing a Task prompt for any agent, read `skills/mas-[agent]/SKILL.md` and include its full content directly in the Task prompt. The orchestrator passes each agent's full skill file content directly — agents do not load their own skill files.
