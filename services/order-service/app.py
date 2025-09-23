import os
from datetime import datetime, timezone
from typing import Optional, List

from fastapi import FastAPI, HTTPException, Depends, Query
from fastapi.responses import Response
from pydantic import BaseModel, field_validator, ConfigDict
from sqlalchemy import Column, Integer, String, Float, DateTime, create_engine
from sqlalchemy.orm import declarative_base, sessionmaker, Session

# Prometheus
from prometheus_fastapi_instrumentator import Instrumentator
from prometheus_client import Gauge, generate_latest, CONTENT_TYPE_LATEST, REGISTRY

# -------------------------
# Database Setup (env-aware)
# -------------------------
Base = declarative_base()
DATABASE_URL = os.getenv("DATABASE_URL", "sqlite:///./orders.db")
if DATABASE_URL.startswith("mysql://"):
    DATABASE_URL = DATABASE_URL.replace("mysql://", "mysql+pymysql://", 1)

connect_args = {"check_same_thread": False} if DATABASE_URL.startswith("sqlite://") else {}
engine = create_engine(DATABASE_URL, connect_args=connect_args)
SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False)


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


# -------------------------
# SQLAlchemy Model
# -------------------------
class OrderDB(Base):
    __tablename__ = "orders"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, nullable=False)
    product_name = Column(String(255), nullable=False)
    quantity = Column(Integer, nullable=False)
    price = Column(Float, nullable=False)
    total_amount = Column(Float, nullable=False)
    status = Column(String(20), nullable=False, default="pending")
    created_at = Column(DateTime, nullable=False, default=lambda: datetime.now(timezone.utc))
    updated_at = Column(DateTime, nullable=True, default=lambda: datetime.now(timezone.utc),
                        onupdate=lambda: datetime.now(timezone.utc))

    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        if self.status is None:
            self.status = "pending"
        if self.created_at is None:
            self.created_at = datetime.now(timezone.utc)
        if self.updated_at is None:
            self.updated_at = datetime.now(timezone.utc)


# Ensure table exists
Base.metadata.create_all(bind=engine)


# -------------------------
# Pydantic Schemas
# -------------------------
class OrderBase(BaseModel):
    user_id: int
    product_name: str
    quantity: int
    price: float
    status: Optional[str] = "pending"

    @field_validator("quantity")
    @classmethod
    def validate_quantity(cls, v):
        if v <= 0:
            raise ValueError("Quantity must be greater than 0")
        return v

    @field_validator("price")
    @classmethod
    def validate_price(cls, v):
        if v <= 0:
            raise ValueError("Price must be greater than 0")
        return v

    @field_validator("status")
    @classmethod
    def validate_status(cls, v):
        allowed = {"pending", "completed", "cancelled","processing"}
        if v not in allowed:
            raise ValueError(f"Status must be one of {allowed}")
        return v


class OrderCreate(OrderBase):
    pass  # remove total_amount


'''class OrderCreate(OrderBase):
    total_amount: Optional[float] = None

    @field_validator("total_amount", mode="before")
    @classmethod
    def compute_total(cls, v, values):
        if v is None:
            qty = values.get("quantity")
            price = values.get("price")
            if qty is not None and price is not None:
                return qty * price
        return v'''


class OrderUpdate(BaseModel):
    product_name: Optional[str] = None
    quantity: Optional[int] = None
    price: Optional[float] = None
    status: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class OrderOut(OrderBase):
    id: int
    total_amount: float
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


# -------------------------
# FastAPI App + Prometheus
# -------------------------
app = FastAPI(title="Order Service")
Instrumentator().instrument(app).expose(app)

# Safe Gauge registration without duplication
try:
    SERVICE_TOTAL_ORDERS = Gauge("service_total_orders", "Total count of orders", ["service"])
except ValueError:
    # Already registered; fetch existing metric
    SERVICE_TOTAL_ORDERS = [m for m in REGISTRY._collector_to_names if "service_total_orders" in REGISTRY._collector_to_names[m]][0]


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/orders", response_model=OrderOut, status_code=201)
def create_order(order: OrderCreate, db: Session = Depends(get_db)):
    # Compute total_amount on the server
    total_amount = order.quantity * order.price

    # Create OrderDB instance
    db_order = OrderDB(
        user_id=order.user_id,
        product_name=order.product_name,
        quantity=order.quantity,
        price=order.price,
        total_amount=total_amount,
        status=order.status or "pending",
        created_at=datetime.now(timezone.utc),
        updated_at=datetime.now(timezone.utc)
    )

    db.add(db_order)
    db.commit()
    db.refresh(db_order)
    return db_order



@app.get("/orders", response_model=List[OrderOut])
def list_orders(skip: int = Query(0), limit: int = Query(10), db: Session = Depends(get_db)):
    if skip < 0 or limit <= 0:
        raise HTTPException(status_code=400, detail="Invalid pagination parameters")
    return db.query(OrderDB).offset(skip).limit(limit).all()


@app.get("/orders/{order_id}", response_model=OrderOut)
def get_order(order_id: int, db: Session = Depends(get_db)):
    order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if not order:
        raise HTTPException(status_code=404, detail="Order not found")
    return order


@app.put("/orders/{order_id}", response_model=OrderOut)
def update_order(order_id: int, order_update: OrderUpdate, db: Session = Depends(get_db)):
    order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if not order:
        raise HTTPException(status_code=404, detail="Order not found")

    for field, value in order_update.model_dump(exclude_unset=True).items():
        setattr(order, field, value)

    if getattr(order, "quantity", None) and getattr(order, "price", None):
        order.total_amount = order.quantity * order.price

    order.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(order)
    return order


@app.delete("/orders/{order_id}")
def delete_order(order_id: int, db: Session = Depends(get_db)):
    order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if not order:
        raise HTTPException(status_code=404, detail="Order not found")
    db.delete(order)
    db.commit()
    return {"message": "Order deleted"}


@app.get("/metrics")
def metrics(db: Session = Depends(get_db)):
    total_orders = db.query(OrderDB).count()
    SERVICE_TOTAL_ORDERS.labels(service="order-service").set(total_orders)
    data = generate_latest()
    return Response(content=data, media_type=CONTENT_TYPE_LATEST)


@app.get("/orders/user/{user_id}", response_model=List[OrderOut])
def get_orders_by_user(user_id: int, db: Session = Depends(get_db)):
    orders = db.query(OrderDB).filter(OrderDB.user_id == user_id).all()
    if not orders:
        raise HTTPException(status_code=404, detail="No orders found for this user")
    return orders

