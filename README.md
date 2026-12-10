# dev-team 스켈레톤

개발파트 저장소용 Claude Code 공유 설정입니다.

> **처음이신가요?** 새 프로젝트 시작·신규 팀원 온보딩 절차는 [ONBOARDING.md](ONBOARDING.md)를 보세요.
> **이미 운영 중인 repo에 도입하려면** [docs/apply-to-existing-repo.md](docs/apply-to-existing-repo.md)를 보세요.

## 설계 원칙 (팀 공유의 핵심)

1. **설정은 저장소(repo)에 커밋한다.** 개인 `~/.claude`가 아니라 프로젝트의
   `.claude/`·`.mcp.json`에 두어 팀원 전원이 같은 환경을 쓴다.
2. **`CLAUDE.md`는 얇게.** 200줄 이하, 담당자 지정, 코드처럼 리뷰. 상세는 별도 파일로.
3. **반복 강제는 CLAUDE.md가 아니라 hooks로.** lint/test는 결정적 스크립트로 실행.
4. **자체 완결형.** 외부 플러그인 없이 동작. 플러그인은 선택적 강화.

## 구성

```
.claude/
  CLAUDE.md                 # 얇은 인덱스형 프로젝트 지침 (담당자 지정, 코드처럼 리뷰)
  settings.json             # 팀 공유 hooks + 권한 (커밋 대상)
  settings.local.json.example  # 개인별 설정 예시 (실제 파일은 gitignore)
  hooks/
    format-and-lint.sh      # PostToolUse: 편집 파일 포맷/lint (품질 게이트)
    run-tests.sh            # Stop: 완료 전 테스트 실행 (실패 시 차단)
  skills/
    plan-then-build/        # 코드 전에 계획 → 승인 → 구현 (가벼운 워크플로우)
    pr-checklist/           # PR 올리기 전 자체 점검
    doc-draft/              # (문서) 기술·업무 문서 초안 작성
    planning-doc/           # (기획) 기획서·제안서 표준 구조 작성
    meeting-notes/          # (문서) 회의록을 결정·액션아이템 중심 정리
.mcp.json                   # 프로젝트 MCP (context7)
CONTEXT.md                  # 도메인/아키텍처 한 장 요약
docs/adr/                   # 아키텍처 결정 기록(ADR)
Makefile                    # hooks가 호출하는 lint/test/typecheck 타깃 (스택에 맞게 채움)
.github/                    # 이슈 템플릿 + 라벨(labels.yml) + 라벨동기화/프로젝트자동화 워크플로우
scripts/setup.sh            # 초기 설정 자동화 (조직·Project 번호·Discussions URL·프로젝트명 치환)
ONBOARDING.md               # 프로젝트 시작 & 신규 팀원 온보딩 가이드
```

## 활성화 체크리스트

1. `.claude/`, `.mcp.json`, `Makefile`, `CONTEXT.md`, `docs/`를 저장소 루트에 복사
2. `chmod +x .claude/hooks/*.sh`
3. **Makefile 타깃 채우기** — 예: Node면 `lint: eslint .`, `test: vitest run`;
   Python이면 `lint: ruff check .`, `test: pytest`
4. `.gitignore`에 `.claude/settings.local.json` 추가
5. `CONTEXT.md`와 `CLAUDE.md`의 `<!-- 담당자 -->`, 프로젝트명 채우기
6. 커밋 후 팀원에게 공유

## 이슈 · 라벨 · 프로젝트 자동화 (.github)

이슈는 GitHub Issues로 관리하며 `.github/`가 표준을 강제합니다.

- **이슈 템플릿**(`ISSUE_TEMPLATE/`): 유형별 폼. 제목이 접두어로 시작합니다 —
  `[Bug]`, `[Feature]`, `[Enhancement]`, `[Docs]`, `[Security]`, `[Discussion]`.
- **라벨**(`labels.yml`): 라벨의 단일 소스. `main`에 푸시하면 워크플로우가 자동 동기화하므로,
  GitHub UI에서 임의로 만들지 말고 `labels.yml`을 고칩니다.
- **프로젝트 자동화**(`workflows/project-automation.yml`): 이슈 생성 시 조직 Project에 등록하고
  제목 접두어→라벨/Issue Type, 담당자(작성자), Status(긴급=To Do/그 외 Backlog),
  완료 목표일(본문 `YYYY-MM-DD`)을 자동 설정. **긴급**은 본문 체크박스 `- [X] 긴급 처리가 필요합니다`.

> ⚠️ 이 워크플로우는 조직/프로젝트가 하드코딩(`MBC-Info-Systems`, Project #9)되어 있고
> 시크릿 `PROJECT_PAT`가 필요합니다. 새 repo 적용 절차는 [ONBOARDING.md](ONBOARDING.md) 참고.

Claude가 이슈를 만들 땐 `issue-draft` 스킬로 위 규칙에 맞는 초안을 작성합니다.

## 권장 플러그인: superpowers (이 repo에 사전 선언됨)

이 스켈레톤은 플러그인 없이도 동작하지만, **팀의 AI 워크플로우 규율을 강화**하기 위해
`superpowers`를 [.claude/settings.json](.claude/settings.json)에 **권장 플러그인으로 미리 선언**해
두었습니다(`extraKnownMarketplaces` + `enabledPlugins`). superpowers는
brainstorm→worktree→plan→TDD 파이프라인으로, 코드를 성급히 쓰기 전에 계획·검증 단계를
강제합니다 — AI 활용이 익숙하지 않은 팀일수록 효과가 큽니다.

**동작 방식 (중요):**
- 팀원이 이 repo 폴더를 **신뢰(trust)** 하면, Claude Code가 "이 마켓플레이스/플러그인을
  설치할까요?"라고 **1회 묻습니다**. clone만으로 조용히 설치되지 않습니다(의도된 보안 경계).
- 거절해도 baseline(skills·hooks·MCP)은 그대로 동작합니다.

**끄고 싶으면:** `enabledPlugins`의 해당 줄을 `false`로 바꾸거나, 두 블록을 삭제하세요.

### 그 외 선택지 (개인 취향)
- **mattpocock/skills** — `/tdd`, `/grill-me`, `/diagnosing-bugs` 등 낱개 스킬.

## hooks 동작 요약

- **편집할 때마다**(`Edit`/`Write`) `format-and-lint.sh`가 해당 파일을 포맷하고
  lint 결과를 알림(기본은 비차단 — 차단하려면 스크립트의 주석 참고).
- **작업을 끝내려 할 때**(`Stop`) `run-tests.sh`가 `make test`를 돌리고,
  실패하면 완료를 막고 Claude에게 수정하도록 피드백합니다(결정적 게이트).
- **작업을 끝내려 할 때**(`Stop`) `secrets-scan.sh`가 gitleaks로 작업 트리의
  시크릿/자격증명 유출(.env, API 키 하드코딩 등)을 스캔하고, 발견 시 완료를 막습니다
  (gitleaks 미설치면 안내만 하고 통과 — `brew install gitleaks`로 활성화).
