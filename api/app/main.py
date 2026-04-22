import asyncio
import os
import socket
import time
from contextlib import asynccontextmanager
from datetime import datetime, timedelta
from typing import Optional

from fastapi import Depends, FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import text
from sqlalchemy.orm import Session

from .database import get_db, init_db
from .models import Order
from .seed import seed_db

# ── 환경변수 ──────────────────────────────────────────────
APP_VERSION = os.getenv("APP_VERSION", "1.0.0")
IS_V2 = APP_VERSION.startswith("2.")
DEPLOY_HELL_MODE = os.getenv("DEPLOY_HELL_MODE", "false").lower() == "true"
SLOW_MODE = os.getenv("SLOW_MODE", "false").lower() == "true"

HOSTNAME = socket.gethostname()
START_TIME = datetime.now()


# ── 라이프사이클 ───────────────────────────────────────────
@asynccontextmanager
async def lifespan(app: FastAPI):
    init_db()
    seed_db()
    yield


# ── FastAPI 앱 ────────────────────────────────────────────
app = FastAPI(title="한밭푸드 주문 API", version=APP_VERSION, lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ── 미들웨어: 고통 체험 모드 ──────────────────────────────
@app.middleware("http")
async def mode_middleware(request: Request, call_next):
    # DEPLOY_HELL_MODE: 시작 후 10초간 503 반환
    if DEPLOY_HELL_MODE:
        elapsed = (datetime.now() - START_TIME).total_seconds()
        if elapsed < 10:
            return JSONResponse(
                status_code=503,
                content={
                    "detail": "Service starting up...",
                    "retryAfter": int(10 - elapsed),
                },
            )

    # SLOW_MODE: 모든 요청에 500ms 지연
    if SLOW_MODE:
        await asyncio.sleep(0.5)

    return await call_next(request)


# ── 배송 추적 단계 생성 ────────────────────────────────────
def _get_tracking_stages(order: Order) -> list:
    try:
        d = datetime.fromisoformat(order.ordered_at)
    except ValueError:
        d = datetime.now()

    plan = [
        ("주문접수", ["결제완료", "배송중", "배송완료"],
         d.replace(hour=9,  minute=0,  second=0, microsecond=0)),
        ("상품준비", ["배송중", "배송완료"],
         d.replace(hour=14, minute=30, second=0, microsecond=0)),
        ("배송시작", ["배송중", "배송완료"],
         (d + timedelta(days=1)).replace(hour=8,  minute=15, second=0, microsecond=0)),
        ("배송중",  ["배송중", "배송완료"],
         (d + timedelta(days=1)).replace(hour=10, minute=0,  second=0, microsecond=0)),
        ("배송완료", ["배송완료"], None),
    ]

    result = []
    for stage_name, done_statuses, at_time in plan:
        done = order.status in done_statuses
        if stage_name == "배송완료" and done and order.expected_arrival:
            try:
                at = datetime.fromisoformat(order.expected_arrival).replace(
                    hour=18, minute=0, second=0, microsecond=0
                ).isoformat()
            except ValueError:
                at = None
        elif done and at_time:
            at = at_time.isoformat()
        else:
            at = None
        result.append({"stage": stage_name, "done": done, "at": at})

    return result


# ── 주문 직렬화 ──────────────────────────────────────────
def _serialize_order(order: Order) -> dict:
    data: dict = {
        "orderId":      order.order_id,
        "userId":       order.user_id,
        "productName":  order.product_name,
        "amount":       order.amount,
        "status":       order.status,
        "orderedAt":    order.ordered_at,
    }
    if IS_V2:
        data["expectedArrival"] = order.expected_arrival
        data["trackingStages"]  = _get_tracking_stages(order)
    return data


# ── 엔드포인트 ────────────────────────────────────────────

@app.get("/health")
def health(db: Session = Depends(get_db)):
    """헬스체크: DB orders 테이블 접근 가능 여부까지 확인"""
    try:
        count = db.execute(text("SELECT COUNT(*) FROM orders")).scalar()
        return {"status": "ok", "version": APP_VERSION, "orderCount": count}
    except Exception as exc:
        raise HTTPException(status_code=503, detail=f"DB error: {exc}")


@app.get("/version")
def version():
    """버전 및 테마 정보 (Web에서 테마 결정에 사용)"""
    if IS_V2:
        return {
            "version":  APP_VERSION,
            "theme":    "green",
            "features": ["order_list", "order_detail", "expected_arrival", "delivery_tracking"],
        }
    return {
        "version":  APP_VERSION,
        "theme":    "blue",
        "features": ["order_list", "order_detail"],
    }


@app.get("/orders")
def list_orders(
    userId: int = Query(..., description="조회할 사용자 ID"),
    db: Session = Depends(get_db),
):
    """주문 목록 조회 (meta.containerInstanceId로 스케일 아웃 체감)"""
    t0 = time.time()

    orders = (
        db.query(Order)
        .filter(Order.user_id == userId)
        .order_by(Order.ordered_at.desc())
        .all()
    )

    processing_ms = int((time.time() - t0) * 1000)

    return {
        "data": [_serialize_order(o) for o in orders],
        "meta": {
            "version":             APP_VERSION,
            "containerInstanceId": HOSTNAME,          # 스케일 아웃 시 각기 다른 값
            "respondedAt":         datetime.now().isoformat(),
            "processingTimeMs":    processing_ms,
        },
    }


@app.get("/orders/{order_id}")
def get_order(order_id: str, db: Session = Depends(get_db)):
    """단일 주문 상세 조회"""
    order = db.query(Order).filter(Order.order_id == order_id).first()
    if not order:
        raise HTTPException(status_code=404, detail="Order not found")
    return _serialize_order(order)
