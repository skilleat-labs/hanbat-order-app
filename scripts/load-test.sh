#!/bin/bash
# ================================================================
# ACA 부하 테스트 (Phase 4: 스케일 아웃 체감)
# ================================================================
# 사용법:
#   ./load-test.sh <FQDN> [동시요청수] [지속시간초]
#
# 예시:
#   ./load-test.sh myapp.koreacentral.azurecontainerapps.io 50 120
#   ./load-test.sh localhost:8080 10 30  (로컬 테스트)
# ================================================================

FQDN="${1:-localhost:8080}"
CONCURRENT="${2:-50}"
DURATION="${3:-120}"

# https vs http 결정
if [[ "$FQDN" == *"azurecontainerapps.io"* ]]; then
  BASE_URL="https://${FQDN}"
else
  BASE_URL="http://${FQDN}"
fi

echo "======================================================"
echo "  ACA 부하 테스트"
echo "======================================================"
echo "  엔드포인트 : ${BASE_URL}"
echo "  동시 요청  : ${CONCURRENT}개"
echo "  지속 시간  : ${DURATION}초"
echo "======================================================"
echo
echo "부하 발생 중... (Ctrl+C로 중단)"
echo "※ ACA 콘솔에서 Replica 수가 늘어나는지 확인하세요"
echo

PIDS=()
for i in $(seq 1 "$CONCURRENT"); do
  (
    while true; do
      curl -s "${BASE_URL}/api/orders?userId=3030" > /dev/null 2>&1 || true
    done
  ) &
  PIDS+=($!)
done

# 지속 시간 동안 containerInstanceId 변화 모니터링
echo "── containerInstanceId 변화 (스케일 아웃 확인) ──"
for i in $(seq 1 "$DURATION"); do
  INSTANCE=$(curl -s "${BASE_URL}/api/orders?userId=3030" 2>/dev/null | \
    python3 -c "import json,sys; d=json.load(sys.stdin); print(d['meta']['containerInstanceId'])" 2>/dev/null || echo "ERR")
  TS=$(date +%H:%M:%S)
  echo "  ${TS}  Replica: ${INSTANCE}"
  sleep 1
done

echo
echo "부하 테스트 종료 중..."
for pid in "${PIDS[@]}"; do
  kill "$pid" 2>/dev/null || true
done
wait 2>/dev/null

echo "완료."
