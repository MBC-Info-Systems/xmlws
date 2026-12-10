#!/bin/bash
# 빌드 -> graceful 종료 -> 재기동. 빌드를 먼저 해서 컴파일 오류면 기존 서버를 내리지 않는다.
source "$(dirname "$0")/common.sh"
build "$@"
$DOCKER compose stop -t "$STOP_TIMEOUT" "$SERVICE" >/dev/null 2>&1
$DOCKER compose up -d --build --force-recreate || exit 1
wait_up
