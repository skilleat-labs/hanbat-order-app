#!/bin/sh
# /docker-entrypoint.d/ 에 위치 → nginx 시작 전 자동 실행
# API_URL 환경변수를 app.js의 %%API_URL%% 플레이스홀더에 주입한다.

set -e

: "${API_URL:=http://localhost:8080}"

echo "[env.sh] Injecting API_URL=${API_URL} into app.js"

sed -i "s|%%API_URL%%|${API_URL}|g" /usr/share/nginx/html/app.js

echo "[env.sh] Done."
