#!/usr/bin/env bash
# UserPromptSubmit hook
# 프로젝트 기반 문서(CONTEXT.md, docs/standards.md, CLAUDE.md)가 아직 플레이스홀더/TODO
# 상태면, 설계·구현보다 문서 작성을 먼저 하라는 지시를 매 턴 Claude 컨텍스트에 주입한다.
# (stdout이 컨텍스트로 들어간다. 비차단 — 프롬프트 자체를 막지는 않는다.)
set -uo pipefail

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

# 스켈레톤(템플릿) repo 자체에서는 플레이스홀더가 정상이므로 건너뛴다.
case "$(git remote get-url origin 2>/dev/null || true)" in
  *claude-skeleton*) exit 0;;
esac

# 관측 로그: 언제·무엇이 돌았는지 한 줄 기록. `tail -f logs/hooks.log`로 실시간 확인.
hook_log() { mkdir -p logs && printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> logs/hooks.log; }

pending=()
grep -q 'TODO:' CONTEXT.md 2>/dev/null                 && pending+=("CONTEXT.md")
grep -q '<예:' docs/standards.md 2>/dev/null            && pending+=("docs/standards.md")
grep -q '<프로젝트명>' .claude/CLAUDE.md 2>/dev/null    && pending+=(".claude/CLAUDE.md")

if [ ${#pending[@]} -eq 0 ]; then
  exit 0
fi

hook_log "[check-project-docs] pending=${pending[*]}"

cat <<EOF
[프로젝트 초기화 미완료] 다음 기반 문서에 TODO/플레이스홀더가 남아 있습니다: ${pending[*]}
이 문서들이 채워지기 전에는 설계·구현·리팩터링을 시작하지 마세요. 사용자가 기능 개발을
요청하더라도, 먼저 아래 순서로 문서 작성을 제안하고 사용자와 함께 채우는 것부터 진행하세요:
  1) CONTEXT.md — 프로젝트 목적, 아키텍처 개요, 도메인 용어, 경계와 제약
  2) docs/standards.md — 언어·런타임, 커밋 컨벤션, 테스트 수준 등 '<...>' 항목과 미확정 체크리스트
  3) .claude/CLAUDE.md — <프로젝트명>, 담당자(owner)
문서에 필요한 정보는 사용자에게 질문해서 얻고, 합의된 내용만 기록하세요.
EOF
exit 0
