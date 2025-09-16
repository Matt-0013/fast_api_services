"""
Order Service - Microservice for order management operations
Handles CRUD operations for orders linked with users
"""
from fastapi import FastAPI, HTTPException, Depends
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, validator
from datetime import datetime
from typing import List, Optional
import os
import httpx
from sqlalchemy import create_engine, Column, Integer, String, Float, DateTime
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker, Session

# Database configuration
DATABASE_URL = os.getenv("DATABASE_URL", "sqlite:///./orders.db")

# SQLAlchemy setup
engine = create_engine(DATABASE_URL)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

# User service URL for validation
USER_SERVICE_URL = os.getenv("USER_SERVICE_URL", "http://localhost:8001")

# Database Models
class OrderDB(Base):
    __tablename__ = "orders"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, nullable=False, index=True)
    product_name = Column(String(255), nullable=False)
    quantity = Column(Integer, nullable=False)
    price = Column(Float, nullable=False)
    total_amount = Column(Float, nullable=False)
    status = Column(String(50), default="pending")
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

# Create tables
try:
    Base.metadata.create_all(bind=engine)
except Exception as e:
    print(f"Database connection error: {e}")
    print("Running in standalone mode")

# Pydantic Models
class OrderBase(BaseModel):
    user_id: int
    product_name: str
    quantity: int
    price: float
    status: Optional[str] = "pending"
    
    @validator('quantity')
    def quantity_must_be_positive(cls, v):
        if v <= 0:
            raise ValueError('Quantity must be positive')
        return v
    
    @validator('price')
    def price_must_be_positive(cls, v):
        if v <= 0:
            raise ValueError('Price must be positive')
        return v
    
    @validator('status')
    def validate_status(cls, v):
        valid_statuses = ['pending', 'processing', 'completed', 'cancelled']
        if v not in valid_statuses:
            raise ValueError(f'Status must be one of: {valid_statuses}')
        return v

class OrderCreate(OrderBase):
    pass

class OrderUpdate(BaseModel):
    product_name: Optional[str] = None
    quantity: Optional[int] = None
    price: Optional[float] = None
    status: Optional[str] = None
    
    @validator('quantity')
    def quantity_must_be_positive(cls, v):
        if v is not None and v <= 0:
            raise ValueError('Quantity must be positive')
        return v
    
    @validator('price')
    def price_must_be_positive(cls, v):
        if v is not None and v <= 0:
            raise ValueError('Price must be positive')
        return v
    
    @validator('status')
    def validate_status(cls, v):
        if v is not None:
            valid_statuses = ['pending', 'processing', 'completed', 'cancelled']
            if v not in valid_statuses:
                raise ValueError(f'Status must be one of: {valid_statuses}')
        return v

class Order(OrderBase):
    id: int
    total_amount: float
    created_at: datetime
    updated_at: datetime
    
    class Config:
        from_attributes = True

# FastAPI app
app = FastAPI(
    title="Order Service",
    description="Microservice for order management operations",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc"
)

# CORS middleware - restrict in production
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000", "http://localhost:8000"],  # Add your frontend URLs
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "DELETE"],
    allow_headers=["*"],
)

# Database dependency
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# Helper function to validate user exists
async def validate_user_exists(user_id: int) -> bool:
    """Validate if user exists by calling user service"""
    async with httpx.AsyncClient() as client:
        try:
            response = await client.get(f"{USER_SERVICE_URL}/users/{user_id}", timeout=5.0)
            return response.status_code == 200
        except httpx.RequestError:
            # If user service is not available, return False for data integrity
            return False

# Health check endpoint
@app.get("/health")
async def health_check():
    """Health check endpoint"""
    return {
        "status": "healthy",
        "service": "order-service",
        "timestamp": datetime.utcnow().isoformat()
    }

# Order endpoints
@app.post("/orders", response_model=Order, status_code=201)
async def create_order(order: OrderCreate, db: Session = Depends(get_db)):
    """Create a new order"""
    # Validate user exists
    if not await validate_user_exists(order.user_id):
        raise HTTPException(status_code=404, detail="User not found")
    
    # Calculate total amount
    total_amount = order.quantity * order.price
    
    # Create new order
    db_order = OrderDB(
        user_id=order.user_id,
        product_name=order.product_name,
        quantity=order.quantity,
        price=order.price,
        total_amount=total_amount,
        status=order.status
    )
    
    db.add(db_order)
    db.commit()
    db.refresh(db_order)
    
    return db_order

@app.get("/orders", response_model=List[Order])
async def get_orders(skip: int = 0, limit: int = 100, db: Session = Depends(get_db)):
    """Get all orders with pagination"""
    # Validate pagination parameters
    if skip < 0:
        raise HTTPException(status_code=400, detail="Skip must be non-negative")
    if limit <= 0 or limit > 1000:
        raise HTTPException(status_code=400, detail="Limit must be between 1 and 1000")
    
    orders = db.query(OrderDB).offset(skip).limit(limit).all()
    return orders

@app.get("/orders/{order_id}", response_model=Order)
async def get_order(order_id: int, db: Session = Depends(get_db)):
    """Get a specific order by ID"""
    order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if not order:
        raise HTTPException(status_code=404, detail="Order not found")
    
    return order

@app.get("/orders/user/{user_id}", response_model=List[Order])
async def get_user_orders(user_id: int, db: Session = Depends(get_db)):
    """Get all orders for a specific user"""
    # Validate user exists
    if not await validate_user_exists(user_id):
        raise HTTPException(status_code=404, detail="User not found")
    
    orders = db.query(OrderDB).filter(OrderDB.user_id == user_id).all()
    return orders

@app.put("/orders/{order_id}", response_model=Order)
async def update_order(order_id: int, order_update: OrderUpdate, db: Session = Depends(get_db)):
    """Update a specific order"""
    order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if not order:
        raise HTTPException(status_code=404, detail="Order not found")
    
    # Update fields
    update_data = order_update.dict(exclude_unset=True)
    for field, value in update_data.items():
        setattr(order, field, value)
    
    # Recalculate total amount if quantity or price changed
    if 'quantity' in update_data or 'price' in update_data:
        setattr(order, 'total_amount', order.quantity * order.price)
    
    db.commit()
    db.refresh(order)
    
    return order

@app.delete("/orders/{order_id}", status_code=204)
async def delete_order(order_id: int, db: Session = Depends(get_db)):
    """Delete a specific order"""
    order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if not order:
        raise HTTPException(status_code=404, detail="Order not found")
    
    db.delete(order)
    db.commit()
    
    # Return 204 No Content as per REST standards

# API metrics endpoint
@app.get("/metrics")
async def get_metrics(db: Session = Depends(get_db)):
    """Metrics endpoint for monitoring"""
    total_orders = db.query(OrderDB).count()
    
    # Get order status counts
    order_statuses = {}
    orders = db.query(OrderDB).all()
    for order in orders:
        status = order.status
        order_statuses[status] = order_statuses.get(status, 0) + 1
    
    return {
        "service": "order-service",
        "version": "1.0.0",
        "uptime": "active",
        "total_orders": total_orders,
        "order_statuses": order_statuses,
        "endpoints": [
            "/health",
            "/orders",
            "/orders/{order_id}",
            "/orders/user/{user_id}",
            "/metrics"
        ]
    }

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "app:app",
        host="0.0.0.0",
        port=8002,
        reload=True,
        log_level="info"
    )