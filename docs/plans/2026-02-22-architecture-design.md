# Multi-Agent System Architecture Design
> Created: 2026-02-22

## Goal
SDLC 전체 자동화 시스템 — 주제를 입력하면 PRD 작성 → 구현 → 테스트 → Git 커밋 → PR 생성 → 머지 → 검증까지 자동으로 수행. **이 시스템 자체를 이 시스템으로 구축한다 (메타 프로젝트).**

## Design Principles
1. **예측가능성 > 속도** — 투명한 단계별 실행, 블랙박스 없음
2. **단순함** — 에이전트 하나 = 마크다운 프롬프트 파일 하나
3. **필요할 때만 로드** — Orchestrator가 판단해서 해당 에이전트만 활성화
4. **명시적 지시** — 각 에이전트 시스템 프롬프트가 역할을 명확히 정의
5. **투명성** — Orchestrator가 매 단계 왜 이 에이전트를 호출하는지 로그 출력
6. **중단 가능** — 각 에이전트 호출 사이에 사용자 개입 가능한 체크포인트
7. **실패 격리** — 한 에이전트 실패가 전체 파이프라인을 죽이지 않음

## Architecture Overview

```
[사용자] → "결제 모듈 만들어줘"
    ↓
[Orchestrator Agent]  ← 핵심 두뇌 (LLM이 곧 상태머신)
  - 전체 상태 관리
  - 어떤 도메인 에이전트를 쓸지 tool call로 결정
  - 에이전트 결과를 받아 다음 단계 판단
    ↓ tool calls
┌─────────────────────────────────────┐
│  Domain Agents (마크다운 프롬프트)   │
│                                     │
│  [PM Agent]      PRD 작성           │
│  [Architect]     설계 결정          │
│  [Developer]     코드 구현          │
│  [QA Agent]      테스트 작성/실행   │
│  [DevOps Agent]  git/PR/머지        │
└─────────────────────────────────────┘
    ↓ 공유 상태
[Project Context Store]  (파일시스템)
  - PRD, 설계문서, 코드 변경사항
  - 에이전트 간 유일한 공유 레이어
```

## Agent Structure (공통 패턴)

```
1. Context 읽기    → Project Context Store에서 관련 문서 로드
2. LLM 호출       → 시스템 프롬프트 = 도메인 페르소나 (Anthropic SDK)
3. Tool 실행 루프  → LLM이 tool call → 실행 → 결과 → 다시 LLM
4. 결과 저장       → Context Store에 아티팩트 저장 후 Orchestrator에 반환
```

## Domain Agents & Tools

| 에이전트 | 역할 | 핵심 Tools |
|---------|------|-----------|
| PM | PRD 작성 | `web_search`, `write_doc` |
| Architect | 설계 결정 | `read_codebase`, `write_doc` |
| Developer | 코드 구현 | `read_file`, `write_file`, `bash` |
| QA | 테스트 작성/실행 | `run_tests`, `read_coverage` |
| DevOps | git/PR/머지 | `git_*`, `gh_pr_*` |

## Orchestrator Logic (의사코드)

```python
tools = [pm_agent, architect_agent, developer_agent, qa_agent, devops_agent,
         read_context, human_input]

while True:
    response = llm.call(system="오케스트레이터 프롬프트", tools=tools)
    if response.stop_reason == "end_turn":
        break
    for tool_call in response.tool_calls:
        result = execute(tool_call)
        conversation_history.append(result)

# 순차: PM → Architect → Developer (의존성 있을 때)
# 병렬: Developer + QA 동시 (독립적일 때)
# 재시도: QA 실패 → Developer 다시
# 에스컬레이션: 3번 실패 → human_input
```

## Integration with Claude Code

```
Claude Code (인터페이스)
    ↓ /orchestrate "주제"        ← 커스텀 스킬
    ↓ hooks/pre-tool-use.sh      ← 로깅/비용 추적/안전장치
    ↓ Orchestrator (Python SDK)  ← 두뇌
    ↓ agents/*.md                ← 에이전트 프롬프트
    ↓ MCP Server                 ← git/gh/bash 실제 실행
```

| 레이어 | 역할 | 형태 |
|-------|------|------|
| 스킬 | 진입점, 사용자 인터페이스 | 마크다운 |
| 훅 | 로깅, 비용 추적, 안전장치 | 쉘 스크립트 |
| Orchestrator | 판단 두뇌 | Python ~200줄 |
| 에이전트 프롬프트 | 도메인 지식 | 마크다운 |
| MCP Server | 실제 도구 실행 | Python/TS ~100줄 |

## Reference
- Superpowers: 예측가능성과 단순함의 레퍼런스 (omo보다 느리지만 오류 없음)
- Anthropic SDK: 에이전트 직접 spawning
- Claude Code: 오케스트레이터 인터페이스
