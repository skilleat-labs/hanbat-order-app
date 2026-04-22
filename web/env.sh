#!/bin/sh
# /docker-entrypoint.d/ 에 위치 → nginx 시작 전 자동 실행
# API_URL     → app.js 의 %%API_URL%% 플레이스홀더에 주입 (브라우저 측 fetch 경로)
# API_BACKEND → nginx.conf 의 %%API_BACKEND%% 플레이스홀더에 주입 (nginx proxy_pass 대상)

set -e

: "${API_URL:=http://localhost:8080}"
: "${API_BACKEND:=http://localhost:8080}"

echo "[env.sh] Injecting API_URL=${API_URL} into app.js"
sed -i "s|%%API_URL%%|${API_URL}|g" /usr/share/nginx/html/app.js

echo "[env.sh] Injecting API_BACKEND=${API_BACKEND} into nginx.conf"
sed -i "s|%%API_BACKEND%%|${API_BACKEND}|g" /etc/nginx/conf.d/default.conf

echo "[env.sh] Done."
