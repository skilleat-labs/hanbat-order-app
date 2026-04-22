# ── 한밭푸드 Order Web ────────────────────────────────────
# 목표: 50 MB 이하
FROM nginx:alpine

# 버전 빌드 인자 (메타 정보용; 실제 버전은 런타임에 API에서 조회)
ARG APP_VERSION=1.0.0
ENV APP_VERSION=${APP_VERSION}

# 정적 파일
COPY public/ /usr/share/nginx/html/

# nginx 설정
COPY nginx.conf /etc/nginx/conf.d/default.conf

# API_URL 주입 스크립트
# nginx:alpine의 /docker-entrypoint.d/ 에 있는 *.sh 는 nginx 시작 전 자동 실행됨
COPY env.sh /docker-entrypoint.d/10-env-inject.sh
RUN chmod +x /docker-entrypoint.d/10-env-inject.sh

EXPOSE 80
