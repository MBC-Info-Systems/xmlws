# 기존 repo에 스켈레톤 적용하기

**독자**: 이미 코드가 있는 저장소에 이 스켈레톤(Claude Code 공유 설정)을 도입하려는 repo 관리자·팀원
**목적**: 이 문서대로 따라 하면, 기존 repo에서도 새 repo와 동일한 팀 표준(스킬·hooks·이슈 자동화)이 동작한다.

> 새 프로젝트를 처음 시작하는 경우라면 이 문서가 아니라 [ONBOARDING.md](../ONBOARDING.md)의
> A 절차("Use this template")를 따르세요. 이 문서는 **이미 운영 중인 repo에 얹는 경우**만 다룹니다.

## 개요 — 새 repo 적용과 무엇이 다른가

- GitHub의 "Use this template"을 쓸 수 없으므로 **스켈레톤 파일을 직접 복사**합니다.
- 기존 repo에 이미 있는 파일(`Makefile`, `.gitignore`, `.github/`, `pyproject.toml` 등)은
  **덮어쓰지 말고 병합**해야 합니다. 이 문서의 핵심은 그 병합 기준입니다.
- 값 치환(조직·Project 번호 등)은 새 repo와 동일하게 `scripts/setup.sh`가 처리합니다.

**권장**: 작업은 브랜치에서 하고 PR로 올려 팀 리뷰를 받으세요. 설정 도입 자체가 팀 합의 대상입니다.

## 1) 스켈레톤 받아서 파일 복사

```bash
# 스켈레톤을 임시 위치에 clone
git clone git@github.com:<우리조직>/dev-team-claude-skeleton.git /tmp/skeleton

# 기존 repo 루트에서 (브랜치 생성 후)
cd <기존-repo>
git switch -c chore/claude-skeleton

# ── 충돌 걱정 없는 것들 (그대로 복사) ──
cp -R /tmp/skeleton/.claude .
cp    /tmp/skeleton/.mcp.json .
cp    /tmp/skeleton/CONTEXT.md /tmp/skeleton/ONBOARDING.md .
mkdir -p docs && cp -R /tmp/skeleton/docs/adr docs/ && cp /tmp/skeleton/docs/standards.md docs/
mkdir -p scripts && cp /tmp/skeleton/scripts/setup.sh scripts/
chmod +x .claude/hooks/*.sh scripts/setup.sh
```

복사에서 **제외**할 것: `.DS_Store`, `logs/`, `.ruff_cache/` (스켈레톤 개발 과정의 부산물).

전체 파일 목록과 각 파일의 역할은 [ONBOARDING.md](../ONBOARDING.md)의 "스켈레톤 파일 체크리스트" 표를 참조하세요.
복사가 빠짐없이 됐는지는 이후 단계의 `setup.sh`가 자동 점검해 줍니다.

## 2) 기존 파일과 충돌하는 것들 — 병합 기준

| 파일 | 기존 repo에 이미 있으면 |
| --- | --- |
| `Makefile` | 덮어쓰지 말 것. 스켈레톤의 `format`/`lint`/`typecheck`/`test` 타깃을 기존 Makefile에 **추가**하고, `test:`는 기존 테스트 명령으로 채운다(hooks가 이 4개 타깃을 호출). 기존에 같은 이름의 타깃이 있으면 그걸 그대로 쓰되 이름만 맞추면 된다. |
| `.gitignore` | 스켈레톤 [.gitignore](../.gitignore)의 4줄(`.claude/settings.local.json`, `logs/`, `.claude/allow-test-edits` 등)을 **끝에 추가**. |
| `.github/` | `ISSUE_TEMPLATE/`, `labels.yml`, `workflows/`(3개)를 복사. 기존 워크플로우·템플릿과 파일명이 겹치면 팀과 상의해 하나로 정리(특히 기존 라벨 체계가 있으면 `labels.yml`로 일원화할지 먼저 합의 — 워크플로우가 labels.yml을 단일 소스로 강제 동기화한다). |
| `pyproject.toml` | 파일 전체를 덮지 말고 스켈레톤의 `[tool.ruff]` 섹션만 기존 파일에 **이식**. (Python 미사용이면 복사 생략) |
| `.prettierrc` / `.prettierignore` | 기존 Prettier 설정이 있으면 팀 표준(스켈레톤) 채택 여부를 합의. 채택 시 `make format`으로 전체 재정규화를 **별도 커밋**으로. |
| `gradle/spotless.gradle` | Java 프로젝트만 복사하고 기존 빌드 스크립트에서 apply. (미사용이면 생략) |
| `.vscode/settings.json` | 기존 설정에 스켈레톤 항목을 병합(선택 사항). |

스택별 파일(pyproject/gradle)은 일단 복사해 두면 다음 단계 `setup.sh`의 스택 질문(`--stack ts,py` 등)이 미사용 스택 설정을 알아서 삭제해 주므로, 판단이 애매하면 복사하고 스크립트에 맡겨도 됩니다.

## 3) setup.sh 실행 — 값 치환

기존 repo 루트에서 실행합니다. 조직·Discussions repo는 `git remote`(origin)에서 자동 감지되므로 대부분 엔터만 치면 됩니다.

```bash
./scripts/setup.sh
# 또는 비대화형:
./scripts/setup.sh --org 우리조직 --project 3 --repo 우리조직/기존repo --name "프로젝트명" --stack ts,py
```

스크립트가 해주는 것: 파일 누락 점검 → `.github` 자동화의 조직/Project 번호/Discussions URL 치환 → `<프로젝트명>` 치환 → 미사용 스택 포매터 설정 삭제 → hooks 실행 권한 → gitleaks 설치 점검.

## 4) GitHub 수동 설정 (자동화 대상 외)

새 repo 절차와 동일 — 상세는 [ONBOARDING.md](../ONBOARDING.md) A-3) 참조.

1. repo Settings → Secrets and variables → Actions에 `PROJECT_PAT` 등록 (조직 Projects v2 쓰기 권한 PAT)
2. 조직 Project(v2)에 `Status` / `Issue Type` / `완료 목표일` 필드 준비
3. `labels.yml`을 `main`에 push → 라벨 자동 동기화 (기존 라벨과 충돌 여부는 2)에서 합의한 대로)

## 5) 문서 채우기 — 기존 프로젝트라서 더 중요

`CONTEXT.md`와 `docs/standards.md`에 TODO/플레이스홀더가 남아 있는 동안에는
훅(`check-project-docs.sh`)이 매 턴 Claude에게 "구현 전에 문서부터"를 지시합니다.
기존 프로젝트는 이미 도메인·컨벤션이 확립돼 있으므로 오히려 채우기 쉽습니다:

- `CONTEXT.md` — 현재 아키텍처·도메인 용어를 한 장으로 요약 (Claude에게 "코드 훑고 CONTEXT.md 초안 채워줘"라고 시켜도 좋음 — 단, 결과는 사람이 검수)
- `docs/standards.md` — 이미 쓰고 있는 커밋 컨벤션·네이밍·테스트 수준을 그대로 명문화
- `.claude/CLAUDE.md` — 담당자(owner) 지정

## 6) 검증

- [ ] Claude Code로 repo 열고 폴더 **신뢰(trust)** → superpowers 설치 프롬프트 확인(승인/거절 모두 OK)
- [ ] 파일 하나 편집 → 저장 시 포맷/lint 훅 동작 확인
- [ ] 작업 종료(Stop) 시 `make test`가 **기존 테스트를 실제로** 돌리는지 확인 (Makefile `test:`가 TODO echo로 남아 있으면 게이트가 형식적으로만 통과하니 반드시 채울 것)
- [ ] 제목 `[Docs] 스켈레톤 적용 점검`으로 테스트 이슈 생성 → 라벨/Project/담당자 자동 설정 확인
- [ ] PR 머지 후 팀원들에게 공지: clone → trust → [ONBOARDING.md](../ONBOARDING.md) B(신규 팀원 온보딩) 절차 안내

## 기존 repo에서 특히 주의할 것

- **테스트 보호 훅**: 도입 직후부터 기존 테스트 파일 수정이 기본 차단됩니다(`protect-tests.sh`).
  정당한 수정은 `touch .claude/allow-test-edits`(1회용) — 팀원들에게 미리 알려두세요.
- **Stop 훅의 `make test`**: 기존 테스트 스위트가 느리면 매 작업 종료마다 전체가 돌아갑니다.
  느린 스위트라면 `test:` 타깃을 빠른 서브셋으로 지정하는 것을 팀과 합의하세요.
- **gitleaks**: 도입 직후 첫 스캔에서 과거에 커밋된 시크릿이 발견될 수 있습니다.
  발견되면 키 로테이션부터 진행하세요(히스토리 정리는 별도 논의).
- **포맷 일괄 적용**: 기존 코드 전체에 `make format`을 돌리면 대형 diff가 생깁니다.
  기능 변경과 절대 같은 커밋에 섞지 말고, 재정규화 전용 커밋으로 분리하세요.

---

## 미확정 항목 (팀 합의 필요)

- [ ] 기존 라벨 체계가 있는 repo에서 `labels.yml` 일원화 시 기존 라벨 삭제 여부
- [ ] 기존 `.github/workflows/`와 스켈레톤 워크플로우의 공존 규칙 (파일명 충돌 시)
- [ ] 스켈레톤 업데이트를 파생 repo에 전파하는 방법 (현재는 수동 복사 — 추후 sync 스크립트 검토)
