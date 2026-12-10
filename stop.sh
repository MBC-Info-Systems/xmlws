#!/bin/bash
# 컨테이너를 graceful 하게 내린다(SIGKILL 이면 DB 커넥션이 정리되지 않는다).
source "$(dirname "$0")/common.sh"
$DOCKER compose stop -t "$STOP_TIMEOUT" "$SERVICE" || exit 1
for i in $(seq 1 15); do port_in_use || { echo "  $PORT 해제 완료"; exit 0; }; sleep 1; done
echo "ERROR: $PORT 가 아직 사용 중입니다."; exit 1
