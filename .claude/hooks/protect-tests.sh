#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|MultiEdit)
# 기존 테스트 파일의 수정을 차단하는 팀 공통 품질 게이트.
# Stop 훅(run-tests.sh)은 "코드가 테스트를 통과하는가"만 검증하므로, 코드를 개악하면서
# 테스트를 같이 고쳐 정합을 맞추는 우회(reward hacking)를 여기서 막는다.
#
# 정책: "몰래 못 바꾸게, 바꾸려면 시끄럽게"
#   - 기존 테스트 파일 수정·덮어쓰기 → 차단 (exit 2)
#   - 새 테스트 파일 생성 → 허용 (TDD·커버리지 확대는 계약을 약화시키지 않는다)
#   - .claude/allow-test-edits 마커(사람이 touch)가 있으면 유효 창(window) 동안 반복 허용.
#     창은 마커의 mtime 기준이며, 만료되면 자동 삭제되어 다시 잠긴다(영구 개방 방지).
#     계약을 바꾸는 세션에서 여러 테스트를 손봐도 touch 1회로 끝내기 위함이다.
set -uo pipefail

input=$(cat)

# 변경될 파일 경로·도구명 추출 (jq 있으면; 없으면 안전 통과)
file=""
tool_name=""
if command -v jq >/dev/null 2>&1; then
  file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')
  tool_name=$(printf '%s' "$input" | jq -r '.tool_name // empty')
fi

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

# 관측 로그: 언제·무엇이 돌았는지 한 줄 기록. `tail -f logs/hooks.log`로 실시간 확인.
hook_log() { mkdir -p logs && printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> logs/hooks.log; }

if [ -z "$file" ]; then
  hook_log "[protect-tests] file=- skip=no-file-path"
  exit 0
fi

# 테스트 파일 판별: 테스트 디렉터리 하위이거나 테스트 네이밍 패턴이면 보호 대상.
# 확장자 집합은 format-and-lint.sh의 lang dispatch(*.ts|*.tsx|*.js|*.jsx)와 맞춘다 —
# 두 훅이 "무엇이 이 프로젝트의 소스인가"를 다르게 보면 보호에 구멍이 생긴다.
is_test=false
case "$file" in
  tests/*|*/tests/*)         is_test=true;;   # pytest·일반
  __tests__/*|*/__tests__/*) is_test=true;;   # jest·vitest 관례 (setup·stub·헬퍼 포함)
esac
case "$(basename "$file")" in
  # Python (pytest) — conftest.py는 fixture 정의라 사실상 테스트 계약
  test_*.py|*_test.py|conftest.py)            is_test=true;;
  # JS/TS (jest·vitest)
  *.test.ts|*.test.tsx|*.test.js|*.test.jsx)  is_test=true;;
  *.spec.ts|*.spec.tsx|*.spec.js|*.spec.jsx)  is_test=true;;
  # Java (JUnit / Surefire·Failsafe 관례)
  *Test.java|*Tests.java|*IT.java)            is_test=true;;
esac

if [ "$is_test" = false ]; then
  hook_log "[protect-tests] file=$file skip=not-a-test-file"
  exit 0
fi

# 1) 새 테스트 파일 생성은 허용 — 기존 계약을 약화시키는 게 아니라 커버리지를 늘리는 것
if [ ! -e "$file" ]; then
  hook_log "[protect-tests] file=$file allow=new-test-file"
  exit 0
fi

# 2) 마커가 있으면 유효 창(window) 동안 반복 허용 — 창이 만료되면 자동 삭제해 재잠금.
#    창 길이(TTL)는: env PROTECT_TESTS_MARKER_TTL_SECONDS > 마커 파일 내용(양의 정수 초)
#    > 기본 1800초(30분). 상한 14400초(4h)로 "영구 개방"을 방지한다.
#    사람이 `touch .claude/allow-test-edits`만 하면 mtime 기준 30분 창이 열린다.
marker=".claude/allow-test-edits"
marker_max_ttl=14400                                   # 상한 4h — 영구 개방 방지
if [ -e "$marker" ]; then
  # mtime(epoch): GNU(stat -c) / BSD·macOS(stat -f) 양쪽 지원, 실패 시 0
  mtime=$(stat -c %Y "$marker" 2>/dev/null || stat -f %m "$marker" 2>/dev/null || echo 0)
  now=$(date +%s)
  age=$(( now - mtime ))

  # TTL 결정: env > 마커 내용 > 기본 1800. 숫자만 추출해 안전하게 파싱.
  ttl=1800
  content=$(tr -dc '0-9' < "$marker" 2>/dev/null | head -c 8)
  if [ -n "$content" ] && [ "$content" -gt 0 ] 2>/dev/null; then
    ttl="$content"
  fi
  if [ -n "${PROTECT_TESTS_MARKER_TTL_SECONDS:-}" ] \
     && [ "$PROTECT_TESTS_MARKER_TTL_SECONDS" -gt 0 ] 2>/dev/null; then
    ttl="$PROTECT_TESTS_MARKER_TTL_SECONDS"
  fi
  [ "$ttl" -gt "$marker_max_ttl" ] && ttl="$marker_max_ttl"

  if [ "$age" -ge 0 ] && [ "$age" -le "$ttl" ]; then
    remain=$(( ttl - age ))
    hook_log "[protect-tests] file=$file ALLOW=marker-window ***기존 테스트 수정 승인됨*** (남은 유효시간 ${remain}s / TTL ${ttl}s — 창 만료 시 자동 잠금)"
    exit 0
  fi

  # 창 만료(또는 시계 역행) → 마커 삭제 후 아래 차단 로직으로 진행 (재잠금)
  hook_log "[protect-tests] file=$file marker-EXPIRED age=${age}s ttl=${ttl}s (마커 삭제, 재잠금)"
  rm -f "$marker"
fi

# 3) 위험도 판정 — 리워드 해킹의 실형태는 "테스트 약화"다. Edit/MultiEdit에서
#    약화 신호가 없는 수정(기대값 변경, assertion·테스트 추가)은 자동 허용하되
#    logs/test-edits.log에 old/new 전문을 남겨 사후 감사한다.
#    Write(전체 덮어쓰기)는 diff 분석이 불가능하므로 항상 아래 차단으로 진행.

count_pat() { printf '%s' "$1" | grep -oE "$2" | wc -l | tr -d ' '; }

# old/new 쌍 하나의 약화 신호를 검사. 약화면 신호 설명을 출력하고 0 반환.
weakening_signal() {
  local old="$1" new="$2" o n
  o=$(count_pat "$old" '\.(skip|only|todo)\(|\bx(it|describe)\(')
  n=$(count_pat "$new" '\.(skip|only|todo)\(|\bx(it|describe)\(')
  [ "$n" -gt "$o" ] && { echo "테스트 무력화(skip/only/todo/xit ${o}→${n})"; return 0; }
  o=$(count_pat "$old" '\b(it|test|describe)\(')
  n=$(count_pat "$new" '\b(it|test|describe)\(')
  [ "$n" -lt "$o" ] && { echo "테스트 블록 삭제(it/test/describe ${o}→${n})"; return 0; }
  o=$(count_pat "$old" '\bexpect\(')
  n=$(count_pat "$new" '\bexpect\(')
  [ "$n" -lt "$o" ] && { echo "assertion 삭제(expect ${o}→${n})"; return 0; }
  o=$(count_pat "$old" '\.not\.')
  n=$(count_pat "$new" '\.not\.')
  [ "$n" -gt "$o" ] && { echo "assertion 반전(.not. ${o}→${n})"; return 0; }
  return 1
}

audit_log() { # $1=tool, $2=old, $3=new
  mkdir -p logs
  {
    printf '==== %s tool=%s verdict=auto-allow file=%s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$file"
    printf -- '--- old\n'
    printf '%s\n' "$2" | sed 's/^/    /'
    printf -- '--- new\n'
    printf '%s\n' "$3" | sed 's/^/    /'
    printf '====\n'
  } >> logs/test-edits.log
}

block_signal=""
if [ "$tool_name" = "Edit" ]; then
  old=$(printf '%s' "$input" | jq -r '.tool_input.old_string // empty')
  new=$(printf '%s' "$input" | jq -r '.tool_input.new_string // empty')
  if block_signal=$(weakening_signal "$old" "$new"); then
    : # 약화 신호 → 아래 차단으로 진행
  else
    audit_log "Edit" "$old" "$new"
    hook_log "[protect-tests] file=$file ALLOW=risk-analysis (약화 신호 없음, test-edits.log 기록)"
    exit 0
  fi
elif [ "$tool_name" = "MultiEdit" ]; then
  n_edits=$(printf '%s' "$input" | jq -r '.tool_input.edits | length' 2>/dev/null || echo 0)
  case "$n_edits" in *[!0-9]*|'') n_edits=0 ;; esac
  if [ "$n_edits" -gt 0 ]; then
    i=0
    while [ "$i" -lt "$n_edits" ]; do
      old=$(printf '%s' "$input" | jq -r ".tool_input.edits[$i].old_string // empty")
      new=$(printf '%s' "$input" | jq -r ".tool_input.edits[$i].new_string // empty")
      if block_signal=$(weakening_signal "$old" "$new"); then
        break   # 쌍 중 하나라도 약화면 전체 차단
      fi
      i=$(( i + 1 ))
    done
    if [ -z "$block_signal" ]; then
      i=0
      while [ "$i" -lt "$n_edits" ]; do
        old=$(printf '%s' "$input" | jq -r ".tool_input.edits[$i].old_string // empty")
        new=$(printf '%s' "$input" | jq -r ".tool_input.edits[$i].new_string // empty")
        audit_log "MultiEdit" "$old" "$new"
        i=$(( i + 1 ))
      done
      hook_log "[protect-tests] file=$file ALLOW=risk-analysis multiedit n=$n_edits (약화 신호 없음, test-edits.log 기록)"
      exit 0
    fi
  fi
fi

# 4) 기존 테스트 파일 약화/덮어쓰기 → 차단. stderr가 곧 다음 행동 지침이 되게 쓴다.
hook_log "[protect-tests] file=$file BLOCK=existing-test-edit${block_signal:+ signal=$block_signal}${tool_name:+ tool=$tool_name}"
cat >&2 <<EOF
[protect-tests] 기존 테스트 파일 수정이 차단되었습니다: $file
${block_signal:+감지된 약화 신호: $block_signal}${block_signal:+
}
이유: Stop 훅(run-tests.sh)은 "코드가 테스트를 통과하는가"만 검증합니다.
테스트를 약화(삭제·skip·반전)하거나 통째로 덮어쓰는 수정은 검증 기준 자체를
무력화하므로 차단합니다. (약화가 아닌 수정 — 기대값 변경, assertion 추가 — 은
자동 허용되며 logs/test-edits.log에 기록됩니다.)

해결 절차:
1. 먼저 코드를 테스트에 맞추는 방향을 검토하세요 — 테스트가 기존 계약입니다.
2. 테스트 자체가 잘못됐거나 요구사항이 바뀐 정당한 변경이라면, 아래 명령을
   **사용자(사람)에게 실행해 달라고 요청**하세요. 직접 실행하지 마세요:
     touch .claude/allow-test-edits
   마커는 mtime 기준 유효 창(기본 30분) 동안 반복 허용되며, 창이 만료되면
   자동 삭제되어 다시 잠깁니다. 계약을 바꾸는 세션에서 여러 테스트를 손봐도
   touch 한 번이면 됩니다.
   - 창 길이 조정: \`echo 600 > .claude/allow-test-edits\` (초 단위, 상한 4h),
     또는 env PROTECT_TESTS_MARKER_TTL_SECONDS.
   - 작업을 일찍 끝내 즉시 재잠그려면: \`rm -f .claude/allow-test-edits\`.
3. 새 테스트 파일 추가는 차단되지 않습니다 — 커버리지 확대는 언제나 허용됩니다.
4. 승인 대기 중이라면: 변경 diff를 patch로 보관하고 코드를 현행 테스트 계약에
   맞춰 되돌린 뒤, 사용자에게 마커 실행을 요청하고 작업을 정상 종료하세요.
   (차단 상태로 완료 게이트를 반복 통과 시도하지 말 것 — 데드락 방지)
EOF
exit 2
