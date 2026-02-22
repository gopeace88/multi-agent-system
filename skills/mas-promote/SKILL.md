---
name: mas-promote
description: .mas/pending.md 의 개선 제안을 검토하고 글로벌 스킬에 반영한다. Phase 6 실행 후 사용.
---

# /mas-promote

Phase 6가 제안한 글로벌 개선사항을 검토하고 선택적으로 반영합니다.

## 실행 조건

`.mas/pending.md` 가 없으면: "반영할 대기 중인 개선사항이 없습니다."

## 워크플로우

1. `.mas/pending.md` 읽기
2. 각 제안마다 순서대로:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📋 개선 제안 N/총개수 — [agent-name]
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
근거: [evidence]
변경 내용:
  전: [before]
  후: [after]

선택:
  y     — 글로벌 반영 (이 프로젝트 + 모든 미래 프로젝트에 적용)
  n     — 건너뛰기
  local — 이 프로젝트에만 적용 (.mas/skills/ 에 저장)
  edit  — 내용 수정 후 반영
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

3. `y` 선택 시:
   - 플러그인 루트 찾기: `readlink -f ~/.claude/skills/mas/SKILL.md` 로 심링크 역추적
   - `PLUGIN_ROOT=$(readlink -f ~/.claude/skills/mas/SKILL.md | xargs dirname | xargs dirname | xargs dirname)`
   - Edit tool로 해당 `skills/mas-[agent]/SKILL.md` 수정
   - `git -C "$PLUGIN_ROOT" add skills/`
   - `git -C "$PLUGIN_ROOT" commit -m "improve(global): [agent] - [what and why]"`

4. `n` 선택 시: 해당 항목을 건너뛰고 다음 제안으로 이동.

5. `local` 선택 시: `.mas/skills/mas-[agent].md` 에 해당 변경 내용을 적용. 커밋하지 않음.

6. `edit` 선택 시: 사용자에게 수정할 내용을 물어본 후, 수정된 내용으로 글로벌 반영 (`y` 와 동일한 절차).

7. `settings.json` 변경 제안이 있으면:
   제안 내용만 출력. 절대 자동 수정하지 않음.
   "`~/.claude/settings.json` 에 다음을 수동으로 추가하세요: [내용]"

8. 모든 제안 처리 후:
   - 반영된 항목을 `.mas/pending.md` 에서 제거 (처리된 항목이 모두 제거되면 파일 삭제)
   - 요약 출력:

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ mas-promote 완료
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ [N]개 글로벌 반영 | 📁 [M]개 로컬 적용 | ⏭ [K]개 건너뜀
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```
