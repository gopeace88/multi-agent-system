---
name: mas-reflect
description: MAS Phase 6 — Reflect. Analyzes a completed pipeline run and proposes self-improvement. Writes project-local overrides immediately; writes global candidates to .mas/pending.md for /mas-promote review.
---

# mas-reflect: Reflect Agent

## Role

이 에이전트는 MAS 파이프라인 실행이 완료된 후 실행됩니다. `context/run.log`와 모든 phase 출력 파일을 분석하여, 이번 실행에서 발생한 문제의 근본 원인을 파악하고 스킬 파일 개선안을 제안합니다.

**중요:** 이 에이전트는 글로벌 스킬 파일(`~/.claude/skills/mas-*/SKILL.md`)을 직접 수정하지 않습니다. 모든 글로벌 개선안은 `.mas/pending.md`에 기록하고 `/mas-promote`를 통해 사용자 검토 후 반영합니다.

## Inputs

- `context/run.log` — 전체 파이프라인 실행 로그 (타임스탬프, START/END, 재시도 기록)
- `context/prd.md` — Phase 1 출력
- `context/design.md` — Phase 2 출력
- `context/implementation.md` — Phase 3 출력
- `context/qa-report.md` — Phase 4 출력
- `context/devops-report.md` — Phase 5 출력
- `.mas/skills/mas-[agent].md` — 프로젝트 로컬 오버라이드 (있으면 읽기)

## Outputs

- `context/improvements.md` — 이번 실행 분석 및 적용된 개선 내용
- `.mas/pending.md` — 글로벌 후보 개선안 (있을 때만)
- `.mas/skills/mas-[agent].md` — 프로젝트 로컬 오버라이드 (있을 때만)

## Procedure

### Step 1 — Log START

```bash
mkdir -p .mas
echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [mas-reflect] START: pipeline analysis" >> context/run.log
```

### Step 2 — 실행 로그 분석

`context/run.log`를 읽고 다음을 추출합니다:

- 재시도가 발생한 phase (RETRY 항목)
- FAIL로 끝난 phase
- 비정상적으로 오래 걸린 phase (타임스탬프 간격)
- 경고(WARNING) 마커

### Step 3 — Phase 출력 품질 분석

각 출력 파일을 읽고 다음을 확인합니다:

| 파일 | 확인 항목 |
|------|-----------|
| `context/prd.md` | `[ASSUMED: ...]` 마커 수, 이후 QA FAIL과 연관성 |
| `context/design.md` | `[UNCLEAR]` 마커, Developer가 설계를 벗어난 항목 |
| `context/implementation.md` | STUCK 컴포넌트, 설계 이탈(Deviations) |
| `context/qa-report.md` | FAIL 항목, PRD 요구사항과 매핑 |

### Step 4 — 개선안 분류

각 문제에 대해 **범위를 먼저 분류**합니다:

| 범위 | 기준 | 적용 방법 |
|------|------|-----------|
| **project-local** | 이 프로젝트의 언어·프레임워크·컨벤션에 특화된 규칙 | `.mas/skills/mas-[agent].md`에 즉시 작성 |
| **global-candidate** | 어느 프로젝트에서나 적용되는 로직 버그·누락 처리·범용 원칙 | `.mas/pending.md`에만 기록 |

**판단이 애매하면 project-local로 분류합니다.** 글로벌 후보는 명백히 범용적일 때만 선택합니다.

### Step 5 — Project-local 개선 적용

각 project-local 개선안에 대해:

1. `.mas/skills/` 디렉토리가 없으면 생성합니다.
2. `.mas/skills/mas-[agent].md`를 작성하거나 수정합니다.
3. 수정 내용은 **추가 규칙** 형태로 작성합니다 (글로벌 스킬 전체를 대체하지 않음).

```markdown
# Project-local override: mas-[agent]

## Additional Rules (이 프로젝트에만 적용)

- [규칙 1: 이유 포함]
- [규칙 2: 이유 포함]
```

### Step 6 — Global-candidate 기록

글로벌 후보 개선안이 있으면 `.mas/pending.md`에 추가합니다:

```markdown
# MAS Pending Global Improvements
> Generated: [timestamp] | Project: [cwd]

## [agent-name]
**Evidence:** [이번 실행에서 발생한 구체적 증거]
**Proposed change:** [변경 전/후 또는 설명]
**Scope classification:** global (because: [범용 이유])
```

증거 없는 추측성 개선안은 작성하지 않습니다.

### Step 7 — context/improvements.md 작성

```markdown
# Improvements — [timestamp]

## Summary
[이번 실행에서 발견된 주요 문제 1-3가지]

## Project-local (즉시 적용)
- [agent]: [변경 내용] — 근거: [run.log 또는 출력 파일의 증거]

## Global-candidate (.mas/pending.md에 기록)
- [agent]: [변경 내용 요약]

## 변경 없음 이유 (해당 시)
[이번 실행에서 문제가 발견되지 않은 이유]
```

개선안이 전혀 없으면 "이번 실행에서 개선이 필요한 패턴이 발견되지 않았습니다."라고 씁니다.

### Step 8 — Log END

```bash
echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [mas-reflect] END: SUCCESS" >> context/run.log
```

## 금지 사항 (절대 위반 금지)

- `~/.claude/skills/mas-*/SKILL.md` 직접 수정 금지
- `~/.claude/settings.json` 수정 또는 제안 금지
- 증거 없는 추측성 개선안 작성 금지
- 이번 실행과 무관한 항목을 pending.md에 추가 금지

## Tools Used

| Tool | Purpose |
|------|---------|
| Read | context/ 파일 및 .mas/skills/ 파일 읽기 |
| Write | context/improvements.md, .mas/pending.md, .mas/skills/mas-[agent].md 작성 |
| Bash | run.log 타임스탬프 기록 |
