# Session Handoff — Multi-Agent System Project
> 2026-02-22 브레인스토밍 세션 요약

## 무엇을 만드나
SDLC 전체 자동화 멀티에이전트 시스템.
**주제 입력 → PRD → 구현 → 테스트 → Git → PR → 머지 → 검증** 자동화.
메타 목표: **이 시스템 자체를 이 시스템으로 구축한다.**

## 핵심 결정사항
- **LLM이 곧 오케스트레이터** — 순서를 코드로 하드코딩하지 않음, LLM이 tool call로 판단
- **에이전트 = 마크다운 파일** — 프레임워크 없음, 프롬프트 파일이 곧 에이전트
- **Anthropic SDK + Claude Code** 조합 — SDK로 서브에이전트 직접 spawning, Claude Code가 인터페이스
- **예측가능성 > 속도** — omo는 빠르지만 블랙박스, Superpowers처럼 투명하고 예측가능하게
- **공유 상태 = 파일시스템** — Context Store는 단순하게 파일로

## 도메인 에이전트 5개
PM / Architect / Developer / QA / DevOps

## 설계 문서
`docs/plans/2026-02-22-architecture-design.md`

## 다음 세션에서 할 일
1. `superpowers:writing-plans` 스킬로 구현 계획 작성
2. 구현 순서 제안:
   - [ ] Orchestrator 코어 (Python, ~200줄)
   - [ ] 에이전트 프롬프트 5개 (마크다운)
   - [ ] MCP Server (도구 실행 레이어)
   - [ ] Claude Code 스킬 (`/orchestrate`)
   - [ ] 훅 (로깅, 비용 추적)
3. 첫 번째 테스트: 이 시스템 자체의 TODO 앱을 만들어보기

## 레퍼런스
- Superpowers 플러그인: `~/.claude/plugins/cache/superpowers-marketplace/`
- Anthropic SDK 문서: https://docs.anthropic.com
