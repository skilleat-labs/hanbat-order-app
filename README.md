# 한밭푸드 주문 조회 시스템

> **Azure Container Apps 강의 실습용** — LG CNS 클라우드 AX 전문가 과정
> Skilleat / Nuri Kim

---

## 프로젝트 소개

**한밭푸드**는 신선 식재료 새벽 배달 서비스입니다.
이 레포지토리는 **AS-IS(docker-compose) 체험 → TO-BE(ACA 이관) 실습**을 위한 교육용 시뮬레이션입니다.

| 단계 | 내용 |
|------|------|
| Phase 1 (AS-IS) | docker-compose로 로컬 실행 → 배포·스케일·점진배포의 한계 체험 |
| Phase 2 (ACA 이관) | 동일 이미지를 Azure Container Apps에 배포 |
| Phase 3 (Revision) | v1 → v2 무중단 Revision 배포 |
| Phase 4 (Scale) | HTTP Scale Rule 설정 + 부하 테스트로 자동 스케일 체감 |

---

## 빠른 시작 (docker-compose)

```bash
git clone <repo-url>
cd hanbat-order-app

docker compose up -d

# 브라우저 접속
open http://localhost:8000

# API 직접 호출
curl http://localhost:8080/health
curl "http://localhost:8080/orders?userId=3030"
```

> **원격 VM에서 접속하는 경우**
> `docker-compose.yml`의 `API_URL=http://localhost:8080` 을
> `API_URL=http://<VM-공인IP>:8080` 으로 변경한 뒤 재시작:
> ```bash
> API_URL=http://<VM-IP>:8080 docker compose up -d
> ```

---

## 아키텍처

```mermaid
graph LR
    Browser["🖥️ 브라우저\n:8000"] -->|"GET /orders"| Web["🌐 Web\nnginx:alpine\n:80"]
    Browser -->|"GET /orders (API_URL)"| API
    Web -->|"정적 파일 서빙"| Browser
    API["⚙️ API\nFastAPI\n:8080"] -->|"SQLite R/W"| DB[("🗄️ orders.db\nSQLite")]

    subgraph docker-compose
        Web
        API
        DB
    end
```

---

## 환경변수 표

| 컨테이너 | 변수 | 기본값 | 설명 |
|---------|------|--------|------|
| api | `APP_VERSION` | `1.0.0` | `2.x.x` 이면 v2 응답 활성 |
| api | `DB_PATH` | `/app/data/orders.db` | SQLite 파일 경로 |
| api | `DEPLOY_HELL_MODE` | `false` | `true`: 시작 후 10초간 503 반환 |
| api | `SLOW_MODE` | `false` | `true`: 모든 응답에 500ms 지연 |
| web | `API_URL` | `http://localhost:8080` | 브라우저가 호출할 API 주소 |

---

## v1 vs v2 차이

| 항목 | v1 (blue) | v2 (green) |
|------|-----------|------------|
| 테마 | 파란색 | 초록색 + NEW 🎉 뱃지 |
| `/version` theme | `"blue"` | `"green"` |
| `/orders` 응답 | 기본 6개 필드 | + `expectedArrival`, `trackingStages` |

---

## 고통 체험 가이드 (Phase 1)

### 체험 1 — 배포 지옥 (v1 → v2 전환 중 서비스 중단)

```bash
./scripts/pain-1-deploy-hell.sh
```

**기대되는 관찰**
- 모니터링 루프에서 502/503/ERR 발생
- 컨테이너 재생성(Recreate) 중 약 2~5초 서비스 중단

---

### 체험 2 — 스케일 불가 (포트 충돌)

```bash
./scripts/pain-2-scale-fail.sh
```

**기대되는 관찰**
- `--scale api=3` 시도 시 포트 8080 충돌 오류
- docker compose 단독으로는 수평 스케일 어려움

---

### 체험 3 — 점진 배포 불가 (All-or-Nothing)

```bash
./scripts/pain-3-downtime.sh
```

**기대되는 관찰**
- v1→v2 전환이 100% 한꺼번에 이루어짐
- 80:20 트래픽 분할은 추가 인프라 없이 불가능

---

## ACA 이관 가이드 (Phase 2~4)

### 사전 조건

```bash
az login
az extension add --name containerapp
az provider register --namespace Microsoft.App
az provider register --namespace Microsoft.OperationalInsights
```

### Phase 2: ACA 환경 + 앱 배포

```bash
RG="rg-hanbat"
ENV="cae-hanbat"
LOCATION="koreacentral"

# 리소스 그룹
az group create --name $RG --location $LOCATION

# Container Apps 환경
az containerapp env create \
  --name $ENV \
  --resource-group $RG \
  --location $LOCATION

# ── API 배포 (Internal Ingress) ──────────────────────────
az containerapp create \
  --name api \
  --resource-group $RG \
  --environment $ENV \
  --image skilleat/hanbat-order-api:v1.0.0 \
  --target-port 8080 \
  --ingress internal \
  --min-replicas 1 \
  --max-replicas 10 \
  --env-vars APP_VERSION=1.0.0

# API Internal FQDN 조회
API_FQDN=$(az containerapp show \
  --name api --resource-group $RG \
  --query properties.configuration.ingress.fqdn -o tsv)

echo "API FQDN: $API_FQDN"

# ── Web 배포 (External Ingress) ──────────────────────────
az containerapp create \
  --name web \
  --resource-group $RG \
  --environment $ENV \
  --image skilleat/hanbat-order-web:v1.0.0 \
  --target-port 80 \
  --ingress external \
  --min-replicas 1 \
  --max-replicas 5 \
  --env-vars "API_URL=https://${API_FQDN}"

# Web 주소 확인
az containerapp show \
  --name web --resource-group $RG \
  --query properties.configuration.ingress.fqdn -o tsv
```

### Phase 3: Revision 기반 무중단 배포 (v1 → v2)

```bash
# 다중 Revision 모드 활성화
az containerapp revision set-mode \
  --name api --resource-group $RG --mode multiple
az containerapp revision set-mode \
  --name web --resource-group $RG --mode multiple

# v2 Revision 생성 (트래픽은 아직 v1으로)
az containerapp update \
  --name api --resource-group $RG \
  --image skilleat/hanbat-order-api:v2.0.0 \
  --set-env-vars APP_VERSION=2.0.0 \
  --revision-suffix v2

az containerapp update \
  --name web --resource-group $RG \
  --image skilleat/hanbat-order-web:v2.0.0 \
  --revision-suffix v2

# Revision 목록 확인
az containerapp revision list --name api --resource-group $RG \
  --query "[].{name:name, active:properties.active, traffic:properties.trafficWeight}" \
  -o table

# 트래픽 80:20 카나리 배포
az containerapp ingress traffic set \
  --name api --resource-group $RG \
  --revision-weight \
    api--v1=80 \
    api--v2=20

# 문제 없으면 100% 전환
az containerapp ingress traffic set \
  --name api --resource-group $RG \
  --revision-weight api--v2=100

# 문제 발생 시 즉시 롤백
# az containerapp ingress traffic set \
#   --name api --resource-group $RG \
#   --revision-weight api--v1=100
```

### Phase 4: 자동 스케일 (HTTP 동시 요청 기반)

```bash
# HTTP Scale Rule: 동시 요청 10개당 Replica 1개 추가
az containerapp update \
  --name api --resource-group $RG \
  --min-replicas 1 \
  --max-replicas 10 \
  --scale-rule-name http-scale \
  --scale-rule-type http \
  --scale-rule-http-concurrency 10

# 부하 테스트 (스케일 아웃 체감)
WEB_FQDN=$(az containerapp show \
  --name web --resource-group $RG \
  --query properties.configuration.ingress.fqdn -o tsv)

./scripts/load-test.sh $WEB_FQDN 50 120

# Replica 수 모니터링
watch -n 2 "az containerapp replica list \
  --name api --resource-group $RG \
  --query 'length(@)'"
```

---

## 멀티아키 빌드 + Docker Hub 푸시

```bash
docker login  # skilleat 계정

# 드라이런 (빌드만, 푸시 없음)
./scripts/build-push-all.sh --dry-run

# 실제 푸시 (승인 후)
./scripts/build-push-all.sh
```

---

## 라이선스

MIT © 2026 Skilleat / Nuri Kim
