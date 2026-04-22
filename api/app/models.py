from sqlalchemy import Column, Integer, String
from .database import Base


# ── SQLAlchemy ORM 모델 ───────────────────────────────────
class Order(Base):
    __tablename__ = "orders"

    order_id = Column(String, primary_key=True)
    user_id = Column(Integer, nullable=False, index=True)
    product_name = Column(String, nullable=False)
    amount = Column(Integer, nullable=False)
    status = Column(String, nullable=False)          # 결제완료 | 배송중 | 배송완료
    ordered_at = Column(String, nullable=False)      # YYYY-MM-DD
    expected_arrival = Column(String, nullable=True) # YYYY-MM-DD  (v2에서 노출)
