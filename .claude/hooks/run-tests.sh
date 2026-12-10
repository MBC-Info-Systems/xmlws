#!/usr/bin/env bash
# Stop hook
# 작업을 끝내기 전에 테스트를 실행하는 결정적 게이트.
# 실패하면 exit 2로 완료를 막고 Claude에게 수정하도록 피드백합니다.
#
# 루프 브레이커: 동일한 실패 시그니처(FAIL 줄 해시)가 연속 2회 이상 반복되면
# 에이전트가 스스로 해결할 수 없는 상태(예: 사람 승인 대기)로 보고 차단 대신
# 경고 후 통과시킨다. 차단 반복으로 인한 무한 테스트 루프(데드락)를 막는다.
set -uo pipefail

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

# 관측 로그: 언제·무엇이 돌았는지 한 줄 기록. `tail -f logs/hooks.log`로 실시간 확인.
hook_log() { mkdir -p logs && printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> logs/hooks.log; }

STATE_FILE="logs/.run-tests-fail-state"
STATE_TTL=3600   # 초 — 오래된 실패 상태와의 우연한 일치 오판 방지

if [ ! -f Makefile ] || ! grep -qE '^test:' Makefile; then
  echo "[hook] Makefile에 'test' 타깃 없음: 테스트 게이트 비활성. 타깃을 채우세요." >&2
  hook_log "[run-tests] test=skip (no-target)"
  exit 0
fi

if test_out=$(make test 2>&1); then
  rm -f "$STATE_FILE"
  hook_log "[run-tests] test=ok"
  exit 0
fi

# 실패 시그니처: ANSI 제거 후 FAIL 줄을 정렬·해시. FAIL 줄이 없으면(러너 교체 등)
# 출력 tail 20줄로 폴백 — 어떤 러너든 "같은 실패인가"를 근사한다.
plain=$(printf '%s\n' "$test_out" | sed 's/\x1b\[[0-9;]*m//g')
sig_src=$(printf '%s\n' "$plain" | grep -E '(^|[[:space:]])FAIL[[:space:]]' | sort -u)
[ -n "$sig_src" ] || sig_src=$(printf '%s\n' "$plain" | tail -20)
sig=$(printf '%s' "$sig_src" | sha1sum | cut -d' ' -f1)

prev_sig=""
prev_count=0
if [ -f "$STATE_FILE" ]; then
  now=$(date +%s)
  mtime=$(stat -c %Y "$STATE_FILE" 2>/dev/null || echo 0)
  if [ $(( now - mtime )) -le "$STATE_TTL" ]; then
    read -r prev_sig prev_count < "$STATE_FILE" || true
    case "$prev_count" in *[!0-9]*|'') prev_count=0 ;; esac
  fi
fi

if [ "$sig" = "$prev_sig" ]; then
  count=$(( prev_count + 1 ))
else
  count=1
fi
mkdir -p logs
printf '%s %s\n' "$sig" "$count" > "$STATE_FILE"

if [ "$count" -ge 2 ]; then
  hook_log "[run-tests] test=fail LOOP-BREAK sig=${sig:0:12} count=$count (동일 실패 반복 — 게이트 통과)"
  echo "[run-tests] 동일한 테스트 실패가 ${count}회 반복되었습니다 — 루프 방지를 위해 완료 게이트를 통과시킵니다." >&2
  echo "실패는 해결되지 않았습니다. 사람 확인이 필요합니다 (상태: $STATE_FILE)." >&2
  exit 0
fi

hook_log "[run-tests] test=fail sig=${sig:0:12} count=$count"
echo "테스트 실패 — 완료 전에 수정이 필요합니다:" >&2
echo "$test_out" >&2
exit 2
