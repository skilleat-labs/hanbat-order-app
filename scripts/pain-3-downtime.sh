#!/bin/bash
# ================================================================
# 고통 체험 3: 점진 배포 불가 (All-or-Nothing)
# ================================================================
# 강사 멘트:
#   "카나리 배포, 80:20 트래픽 분할... 들어보셨죠?
#    docker compose로 해보겠습니다. 스포: 안 됩니다."
# ================================================================

API_URL="http://localhost:8080"

echo "======================================================"
echo "  고통 체험 3: 점진 배포 불가"
echo "======================================================"
echo

echo "[ 현재 상황 ] v1이 트래픽 100%를 처리 중"
curl -s "${API_URL}/version" | python3 -c \
  "import json,sys; d=json.load(sys.stdin); print(f'  버전: {d[\"version\"]}  테마: {d[\"theme\"]}')" 2>/dev/null
echo

echo "[ 목표 ] 80% → v1, 20% → v2 로 트래픽 분할 카나리 배포"
echo
echo "  시도 1: docker compose 자체 기능으로 트래픽 분할?"
echo "  --------------------------------------------------------"
echo "  docker compose에는 트래픽 가중치(weight) 기능이 없습니다."
echo "  → 불가능"
echo
echo "  시도 2: 직접 nginx 가중치 설정?"
echo "  --------------------------------------------------------"
cat << 'EOF'
  upstream backend {
      server api_v1:8080 weight=8;   # 80%
      server api_v2:8080 weight=2;   # 20%
  }
EOF
echo
echo "  → 추가 nginx 컨테이너 + 네트워크 설계 필요"
echo "  → 서비스가 늘어날수록 더 복잡해짐"
echo "  → 직접 구성·운영 부담 발생"
echo

echo "[ 실제 docker compose v2 배포 ]"
echo "  v1 → v2 전환은 '전부 아니면 전무(All-or-Nothing)'"
echo "  트래픽 전환이 100% 한꺼번에 일어납니다."
echo
echo "  배포 전 상태 확인:"
curl -s "${API_URL}/version" | python3 -c \
  "import json,sys; d=json.load(sys.stdin); print(f'  → {d[\"version\"]} ({d[\"theme\"]})')" 2>/dev/null

echo
echo "  v2로 배포..."
docker compose -f docker-compose.yml -f docker-compose.v2.yml up -d 2>&1 | \
  grep -E "Recreat|Started" || true
sleep 3

echo "  배포 후 상태:"
curl -s "${API_URL}/version" | python3 -c \
  "import json,sys; d=json.load(sys.stdin); print(f'  → {d[\"version\"]} ({d[\"theme\"]})')" 2>/dev/null

echo
echo "======================================================"
echo "  결과 분석"
echo "======================================================"
echo "  · 트래픽이 v1 100% → v2 100% 로 순간 전환됩니다."
echo "  · 카나리 배포, 블루/그린 배포를 직접 구현하려면:"
echo "    → 별도 로드밸런서, 두 세트의 컨테이너, 가중치 관리 스크립트..."
echo
echo "  Azure Container Apps에서는?"
echo "  az containerapp ingress traffic set \\"
echo "    --revision-weight v1=80 v2=20   # 단 한 줄!"
echo
echo "  · 문제 발생 시 즉시 롤백:"
echo "  az containerapp ingress traffic set \\"
echo "    --revision-weight v1=100 v2=0   # 0초 롤백"
echo "======================================================"

echo
echo "[ 체험 종료 ] v1으로 롤백..."
docker compose up -d 2>&1 | grep -E "Recreat|Started" || true
echo "v1 복원 완료"
