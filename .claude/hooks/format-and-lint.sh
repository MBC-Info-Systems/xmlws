#!/usr/bin/env bash
# PostToolUse hook (Edit|Write|MultiEdit)
# 편집된 파일에 포맷/lint를 적용하는 팀 공통 품질 게이트.
# 저장소 전체가 아니라 **편집된 파일만**, 확장자에 맞는 포매터로 처리한다
# (전체 포맷은 무관한 파일까지 재포맷하는 churn을 만들므로 금지).
#   .ts/.tsx/.js/.jsx/.json → make format-ts (Prettier)
#   .py                     → make format-py (Ruff)
#   .java                   → make format-java (Spotless)
# 그 외(md/yml/sh 등)는 포매터 비소유 — 아무것도 하지 않는다.
#
# 기본 동작: lint 결과를 알림만 하고 흐름을 막지 않습니다(비차단).
#   → 편집마다 강하게 차단하고 싶으면 아래 "exit 2" 주석을 해제하세요.
set -uo pipefail

input=$(cat)

# 변경된 파일 경로 추출 (jq 있으면)
file=""
if command -v jq >/dev/null 2>&1; then
  file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')
fi

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

# 관측 로그: 언제·무엇이 돌았는지 한 줄 기록. `tail -f logs/hooks.log`로 실시간 확인.
hook_log() { mkdir -p logs && printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> logs/hooks.log; }

if [ -z "$file" ]; then
  hook_log "[format-and-lint] file=- skip=no-file-path"
  exit 0
fi

# 확장자 → 언어 dispatch
case "$file" in
  *.ts|*.tsx|*.js|*.jsx|*.json) lang=ts;;
  *.py)                         lang=py;;
  *.java)                       lang=java;;
  *)
    hook_log "[format-and-lint] file=$file skip=unmanaged-ext"
    exit 0;;
esac

if [ ! -f Makefile ]; then
  echo "[hook] Makefile 없음: format/lint 게이트 비활성. 스켈레톤의 Makefile을 복사하고 타깃을 채우세요." >&2
  hook_log "[format-and-lint] file=$file skip=no-makefile"
  exit 0
fi

# 도구 부재 시 로그에 사유를 남기고 종료 (Makefile도 어차피 skip하지만, 관측을 위해)
case "$lang" in
  ts)   command -v npx  >/dev/null 2>&1 || { hook_log "[format-and-lint] file=$file lang=ts skip=npx-missing"; exit 0; };;
  py)   command -v ruff >/dev/null 2>&1 || { hook_log "[format-and-lint] file=$file lang=py skip=ruff-missing"; exit 0; };;
  java) [ -x ./gradlew ] || [ -x ./mvnw ]  || { hook_log "[format-and-lint] file=$file lang=java skip=no-build-wrapper"; exit 0; };;
esac

# 1) 포맷 — 편집된 파일만
make "format-$lang" FILES="$file" >/dev/null 2>&1 || true

# 2) lint — 편집된 파일만
lint=ok
lint_out=""
if ! lint_out=$(make "lint-$lang" FILES="$file" 2>&1); then lint=warn; fi

hook_log "[format-and-lint] file=$file lang=$lang format=ok lint=$lint"

if [ "$lint" = warn ]; then
  echo "[hook] lint 경고/오류:" >&2
  echo "$lint_out" >&2
  # 강제 차단하려면 다음 줄의 주석을 해제하세요:
  # exit 2
fi

exit 0
