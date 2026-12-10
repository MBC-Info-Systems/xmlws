# run/restart/stop/make 공용. source 해서 쓴다.
cd "$(dirname "$0")" || exit 1
PORT=8085
SERVICE=xmlws
STOP_TIMEOUT="${STOP_TIMEOUT:-30}"
export JAVA_HOME=/opt/sdkman/candidates/java/21.0.13-amzn   # 운영과 같은 Corretto 21.0.13.1.2

# docker.sock 은 바깥 호스트의 것이라 권한이 없으면 sudo 로 간다(조용히 실패하지 않게 먼저 시험).
if docker info >/dev/null 2>&1; then DOCKER="docker"
elif sudo -n docker info >/dev/null 2>&1; then DOCKER="sudo docker"
else echo "ERROR: docker 에 접근할 수 없습니다."; exit 1
fi

[ -f .env ] || { echo "ERROR: .env 가 없습니다. .env.example 을 복사해 채우세요."; exit 1; }

build() {
    echo "== 빌드 (JDK 21)"
    mvn package "$@" 2>&1 | grep -E "BUILD|ERROR" | grep -v "^\[WARNING\]"
    [ "${PIPESTATUS[0]}" -eq 0 ] || { echo "ERROR: 빌드 실패"; exit 1; }
}

port_in_use() { (exec 3<>/dev/tcp/127.0.0.1/"$PORT") >/dev/null 2>&1; }

wait_up() {
    for i in $(seq 1 60); do
        code=$(curl -s -o /dev/null -w "%{http_code}" -m 2 "http://localhost:$PORT/" 2>/dev/null)
        if [ "$code" != "000" ] && [ -n "$code" ]; then echo "  http://localhost:$PORT/  (응답 $code, ${i}s)"; return 0; fi
        sleep 1
    done
    echo "ERROR: 60초 안에 응답이 없습니다. 로그: $DOCKER compose logs -f $SERVICE"; return 1
}
