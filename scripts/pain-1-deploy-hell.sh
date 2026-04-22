#!/bin/bash
# ================================================================
# 고통 체험 1: 배포 지옥 (v1 → v2 전환 중 서비스 중단)
# ================================================================
# 강사 멘트:
#   "지금 실제로 '한밭푸드 홈페이지가 안 열려요' 라는 CS 티켓이 들어옵니다.
#    이게 도커 컴포즈로 배포할 때의 현실입니다."
#
# 사전 조건: docker compose up -d 로 v1이 실행 중이어야 함
# ================================================================
set -e

COMPOSE_FILE="${1:-docker-compose.yml}"
API_URL="http://localhost:8080"

echo "======================================================"
echo "  고통 체험 1: 배포 지옥"
echo "======================================================"
echo

echo "[ 1단계 ] 현재 v1 서버 상태 확인"
curl -s "${API_URL}/version" | python3 -m json.tool 2>/dev/null || \
  { echo "ERROR: API 서버에 연결할 수 없습니다. docker compose up -d 를 먼저 실행하세요."; exit 1; }
echo

echo "[ 2단계 ] 백그라운드에서 HTTP 상태 모니터링 시작 (20초간)"
echo "          → 배포 중 에러가 발생하면 여기서 확인됩니다"
echo

(
  for i in $(seq 1 40); do
    STATUS=$(curl -s -o /dev/null -w "%{http_code}" --max-time 2 "${API_URL}/health" 2>/dev/null || echo "ERR")
    TS=$(date +%H:%M:%S)
    if [ "$STATUS" = "200" ]; then
      echo "  ${TS}  [OK ] HTTP ${STATUS}"
    else
      echo "  ${TS}  [!!!] HTTP ${STATUS}  ← 서비스 중단 발생!"
    fi
    sleep 0.5
  done
) &
MONITOR_PID=$!

sleep 2

echo "[ 3단계 ] v2 배포 시작 (docker compose recreate)"
echo "          → 이 시점부터 서비스가 일시 중단됩니다"
echo
docker compose -f docker-compose.yml -f docker-compose.v2.yml up -d 2>&1 | \
  grep -E "Recreat|Started|Running" || true

wait $MONITOR_PID

echo
echo "======================================================"
echo "  결과 분석"
echo "======================================================"
echo "  · 배포 중 000ERR 발생을 확인했을 것입니다."
echo "  · 000ERR = HTTP 응답 자체가 없음 (연결 거부) — 503보다 더 심각한 상태입니다."
echo "  · docker compose는 컨테이너를 재생성(Recreate)하므로"
echo "    잠깐이라도 서비스가 중단됩니다."
echo
echo "  Azure Container Apps에서는?"
echo "  · Revision 기반 배포: v1 Revision이 살아있는 상태에서"
echo "    v2 Revision이 준비됩니다 (Health Probe 통과 후 트래픽 전환)"
echo "  · 중단 시간 = 0초"
echo "======================================================"

echo
echo "[ 체험 종료 ] v1으로 롤백..."
docker compose up -d 2>&1 | grep -E "Recreat|Started|Running" || true
echo "v1 복원 완료"
