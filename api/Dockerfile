# ── 한밭푸드 Order API ────────────────────────────────────
# 목표: 150 MB 이하, non-root 실행
FROM python:3.11-slim

# 비루트 사용자
RUN groupadd -r appuser && \
    useradd  -r -g appuser -m -d /home/appuser appuser

WORKDIR /app

# requirements 먼저 복사 → pip 레이어 캐시 활용
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# 애플리케이션 코드
COPY app/ ./app/

# SQLite 저장 디렉터리 (VOLUME 선언 전에 권한 설정)
RUN mkdir -p /app/data && chown -R appuser:appuser /app

# 버전 빌드 인자 → 런타임 환경변수
ARG APP_VERSION=1.0.0
ENV APP_VERSION=${APP_VERSION} \
    DB_PATH=/app/data/orders.db

VOLUME /app/data

EXPOSE 8080

USER appuser

HEALTHCHECK --interval=30s --timeout=10s --start-period=10s --retries=3 \
    CMD python -c \
    "import urllib.request; urllib.request.urlopen('http://localhost:8080/health')" \
    || exit 1

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8080"]
