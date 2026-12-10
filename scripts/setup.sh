#!/usr/bin/env bash
#
# 스켈레톤 초기 설정 스크립트 — 템플릿에서 새 repo를 만든 뒤 1회 실행.
# .github 자동화의 조직/프로젝트 값, Discussions URL, 프로젝트명 플레이스홀더를 치환한다.
# (교체 대상 값은 파일에서, 새 값의 기본값은 git remote(origin)에서 자동 감지하므로
#  GitHub에서 clone 해왔다면 org·Discussions repo는 엔터만 쳐도 된다.)
#
# 사용법:
#   ./scripts/setup.sh                                             # 대화형
#   ./scripts/setup.sh --org myorg --project 3 --repo myorg/ops --name "My Project"
#
# 요구: bash, perl (macOS/대부분의 Linux 기본 제공)
#
set -euo pipefail

cd "$(dirname "$0")/.."   # repo 루트로 이동

WF=".github/workflows/project-automation.yml"
CFG=".github/ISSUE_TEMPLATE/config.yml"
NAME_PLACEHOLDER="<프로젝트명>"

usage() {
  cat <<'EOF'
사용법: ./scripts/setup.sh [--org ORG] [--project NUM] [--repo OWNER/REPO] [--name 프로젝트명] [--stack 목록]
  --org      GitHub 조직(organization) 이름
  --project  Projects(v2) 번호 (숫자)
  --repo     Discussions가 있는 repo (owner/repo)
  --name     프로젝트명(선택) — CLAUDE.md/CONTEXT.md의 <프로젝트명> 치환
  --stack    사용할 스택 목록(쉼표: ts,py,java) — 목록에 없는 스택의 포매터 설정 파일을 삭제
             (ts/Prettier는 JSON을 소유하므로 항상 유지. 예: --stack ts,py → gradle/ 삭제)
값을 생략하면 대화형으로 물어봅니다. org·repo는 git remote(origin)에서 감지한 값이 기본값입니다.
EOF
}

ORG=""; PROJECT_NUMBER=""; REPO_FULL=""; PROJECT_NAME=""; STACK=""
while [ $# -gt 0 ]; do
  case "$1" in
    --org) ORG="${2:-}"; shift 2;;
    --project) PROJECT_NUMBER="${2:-}"; shift 2;;
    --repo) REPO_FULL="${2:-}"; shift 2;;
    --name) PROJECT_NAME="${2:-}"; shift 2;;
    --stack) STACK="${2:-}"; shift 2;;
    -h|--help) usage; exit 0;;
    *) echo "알 수 없는 옵션: $1" >&2; usage; exit 1;;
  esac
done

[ -f "$WF" ] || { echo "$WF 를 찾을 수 없습니다. repo 루트 구조를 확인하세요." >&2; exit 1; }

# --- 스켈레톤 파일 점검 (.claude/CLAUDE.md "설정 지도" 대응 — ONBOARDING.md 체크리스트 참조) ---
SKELETON_FILES=(
  ".claude/CLAUDE.md"
  "CONTEXT.md"
  "docs/adr"
  "docs/standards.md"
  ".claude/skills"
  ".claude/hooks/check-project-docs.sh"
  ".claude/hooks/format-and-lint.sh"
  ".claude/hooks/protect-tests.sh"
  ".claude/hooks/run-tests.sh"
  ".claude/hooks/secrets-scan.sh"
  ".claude/settings.json"
  "Makefile"
  ".prettierrc"
  ".prettierignore"
  ".mcp.json"
  ".github"
  "ONBOARDING.md"
)
missing=()
for f in "${SKELETON_FILES[@]}"; do
  [ -e "$f" ] || missing+=("$f")
done
if [ ${#missing[@]} -gt 0 ]; then
  echo "⚠️  스켈레톤 파일 누락 — 원본 repo에서 복사하세요:" >&2
  printf '   - %s\n' "${missing[@]}" >&2
fi

# --- 현재(교체 대상) 값 자동 감지 ---
PURL=$(grep -oE 'orgs/[^/]+/projects/[0-9]+' "$WF" | head -1 || true)
CUR_ORG=$(printf '%s' "$PURL" | sed -E 's#orgs/([^/]+)/projects/[0-9]+#\1#')
CUR_PROJ=$(printf '%s' "$PURL" | sed -E 's#orgs/[^/]+/projects/([0-9]+)#\1#')
CUR_DISCUSS=""
if [ -f "$CFG" ]; then
  CUR_DISCUSS=$(grep -oE 'github\.com/[^/[:space:]]+/[^/[:space:]]+/discussions' "$CFG" \
    | head -1 | sed -E 's#github\.com/##; s#/discussions##' || true)
fi

# --- git remote에서 새 값 자동 감지 (GitHub에서 clone 해온 경우) ---
# origin URL(ssh/https)에서 owner/repo를 뽑아 org·Discussions repo의 기본값으로 쓴다.
GIT_OWNER=""; GIT_REPO_FULL=""
GIT_URL=$(git remote get-url origin 2>/dev/null || true)
case "$GIT_URL" in
  git@github.com:*|https://github.com/*)
    GIT_REPO_FULL=$(printf '%s' "$GIT_URL" \
      | sed -E 's#^git@github\.com:##; s#^https://github\.com/##; s#\.git$##; s#/$##')
    case "$GIT_REPO_FULL" in
      */*) GIT_OWNER="${GIT_REPO_FULL%%/*}"
           echo "git remote 감지: $GIT_REPO_FULL (org·Discussions repo 기본값으로 사용)";;
      *)   GIT_REPO_FULL="";;
    esac;;
esac
DEF_ORG="${GIT_OWNER:-$CUR_ORG}"
DEF_REPO="${GIT_REPO_FULL:-$CUR_DISCUSS}"

# --- 입력 (플래그 없으면 대화형; 엔터 시 감지된 기본값 사용) ---
ask() { local a; read -r -p "$1" a; printf '%s' "$a"; }
if [ -z "$ORG" ]; then ORG="$(ask "GitHub 조직(org) 이름 [$DEF_ORG]: ")"; fi
ORG="${ORG:-$DEF_ORG}"
if [ -z "$PROJECT_NUMBER" ]; then PROJECT_NUMBER="$(ask "Projects(v2) 번호 [$CUR_PROJ]: ")"; fi
PROJECT_NUMBER="${PROJECT_NUMBER:-$CUR_PROJ}"
if [ -z "$REPO_FULL" ]; then REPO_FULL="$(ask "Discussions repo (owner/repo) [$DEF_REPO]: ")"; fi
REPO_FULL="${REPO_FULL:-$DEF_REPO}"
if [ -z "$PROJECT_NAME" ]; then PROJECT_NAME="$(ask "프로젝트명(선택, 엔터=건너뜀): ")"; fi
if [ -z "$STACK" ]; then STACK="$(ask "사용 스택 (ts,py,java 쉼표 목록 / 엔터=모두 유지): ")"; fi
STACK="${STACK:-ts,py,java}"

# 스택에 없는 언어의 포매터 설정을 정리 대상으로 표시 (ts/Prettier는 JSON 소유라 항상 유지)
PRUNE=()
case ",$STACK," in *,py,*) ;; *) [ -f pyproject.toml ] && PRUNE+=("pyproject.toml");; esac
case ",$STACK," in *,java,*) ;; *) [ -d gradle ] && PRUNE+=("gradle/");; esac

# --- 검증 ---
[ -n "$ORG" ] || { echo "org는 필수입니다." >&2; exit 1; }
case "$PROJECT_NUMBER" in ''|*[!0-9]*) echo "project 번호는 숫자여야 합니다." >&2; exit 1;; esac

echo
echo "치환 미리보기:"
echo "  조직:             $CUR_ORG → $ORG"
echo "  프로젝트 번호:    $CUR_PROJ → $PROJECT_NUMBER"
[ -n "$CUR_DISCUSS" ] && echo "  Discussions repo: $CUR_DISCUSS → $REPO_FULL"
[ -n "$PROJECT_NAME" ] && echo "  프로젝트명:       $NAME_PLACEHOLDER → $PROJECT_NAME"
echo "  사용 스택:        $STACK"
if [ ${#PRUNE[@]} -gt 0 ]; then echo "  삭제(미사용 스택 설정): ${PRUNE[*]}"; fi
echo
read -r -p "진행할까요? [y/N] " yn
case "$yn" in y|Y) ;; *) echo "취소했습니다."; exit 0;; esac

replace() { # file from to
  [ -f "$1" ] || return 0
  [ -n "$2" ] || return 0
  FROM="$2" TO="$3" perl -pi -e 's/\Q$ENV{FROM}\E/$ENV{TO}/g' "$1"
}

# 조직 (project-url + GraphQL login)
replace "$WF" "$CUR_ORG" "$ORG"
# 프로젝트 번호 (문맥별로 안전하게 — bare 숫자 치환 방지)
if [ -n "$CUR_PROJ" ]; then
  replace "$WF" "projects/$CUR_PROJ"    "projects/$PROJECT_NUMBER"
  replace "$WF" "number: $CUR_PROJ"     "number: $PROJECT_NUMBER"
  replace "$WF" "number === $CUR_PROJ"  "number === $PROJECT_NUMBER"
fi
# Discussions URL
replace "$CFG" "$CUR_DISCUSS" "$REPO_FULL"
# 프로젝트명 (선택)
if [ -n "$PROJECT_NAME" ]; then
  replace ".claude/CLAUDE.md" "$NAME_PLACEHOLDER" "$PROJECT_NAME"
  replace "CONTEXT.md"        "$NAME_PLACEHOLDER" "$PROJECT_NAME"
fi

# 미사용 스택의 포매터 설정 삭제 (스켈레톤은 3개 스택을 모두 담고 있으므로 파생 repo에서 정리)
if [ ${#PRUNE[@]} -gt 0 ]; then
  for p in "${PRUNE[@]}"; do rm -rf "$p"; done
  echo "미사용 스택 설정 삭제: ${PRUNE[*]} (Makefile의 해당 타깃은 도구 부재 시 자동 skip)"
fi

# hooks 실행 권한
chmod +x .claude/hooks/*.sh 2>/dev/null || true

# --- 시크릿 스캔 도구(gitleaks) 점검 — Stop 훅(secrets-scan.sh)이 사용 ---
# git에 포함되지 않은 별도 도구라 머신마다 설치가 필요하다. 미설치여도 훅은
# 안내만 하고 통과하므로(비차단), 여기서 설치까지 챙겨야 게이트가 실제로 켜진다.
GITLEAKS_NOTE=""
if command -v gitleaks >/dev/null 2>&1; then
  echo "gitleaks 확인: $(gitleaks version 2>/dev/null | head -1) (시크릿 게이트 활성)"
elif command -v brew >/dev/null 2>&1; then
  read -r -p "gitleaks 미설치 — 시크릿 유출 게이트에 필요합니다. 지금 brew로 설치할까요? [y/N] " yn
  case "$yn" in
    y|Y) brew install gitleaks || GITLEAKS_NOTE="설치 실패 — 수동 설치: brew install gitleaks";;
    *)   GITLEAKS_NOTE="brew install gitleaks";;
  esac
else
  GITLEAKS_NOTE="Homebrew 없음 — https://github.com/gitleaks/gitleaks#installing 참고"
fi

cat <<EOF

✅ 치환 완료. 자동화로 채울 수 없는 남은 수동 단계:
  1) repo Settings → Secrets and variables → Actions 에 PROJECT_PAT 등록
     (조직 Projects v2 쓰기 권한이 있는 PAT)
  2) 조직 Project(v2)에 Status / Issue Type / 완료 목표일 필드 준비 (선택: Week iteration)
  3) labels.yml 을 main 에 push → 라벨 자동 동기화
  4) .claude/CLAUDE.md / CONTEXT.md / docs/standards.md 의 나머지 TODO(담당자·코딩 표준 등) 채우기
EOF
if [ -n "$GITLEAKS_NOTE" ]; then
  echo "  5) 시크릿 게이트 활성화: gitleaks 설치 필요 — $GITLEAKS_NOTE"
  echo "     (팀원 각자의 머신에도 필요합니다 — ONBOARDING.md B.1 참고)"
fi
