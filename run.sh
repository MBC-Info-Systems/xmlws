#!/bin/bash
# 빌드 후 컨테이너를 띄운다(처음 한 번, 또는 Dockerfile 을 고쳤을 때).
source "$(dirname "$0")/common.sh"
build "$@"
$DOCKER compose up -d --build || exit 1
wait_up
echo "  로그: $DOCKER compose logs -f $SERVICE"
