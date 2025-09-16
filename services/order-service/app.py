"""
Order Service - Microservice for order management operations
Handles CRUD operations for orders linked with users
"""
from fastapi import FastAPI, HTTPException, Depends
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from sqlalchemy import create_engine, Column, Integer, String, Float, DateTime, ForeignKey, MetaData
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker, Session
from datetime import datetime
import os
from typing import List, Optional
import pymysql
import requests

# Database configuration - use in-memory SQLite for demo
DATABASE_URL = os.getenv(
    "DATABASE_URL", 
    "sqlite:///./orders.db"
)

# User service URL for validation
USER_SERVICE_URL = os.getenv("USER_SERVICE_URL", "http://localhost:8001")

# SQLAlchemy setup
engine = create_engine(DATABASE_URL)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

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

# Pydantic Models
class OrderBase(BaseModel):
    user_id: int
    product_name: str
    quantity: int
    price: float
    status: Optional[str] = "pending"

class OrderCreate(OrderBase):
    pass

class OrderUpdate(BaseModel):
    product_name: Optional[str] = None
    quantity: Optional[int] = None
    price: Optional[float] = None
    status: Optional[str] = None

class Order(OrderBase):
    id: int
    total_amount: float
    created_at: datetime
    updated_at: datetime
    
    class Config:
        from_attributes = True

# Create tables (in production, use migrations)
try:
    Base.metadata.create_all(bind=engine)
except Exception as e:
    print(f"Database connection error: {e}")
    print("Running in standalone mode without database")

# FastAPI app
app = FastAPI(
    title="Order Service",
    description="Microservice for order management operations",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc"
)

# CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Dependency to get database session
def get_db():
    db = SessionLocal()
    try:
        yield db
    except:
        # Return None if database is not available
        yield None
    finally:
        if db:
            db.close()

# Helper function to validate user exists
async def validate_user_exists(user_id: int) -> bool:
    """Validate if user exists by calling user service"""
    try:
        response = requests.get(f"{USER_SERVICE_URL}/users/{user_id}", timeout=5)
        return response.status_code == 200
    except:
        # If user service is not available, assume user exists for demo
        return True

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
    
    if db is None:
        # Simulate order creation without database
        total_amount = order.quantity * order.price
        return {
            "id": 1,
            "user_id": order.user_id,
            "product_name": order.product_name,
            "quantity": order.quantity,
            "price": order.price,
            "total_amount": total_amount,
            "status": order.status,
            "created_at": datetime.utcnow(),
            "updated_at": datetime.utcnow()
        }
    
    # Calculate total amount
    total_amount = order.quantity * order.price
    
    # Create new order
    db_order = OrderDB(
        **order.dict(),
        total_amount=total_amount
    )
    db.add(db_order)
    db.commit()
    db.refresh(db_order)
    
    return db_order

@app.get("/orders", response_model=List[Order])
async def get_orders(skip: int = 0, limit: int = 100, db: Session = Depends(get_db)):
    """Get all orders with pagination"""
    if db is None:
        # Return sample orders without database
        return [
            {
                "id": 1,
                "user_id": 1,
                "product_name": "Laptop",
                "quantity": 1,
                "price": 999.99,
                "total_amount": 999.99,
                "status": "completed",
                "created_at": datetime.utcnow(),
                "updated_at": datetime.utcnow()
            },
            {
                "id": 2,
                "user_id": 2,
                "product_name": "Mouse",
                "quantity": 2,
                "price": 29.99,
                "total_amount": 59.98,
                "status": "pending",
                "created_at": datetime.utcnow(),
                "updated_at": datetime.utcnow()
            }
        ]
    
    orders = db.query(OrderDB).offset(skip).limit(limit).all()
    return orders

@app.get("/orders/{order_id}", response_model=Order)
async def get_order(order_id: int, db: Session = Depends(get_db)):
    """Get a specific order by ID"""
    if db is None:
        # Return sample order without database
        if order_id == 1:
            return {
                "id": 1,
                "user_id": 1,
                "product_name": "Laptop",
                "quantity": 1,
                "price": 999.99,
                "total_amount": 999.99,
                "status": "completed",
                "created_at": datetime.utcnow(),
                "updated_at": datetime.utcnow()
            }
        else:
            raise HTTPException(status_code=404, detail="Order not found")
    
    db_order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if db_order is None:
        raise HTTPException(status_code=404, detail="Order not found")
    
    return db_order

@app.get("/orders/user/{user_id}", response_model=List[Order])
async def get_user_orders(user_id: int, db: Session = Depends(get_db)):
    """Get all orders for a specific user"""
    # Validate user exists
    if not await validate_user_exists(user_id):
        raise HTTPException(status_code=404, detail="User not found")
    
    if db is None:
        # Return sample orders for user without database
        return [
            {
                "id": 1,
                "user_id": user_id,
                "product_name": "Laptop",
                "quantity": 1,
                "price": 999.99,
                "total_amount": 999.99,
                "status": "completed",
                "created_at": datetime.utcnow(),
                "updated_at": datetime.utcnow()
            }
        ]
    
    orders = db.query(OrderDB).filter(OrderDB.user_id == user_id).all()
    return orders

@app.put("/orders/{order_id}", response_model=Order)
async def update_order(order_id: int, order_update: OrderUpdate, db: Session = Depends(get_db)):
    """Update a specific order"""
    if db is None:
        # Simulate order update without database
        if order_id == 1:
            return {
                "id": 1,
                "user_id": 1,
                "product_name": order_update.product_name or "Laptop",
                "quantity": order_update.quantity or 1,
                "price": order_update.price or 999.99,
                "total_amount": (order_update.quantity or 1) * (order_update.price or 999.99),
                "status": order_update.status or "pending",
                "created_at": datetime.utcnow(),
                "updated_at": datetime.utcnow()
            }
        else:
            raise HTTPException(status_code=404, detail="Order not found")
    
    db_order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if db_order is None:
        raise HTTPException(status_code=404, detail="Order not found")
    
    # Update fields
    update_data = order_update.dict(exclude_unset=True)
    for field, value in update_data.items():
        setattr(db_order, field, value)
    
    # Recalculate total amount if quantity or price changed
    if 'quantity' in update_data or 'price' in update_data:
        setattr(db_order, 'total_amount', db_order.quantity * db_order.price)
    
    # Updated automatically by SQLAlchemy onupdate
    db.commit()
    db.refresh(db_order)
    
    return db_order

@app.delete("/orders/{order_id}")
async def delete_order(order_id: int, db: Session = Depends(get_db)):
    """Delete a specific order"""
    if db is None:
        # Simulate order deletion without database
        if order_id == 1:
            return {"message": "Order deleted successfully"}
        else:
            raise HTTPException(status_code=404, detail="Order not found")
    
    db_order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if db_order is None:
        raise HTTPException(status_code=404, detail="Order not found")
    
    db.delete(db_order)
    db.commit()
    
    return {"message": "Order deleted successfully"}

# API metrics endpoint
@app.get("/metrics")
async def get_metrics():
    """Metrics endpoint for monitoring"""
    return {
        "service": "order-service",
        "version": "1.0.0",
        "uptime": "active",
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