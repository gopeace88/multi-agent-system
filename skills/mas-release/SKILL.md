---
name: mas-release
description: MAS 플러그인의 현재 상태를 안정 버전으로 태깅한다. /mas-promote 로 글로벌 반영 후 사용.
---

# /mas-release

MAS 플러그인의 현재 스킬 상태를 git tag로 마킹합니다.
롤백 지점을 만들거나, 안정 버전을 공유할 때 사용합니다.

## 실행 조건 확인

1. 플러그인 루트 찾기:
   ```bash
   PLUGIN_ROOT=$(readlink -f ~/.claude/skills/mas/SKILL.md | xargs dirname | xargs dirname | xargs dirname)
   ```

2. 대기 중인 개선사항 확인:
   ```bash
   cat .mas/pending.md 2>/dev/null
   ```
   pending.md 에 미처리 항목이 있으면 경고:
   ```
   ⚠️  .mas/pending.md 에 반영 안 된 개선 제안이 있습니다.
   /mas-promote 를 먼저 실행하시겠습니까? (y/n)
   ```

3. 현재 버전 확인:
   ```bash
   git -C "$PLUGIN_ROOT" tag --sort=-v:refname | head -5
   git -C "$PLUGIN_ROOT" log --oneline -5
   ```
   현재 최신 태그와 그 이후 커밋 수를 보여준다.

## 버전 선택

현재 태그가 없으면 v0.1.0 제안.
있으면 마지막 태그 기준으로 다음 버전 제안:
- 자가개선 커밋만 있으면: patch (v1.0.0 → v1.0.1)
- 새 기능 커밋 있으면: minor (v1.0.0 → v1.1.0)
- breaking change 있으면: major (v1.0.0 → v2.0.0)

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🏷️  MAS Release
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
최근 변경사항:
  [git log 요약 — 마지막 태그 이후 커밋들]

제안 버전: v[X.Y.Z]

버전 입력 (엔터 = 제안 버전 사용):
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

## 태깅 실행

```bash
git -C "$PLUGIN_ROOT" tag -a "v[version]" -m "MAS v[version] - [한 줄 요약]"
```

완료 후:
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ v[version] 태그 생성 완료
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
롤백 방법:
  git -C [PLUGIN_ROOT] checkout v[이전버전]
  bash [PLUGIN_ROOT]/install.sh

공유하려면:
  git -C [PLUGIN_ROOT] push origin v[version]
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```
