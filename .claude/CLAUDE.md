# <프로젝트명> — Claude Code 지침

<!-- 담당자(owner): @___  · 이 파일은 200줄 이하로 유지하고 코드처럼 리뷰합니다 -->

이 파일은 인덱스입니다. 상세 내용은 아래 참조 파일에 있습니다.

## 이 저장소의 Claude 설정 지도

- **도메인/아키텍처 개요** → [CONTEXT.md](../CONTEXT.md)
- **아키텍처 결정 기록** → [docs/adr/](../docs/adr/)
- **코딩 표준** → [docs/standards.md](../docs/standards.md)
- **공유 스킬** → `.claude/skills/`
  - 개발: `plan-then-build`, `pr-checklist`, `issue-draft`
  - 문서·기획(개발과 병행): `doc-draft`, `planning-doc`, `meeting-notes`
- **품질 게이트(hooks)** → `.claude/hooks/` (프롬프트 시 기반 문서 점검, 테스트 보호(PreToolUse), 편집 시 포맷/lint, 완료 시 test·시크릿 스캔)
- **포맷/린트 설정** → `.prettierrc`·`.prettierignore` (TS/JSON), `pyproject.toml` (Ruff), `gradle/spotless.gradle` (Java)
- **MCP** → `.mcp.json` (context7: 라이브러리 문서 조회)

## 작업 규칙 (요약)

- **프로젝트 초기화가 먼저다**: `CONTEXT.md`·`docs/standards.md`에 TODO/플레이스홀더가 남아 있으면,
  설계·구현 요청이 와도 **이 문서들을 사용자와 함께 채우는 것부터** 진행한다.
- 비자명한 변경은 **먼저 계획을 제시하고 승인받은 뒤 구현**한다 (`plan-then-build` 스킬).
- 기존 함수·유틸·패턴을 먼저 찾아 **재사용**한다. 새 코드는 마지막 수단.
- 주변 코드의 스타일(네이밍·주석 밀도·관용구)에 맞춰 작성한다.
- 라이브러리/프레임워크 API가 필요하면 추측하지 말고 **context7 MCP로 최신 문서 확인**.
- 커밋·푸시·PR 생성은 사용자가 요청할 때만 수행한다.
- 테스트가 실패하면 그 사실과 출력을 그대로 보고한다. 통과한 것처럼 넘기지 않는다.

## 이슈 작성 규칙 (GitHub)

이슈는 GitHub Issues로 관리한다(`.github/` 참조). 이슈를 만들 땐:
- 제목을 유형 접두어로 시작한다: `[Bug]` `[Feature]` `[Enhancement]` `[Docs]` `[Security]` `[Discussion]`.
- 본문에 **완료 목표일**을 `YYYY-MM-DD`로 넣는다(필수).
- 긴급하면 본문에 `- [X] 긴급 처리가 필요합니다`를 체크한다.
- 라벨·Issue Type·프로젝트 필드는 접두어로 자동 설정되므로 **라벨을 수동 생성하지 않는다**.
- 초안은 `issue-draft` 스킬로 만들고, 등록(`gh issue create`)은 사용자 승인 후에만 한다.

## 언어

- 사용자와의 대화·설명·요약은 한국어로 작성한다.
- 단, 코드·명령어·파일 경로·기술 식별자·고유명사는 원문(주로 영어)을 유지한다.

## 코딩 표준

- 팀 코딩 표준은 **[docs/standards.md](../docs/standards.md)에 작성한다**. 이 파일에는 요약하지 않는다.
- 코드 작성·리뷰 시 해당 문서(커밋 컨벤션, 네이밍, 테스트 요구 수준 등)를 기준으로 따른다.
