# 팀 공통 품질 진입점. .claude/hooks/ 의 스크립트가 아래 타깃을 호출합니다.
#
# format/lint 는 언어별 타깃으로 fan-out 합니다:
#   *-ts    Prettier   (ts/tsx/js/jsx/json — .prettierignore로 비소유 영역 제외)
#   *-py    Ruff       (pyproject.toml [tool.ruff] 설정 사용)
#   *-java  Spotless   (gradlew/mvnw 있는 프로젝트에서만 — gradle/spotless.gradle 참조)
# 도구가 설치되어 있지 않으면 해당 언어는 조용히 건너뜁니다.
#
# FILES=<경로> 를 주면 그 파일만 처리합니다(편집 훅이 사용). 기본값: 저장소 전체.
# 포매터 버전은 여기서 고정합니다. 올릴 땐 버전 변경 + `make format` 재정규화를 한 커밋으로.

PRETTIER := npx --yes prettier@3.9.5
FILES ?= .

.PHONY: format lint typecheck test \
        format-ts format-py format-java lint-ts lint-py lint-java

format: format-ts format-py format-java

lint: lint-ts lint-py lint-java

format-ts:
	@command -v npx >/dev/null 2>&1 || exit 0; \
	$(PRETTIER) --log-level warn -w "$(FILES)"

format-py:
	@command -v ruff >/dev/null 2>&1 || exit 0; \
	ruff format --quiet "$(FILES)"

format-java:
	@if [ -x ./gradlew ]; then ./gradlew -q spotlessApply; \
	elif [ -x ./mvnw ]; then ./mvnw -q spotless:apply; fi

lint-ts:
	@command -v npx >/dev/null 2>&1 || exit 0; \
	$(PRETTIER) --log-level warn --check "$(FILES)"

lint-py:
	@command -v ruff >/dev/null 2>&1 || exit 0; \
	ruff check --quiet "$(FILES)"

lint-java:
	@if [ -x ./gradlew ]; then ./gradlew -q spotlessCheck; \
	elif [ -x ./mvnw ]; then ./mvnw -q spotless:check; fi

typecheck:
	@echo "TODO: typecheck 명령을 지정하세요 (예: tsc --noEmit / mypy .)"

test:
# test 명령을 지정하세요. pytest 예시 (테스트 0건 → exit 5 는 통과 처리):
#   @pytest -q; rc=$$?; \
#   if [ $$rc -eq 5 ]; then echo "no tests collected — pass"; exit 0; fi; \
#   exit $$rc
	@echo "TODO: test 명령을 지정하세요 (예: vitest run / pytest)"
