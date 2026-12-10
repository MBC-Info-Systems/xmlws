# 온보딩 & 프로젝트 시작 가이드 (개발파트)

이 스켈레톤으로 **새 프로젝트를 시작**하거나 **신규 팀원이 합류**할 때의 절차입니다.
A는 repo를 처음 세팅하는 관리자용(최초 1회), B는 합류하는 팀원용입니다.

> **이미 코드가 있는 기존 repo에 적용**하는 경우는 절차가 다릅니다 —
> [docs/apply-to-existing-repo.md](docs/apply-to-existing-repo.md)를 따르세요.

---

## A. 새 프로젝트 시작 (repo 관리자 · 최초 1회)

> **빠른 설정:** 아래 2)~3)의 값 치환(조직·Project 번호·Discussions URL·프로젝트명)은
> `./scripts/setup.sh` 가 자동으로 해줍니다(대화형 또는 플래그). GitHub에서 clone 해왔다면
> 조직·Discussions repo는 git remote에서 자동 감지되어 **엔터만 치면 됩니다**. 실행 후엔
> 스크립트가 안내하는 **수동 단계(`PROJECT_PAT` 시크릿, Project 필드 준비 등)만** 처리하면 됩니다.
>
> ```bash
> ./scripts/setup.sh --org 우리조직 --project 3 --repo 우리조직/우리repo --name "프로젝트명"
> ```

### 1) 스켈레톤 가져오기
- 이 repo에서 GitHub **"Use this template"** 로 새 repo를 만들거나, 아래 체크리스트의 파일을 대상 repo에 복사.
- 훅 실행 권한: `chmod +x .claude/hooks/*.sh`
- `.gitignore`에 `.claude/settings.local.json` 포함 확인.

**스켈레톤 파일 체크리스트** — `.claude/CLAUDE.md`의 "설정 지도"와 1:1로 대응합니다.
빠짐없이 복사됐는지 `./scripts/setup.sh`가 실행 시 자동 점검합니다.

| 설정 지도 항목 | 파일/폴더 |
| --- | --- |
| Claude 지침(인덱스) | `.claude/CLAUDE.md` |
| 도메인/아키텍처 개요 | `CONTEXT.md` |
| 아키텍처 결정 기록 | `docs/adr/` |
| 코딩 표준 | `docs/standards.md` |
| 공유 스킬 | `.claude/skills/` (plan-then-build, pr-checklist, issue-draft, doc-draft, planning-doc, meeting-notes) |
| 품질 게이트(hooks) | `.claude/hooks/` + `.claude/settings.json` + `Makefile` (훅이 Makefile 타깃을 호출) |
| 포맷/린트 설정 | `.prettierrc` + `.prettierignore` (TS/JSON — 항상 유지), `pyproject.toml` `[tool.ruff]` (Python), `gradle/spotless.gradle` (Java) — 미사용 스택 파일은 `setup.sh`의 스택 질문이 정리 |
| 포맷/린트 CI 게이트 | `.github/workflows/format-check.yml` (PR마다 `make lint` — 로컬에 도구가 없어도 CI가 잡음) |
| MCP | `.mcp.json` |
| 이슈·라벨·프로젝트 자동화 | `.github/` |
| 초기 설정 스크립트 | `scripts/setup.sh` |
| 온보딩 가이드 | `ONBOARDING.md` |

### 2) 플레이스홀더 채우기
- `.claude/CLAUDE.md` — `<프로젝트명>`, 담당자(owner).
- `CONTEXT.md` — 프로젝트 개요·도메인 용어.
- `docs/standards.md` — 코딩 표준의 `<...>` 항목(언어·커밋 컨벤션·테스트 수준 등)과 문서 끝 "미확정 항목" 체크리스트.
- `Makefile` — `lint`/`format`/`typecheck`/`test`를 팀 스택 명령으로.
  (예: Node `test: npx vitest run`, Python `test: pytest`)

> **참고:** 위 문서들이 TODO/플레이스홀더 상태인 동안에는 hook(`check-project-docs.sh`)이
> 매 턴 Claude에게 "설계·구현 전에 문서부터"를 지시합니다. 그래서 새 repo에서 Claude Code에
> 바로 기능 개발을 요청해도 CONTEXT.md·standards.md 작성부터 안내받게 됩니다.

### 3) GitHub 설정 — 이슈·라벨·프로젝트 자동화
`.github/`는 조직 값이 하드코딩되어 있어 새 repo에 맞게 바꿔야 합니다.

1. `.github/workflows/project-automation.yml`
   - 조직 `MBC-Info-Systems` → **우리 조직**으로 (여러 곳: project-url, GraphQL의 `organization(login:)`).
   - Project 번호 `9` → **우리 프로젝트 번호**로 (project-url과 `projectV2(number:)`).
2. `.github/ISSUE_TEMPLATE/config.yml` — Discussions URL을 실제 repo로 (`ORG/REPO` 치환).
3. **시크릿 등록**: repo Settings → Secrets and variables → Actions
   - `PROJECT_PAT` — 조직 Projects(v2) 쓰기 권한이 있는 PAT. (라벨 동기화용 `GITHUB_TOKEN`은 자동 제공)
4. **Actions 활성화** 후, `labels.yml`을 `main`에 푸시하면 라벨이 자동 동기화됨.
5. **프로젝트 필드 준비**: 조직 Project(v2)에 `Status`, `Issue Type`, `완료 목표일` 필드가 있어야
   자동화가 값을 채웁니다(선택: `Week` iteration 필드로 긴급 이슈를 현재 주차에 배정).

### 4) 권장 플러그인 (superpowers)
- repo 폴더를 Claude Code에서 처음 열고 **신뢰(trust)** 하면 설치 프롬프트가 뜸 → 승인.
- 자세한 내용은 [README](README.md)의 "권장 플러그인" 참고.

### 5) 검증
- 테스트 이슈를 제목 `[Docs] 온보딩 점검`으로 생성 → 라벨/Project/담당자/Issue Type이 자동 설정되는지 확인.
- Claude Code로 파일 하나 편집 → 편집 시 포맷/lint 훅 동작, 작업 종료 시 `make test` 게이트 확인.

---

## B. 신규 팀원 온보딩 (합류 시)

1. **설치**: Claude Code, `gh`(GitHub CLI), `make`, `gitleaks`(시크릿 유출 게이트 — `brew install gitleaks`),
   팀 스택 도구(Node/Python 등).
2. **첫 실행**: repo를 clone하고 폴더를 Claude Code에서 열어 **신뢰(trust)** →
   superpowers 설치 프롬프트 승인(거절해도 기본 기능은 동작).
3. **읽기 순서**: [`.claude/CLAUDE.md`](.claude/CLAUDE.md)(작업 규칙) → [`CONTEXT.md`](CONTEXT.md)(맥락) → 이 문서.
4. **스킬 익히기**:
   - `plan-then-build` — 구현 전 계획 제시·승인
   - `pr-checklist` — PR 전 자체 점검
   - `doc-draft`·`planning-doc`·`meeting-notes` — 문서·기획
   - `issue-draft` — 규칙에 맞는 이슈 초안
5. **이슈 만드는 법**: 제목 접두어(`[Bug]` 등) + 완료 목표일(`YYYY-MM-DD`) + 긴급 체크박스.
   모르면 Claude에게 "이슈 초안 만들어줘"라고 요청(`issue-draft`).
6. **첫 작업 흐름**: 이슈 선택 → `plan-then-build`로 계획 승인 → 구현(편집 시 lint, 종료 시 test) →
   `pr-checklist` → PR 생성(승인 후).
7. **테스트를 정당하게 고쳐야 할 때**: 기존 테스트 파일 수정은 훅(`protect-tests.sh`)이
   기본 차단합니다 — 테스트를 코드에 맞춰 고치면 검증 기준이 움직이기 때문입니다.
   요구사항 변경 등으로 테스트 수정이 정당하다면 **본인이 직접** `touch .claude/allow-test-edits`
   를 실행한 뒤 Claude에게 수정을 시키세요. 마커는 1회용이라 훅이 한 번 통과시킨 직후
   자동 삭제되어 다시 잠깁니다(수정할 테스트 파일이 여러 개면 그때마다 다시 touch).
   새 테스트 파일 추가는 차단되지 않습니다.

---

## 체크리스트 (요약)
- [ ] 도구 설치 (Claude Code, gh, make, 스택 도구)
- [ ] repo 신뢰 + superpowers 설치
- [ ] CLAUDE.md / CONTEXT.md 숙지
- [ ] 이슈 규칙(접두어·목표일·긴급) 이해
- [ ] 첫 이슈로 계획 → 구현 → PR 1회전 완료
