#!/usr/bin/env bash
# skeleton(dev-team-claude-skeleton) → 이 repo 동기화.
# 관리 대상은 scripts/skeleton-sync.manifest 등재 경로뿐이다.
#
# 사용법:
#   ./scripts/sync-skeleton.sh --dry-run   # 변경 리포트만 (파일 변경 없음)
#   ./scripts/sync-skeleton.sh             # working tree에 복사 — 커밋은 사람이
#
# 역방향 규칙: manifest 등재 파일을 이 repo에서만 고치면 다음 sync 때 덮여
# 사라진다. hooks/skills 개선은 skeleton repo에 PR로 올린 뒤 sync로 받는다.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MANIFEST="$REPO_ROOT/scripts/skeleton-sync.manifest"
STATE_FILE="$REPO_ROOT/scripts/.skeleton-sync-state"
SKELETON_REPO="MBC-Info-Systems/dev-team-claude-skeleton"

DRY_RUN=false
case "${1:-}" in
  '') ;;
  --dry-run) DRY_RUN=true;;
  *) echo "알 수 없는 인자: $1" >&2; echo "사용법: $0 [--dry-run]" >&2; exit 1;;
esac

command -v gh >/dev/null 2>&1 || { echo "gh CLI가 필요합니다 (gh auth login)" >&2; exit 1; }
[ -f "$MANIFEST" ] || { echo "manifest 없음: $MANIFEST" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

gh repo clone "$SKELETON_REPO" "$tmp/skeleton" -- --depth 1 -q
sha="$(git -C "$tmp/skeleton" rev-parse --short HEAD)"
sha_date="$(git -C "$tmp/skeleton" log -1 --format=%cs)"

last_sync="(기록 없음)"
[ -f "$STATE_FILE" ] && last_sync="$(cat "$STATE_FILE")"
echo "[sync-skeleton] skeleton@$sha ($sha_date) / 마지막 동기화: $last_sync"

new=0 updated=0 same=0 removed=0
while IFS= read -r pattern; do
  case "$pattern" in ''|'#'*) continue;; esac
  files="$(git -C "$tmp/skeleton" ls-files -- "$pattern")"
  if [ -z "$files" ]; then
    echo "  REMOVED? $pattern — skeleton에 더 이상 없음 (manifest 정리 여부는 사람이 판단; 로컬 파일은 삭제하지 않음)"
    removed=$((removed+1))
    continue
  fi
  while IFS= read -r f; do
    src="$tmp/skeleton/$f"
    dst="$REPO_ROOT/$f"
    if [ ! -e "$dst" ]; then
      echo "  NEW      $f"
      new=$((new+1))
    elif ! cmp -s "$src" "$dst"; then
      echo "  UPDATE   $f"
      updated=$((updated+1))
    else
      same=$((same+1))
      continue
    fi
    if [ "$DRY_RUN" = false ]; then
      mkdir -p "$(dirname "$dst")"
      cp -f "$src" "$dst"
      chmod --reference="$src" "$dst" 2>/dev/null || true
    fi
  done <<< "$files"
done < "$MANIFEST"

echo "[sync-skeleton] NEW=$new UPDATE=$updated SAME=$same REMOVED?=$removed"
if [ "$DRY_RUN" = true ]; then
  echo "[sync-skeleton] dry-run — 파일 변경 없음"
  exit 0
fi
printf '%s %s (synced %s)\n' "$sha" "$sha_date" "$(date '+%Y-%m-%d %H:%M:%S')" > "$STATE_FILE"
echo "[sync-skeleton] 완료 — git diff 검토 후 커밋하세요. state: $STATE_FILE"
