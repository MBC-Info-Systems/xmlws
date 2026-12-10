#!/usr/bin/env bash
# Stop hook
# 작업을 끝내기 전에 시크릿/자격증명 유출을 점검하는 게이트 (gitleaks).
# security-team-claude-skeleton의 동명 훅을 이 repo 컨벤션(hook_log)에 맞춰 이식.
# .env 커밋·API 키 하드코딩은 한번 커밋되면 git 이력에 영구히 남으므로,
# 커밋 이전 단계(작업 종료 시점)에서 발견 즉시 exit 2로 완료를 막는다.
set -uo pipefail

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

# 관측 로그: 언제·무엇이 돌았는지 한 줄 기록. `tail -f logs/hooks.log`로 실시간 확인.
hook_log() { mkdir -p logs && printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> logs/hooks.log; }

if ! command -v gitleaks >/dev/null 2>&1; then
  echo "[hook] gitleaks 미설치: 'brew install gitleaks' 후 시크릿 게이트가 활성화됩니다." >&2
  hook_log "[secrets-scan] scan=skip (gitleaks-missing)"
  exit 0
fi

# 작업 트리(스테이징 전 포함) 스캔.
# -v: 발견 위치(파일·라인·룰)를 출력해 Claude가 바로 고칠 수 있게 한다.
# --redact: 시크릿 값 자체는 출력에 노출하지 않는다.
if ! out=$(gitleaks detect --no-git -v --redact --exit-code 1 2>&1); then
  hook_log "[secrets-scan] BLOCK=leak-found"
  echo "시크릿/자격증명 의심 항목이 발견되었습니다 — 커밋 전에 제거하세요:" >&2
  echo "$out" >&2
  exit 2
fi

hook_log "[secrets-scan] scan=ok"
exit 0
