#!/bin/sh
# /docker-entrypoint.d/ 에 위치 → nginx 시작 전 자동 실행
# API_URL → app.js 의 %%API_URL%% 플레이스홀더에 주입 (브라우저 측 fetch 경로)
# nginx proxy_pass는 nginx.conf에 http://hanbat-api/ 로 하드코딩됨

set -e

: "${API_URL:=/api}"
: "${API_BACKEND:=http://hanbat-api}"

# trailing slash 보장 (nginx proxy_pass path stripping에 필요)
API_BACKEND_URL="${API_BACKEND%/}/"

echo "[env.sh] Injecting API_URL=${API_URL} into app.js"
sed -i "s|%%API_URL%%|${API_URL}|g" /usr/share/nginx/html/app.js

echo "[env.sh] Injecting API_BACKEND_URL=${API_BACKEND_URL} into nginx.conf"
sed -i "s|%%API_BACKEND_URL%%|${API_BACKEND_URL}|g" /etc/nginx/conf.d/default.conf

echo "[env.sh] Done."
