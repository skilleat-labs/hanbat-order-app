#!/bin/bash
# ================================================================
# 멀티아키 빌드 + Docker Hub 푸시 자동화
# ================================================================
# 사전 조건:
#   1. docker login (skilleat 계정)
#   2. docker buildx 지원 Docker 설치
#
# 사용법:
#   ./scripts/build-push-all.sh        # 모든 이미지 빌드 + 푸시
#   ./scripts/build-push-all.sh --dry-run  # 빌드만, 푸시 없음
# ================================================================
set -e

DRY_RUN=false
if [[ "${1}" == "--dry-run" ]]; then
  DRY_RUN=true
  echo "[DRY RUN 모드] 빌드만 실행, Docker Hub 푸시 없음"
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "${SCRIPT_DIR}")"

# ── Docker Hub 로그인 확인 ────────────────────────────────
if ! docker info 2>/dev/null | grep -q "Username"; then
  echo "[ERROR] Docker Hub 로그인이 필요합니다."
  echo "        실행: docker login"
  exit 1
fi

# ── buildx 빌더 준비 ─────────────────────────────────────
BUILDER_NAME="hanbat-builder"
docker buildx inspect "${BUILDER_NAME}" > /dev/null 2>&1 || \
  docker buildx create --name "${BUILDER_NAME}" --use
docker buildx use "${BUILDER_NAME}"
docker buildx inspect --bootstrap > /dev/null

echo
echo "======================================================"
echo "  한밭푸드 이미지 멀티아키 빌드 + 푸시"
echo "  Platform: linux/amd64 + linux/arm64"
echo "======================================================"

PUSH_FLAG="--push"
if $DRY_RUN; then
  PUSH_FLAG="--load"
fi

# ── API v1 ───────────────────────────────────────────────
echo
echo "[1/4] API v1.0.0 빌드..."
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --build-arg APP_VERSION=1.0.0 \
  -t skilleat/hanbat-order-api:v1.0.0 \
  ${PUSH_FLAG} \
  "${PROJECT_ROOT}/api"

# ── API v2 ───────────────────────────────────────────────
echo
echo "[2/4] API v2.0.0 빌드..."
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --build-arg APP_VERSION=2.0.0 \
  -t skilleat/hanbat-order-api:v2.0.0 \
  -t skilleat/hanbat-order-api:latest \
  ${PUSH_FLAG} \
  "${PROJECT_ROOT}/api"

# ── Web v1 ───────────────────────────────────────────────
echo
echo "[3/4] Web v1.0.0 빌드..."
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --build-arg APP_VERSION=1.0.0 \
  -t skilleat/hanbat-order-web:v1.0.0 \
  ${PUSH_FLAG} \
  "${PROJECT_ROOT}/web"

# ── Web v2 ───────────────────────────────────────────────
echo
echo "[4/4] Web v2.0.0 빌드..."
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --build-arg APP_VERSION=2.0.0 \
  -t skilleat/hanbat-order-web:v2.0.0 \
  -t skilleat/hanbat-order-web:latest \
  ${PUSH_FLAG} \
  "${PROJECT_ROOT}/web"

echo
echo "======================================================"
echo "  완료!"
if ! $DRY_RUN; then
  echo
  echo "  Docker Hub에서 확인:"
  echo "    https://hub.docker.com/r/skilleat/hanbat-order-api/tags"
  echo "    https://hub.docker.com/r/skilleat/hanbat-order-web/tags"
fi
echo "======================================================"
