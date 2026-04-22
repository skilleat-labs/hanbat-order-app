import os
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, DeclarativeBase

# Docker: ENV DB_PATH=/app/data/orders.db
# 로컬:   기본값 ./data/orders.db (api/ 디렉터리 기준)
DB_PATH = os.getenv("DB_PATH", "./data/orders.db")

# 디렉터리 자동 생성
_db_dir = os.path.dirname(os.path.abspath(DB_PATH))
os.makedirs(_db_dir, exist_ok=True)

DATABASE_URL = f"sqlite:///{os.path.abspath(DB_PATH)}"

engine = create_engine(
    DATABASE_URL,
    connect_args={"check_same_thread": False},
)

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


class Base(DeclarativeBase):
    pass


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def init_db():
    from .models import Order  # noqa: F401  (테이블 등록용)
    Base.metadata.create_all(bind=engine)
