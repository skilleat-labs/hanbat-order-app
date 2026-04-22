#!/bin/bash
# ================================================================
# 고통 체험 2: 스케일 불가 (포트 충돌)
# ================================================================
# 강사 멘트:
#   "저녁 8시에 주문이 몰립니다. 서버를 늘려보겠습니다.
#    ...안 되죠? 포트가 하나밖에 없으니까요."
#
# 사전 조건: docker compose up -d 로 v1이 실행 중이어야 함
# ================================================================

API_URL="http://localhost:8080"

echo "======================================================"
echo "  고통 체험 2: 스케일 불가"
echo "======================================================"
echo

echo "[ 1단계 ] 현재 컨테이너 1개 운영 중"
docker compose ps --format "table {{.Name}}\t{{.Image}}\t{{.Status}}"
echo

echo "[ 2단계 ] 부하 발생 (백그라운드, 10초)"
(
  for i in $(seq 1 10); do
    curl -s -o /dev/null "${API_URL}/orders?userId=3030" &
  done
  wait
) &
LOAD_PID=$!

echo "[ 3단계 ] 응답 시간 측정 (5회)"
for i in $(seq 1 5); do
  MS=$(curl -s -o /dev/null -w "%{time_total}" "${API_URL}/orders?userId=3030" 2>/dev/null)
  MS_INT=$(echo "$MS * 1000" | awk '{printf "%.0f", $1}')
  echo "  요청 ${i}: ${MS_INT}ms"
  sleep 0.5
done

kill $LOAD_PID 2>/dev/null; wait 2>/dev/null

echo
echo "[ 4단계 ] API를 3개로 늘려보자! (--scale api=3)"
echo "----------------------------------------------------"
docker compose up -d --scale api=3 2>&1 || true
echo "----------------------------------------------------"
echo
echo "======================================================"
echo "  결과 분석"
echo "======================================================"
echo "  · 포트 8080이 이미 사용 중 → 새 컨테이너 바인딩 실패"
echo "  · docker compose로 수평 스케일을 하려면:"
echo "    - 포트 노출을 제거하고 앞에 로드밸런서(HAProxy 등)를 구성"
echo "    - 각 인스턴스에 다른 포트 할당"
echo "    → 복잡한 추가 인프라가 필요합니다"
echo
echo "  Azure Container Apps에서는?"
echo "  · Scale Rule 한 줄이면 자동 스케일 (1 → 10 Replica)"
echo "  · 로드밸런서, 서비스 디스커버리 = 플랫폼이 자동 처리"
echo "======================================================"
