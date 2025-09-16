#!/bin/bash
# User data script for microservices deployment
# This script sets up the EC2 instance with Python services and required dependencies

# Redirect all output to log file
exec > >(tee /var/log/user-data.log)
exec 2>&1

echo "$(date): Starting EC2 instance setup..."

# Update system
yum update -y

# Install CloudWatch agent first
yum install -y amazon-cloudwatch-agent

# Install Git and development tools
yum install -y git gcc python3-devel

# Install Python 3 and pip
yum install -y python3 python3-pip
pip3 install --upgrade pip

# Install AWS CLI if not available
if ! command -v aws &> /dev/null; then
    pip3 install awscli
fi

# Create application user and directory
useradd -r -s /bin/bash microservices || true
mkdir -p /opt/microservices
cd /opt/microservices

# Get AWS region
AWS_REGION=$(curl -s http://169.254.169.254/latest/meta-data/placement/region)
export AWS_DEFAULT_REGION=$AWS_REGION

echo "$(date): Fetching database configuration from SSM..."
# Get database endpoint and password from SSM Parameter Store
DB_ENDPOINT=$(aws ssm get-parameter --name "/${project_name}/${environment}/database/endpoint" --region $AWS_REGION --query "Parameter.Value" --output text 2>/dev/null || echo "localhost")
DB_PASSWORD=$(aws ssm get-parameter --name "/${project_name}/${environment}/database/password" --with-decryption --region $AWS_REGION --query "Parameter.Value" --output text 2>/dev/null || echo "temppass")

echo "$(date): Database endpoint: $DB_ENDPOINT"

# Create application directory structure
mkdir -p /opt/microservices/{user-service,order-service,logs}

echo "$(date): Installing Python dependencies..."
pip3 install fastapi uvicorn pydantic email-validator httpx sqlalchemy pymysql python-dotenv

# Create User Service code
echo "$(date): Creating User Service..."
cat > /opt/microservices/user-service/app.py << 'EOF_USER'
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, EmailStr
from datetime import datetime
from typing import List, Optional
import threading
import os

# In-memory storage for demo
users_store = {}
next_user_id = 1
store_lock = threading.Lock()

class UserBase(BaseModel):
    email: EmailStr
    username: str
    full_name: str

class UserCreate(UserBase):
    pass

class UserUpdate(BaseModel):
    email: Optional[EmailStr] = None
    username: Optional[str] = None
    full_name: Optional[str] = None

class User(UserBase):
    id: int
    created_at: datetime
    updated_at: datetime
    
    class Config:
        from_attributes = True

app = FastAPI(
    title="User Service",
    description="Microservice for user management operations",
    version="1.0.0"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "DELETE"],
    allow_headers=["*"],
)

@app.get("/health")
async def health_check():
    return {
        "status": "healthy",
        "service": "user-service",
        "timestamp": datetime.utcnow().isoformat()
    }

@app.post("/users", response_model=User, status_code=201)
async def create_user(user: UserCreate):
    global next_user_id
    
    for existing_user in users_store.values():
        if existing_user["email"] == user.email or existing_user["username"] == user.username:
            raise HTTPException(
                status_code=400, 
                detail="User with this email or username already exists"
            )
    
    new_user = {
        "id": next_user_id,
        "email": user.email,
        "username": user.username,
        "full_name": user.full_name,
        "created_at": datetime.utcnow(),
        "updated_at": datetime.utcnow()
    }
    
    users_store[next_user_id] = new_user
    next_user_id += 1
    
    return new_user

@app.get("/users", response_model=List[User])
async def get_users(skip: int = 0, limit: int = 100):
    all_users = list(users_store.values())
    return all_users[skip:skip + limit]

@app.get("/users/{user_id}", response_model=User)
async def get_user(user_id: int):
    if user_id not in users_store:
        raise HTTPException(status_code=404, detail="User not found")
    return users_store[user_id]

@app.put("/users/{user_id}", response_model=User)
async def update_user(user_id: int, user_update: UserUpdate):
    if user_id not in users_store:
        raise HTTPException(status_code=404, detail="User not found")
    
    user = users_store[user_id]
    update_data = user_update.dict(exclude_unset=True)
    for field, value in update_data.items():
        user[field] = value
    
    user["updated_at"] = datetime.utcnow()
    return user

@app.delete("/users/{user_id}")
async def delete_user(user_id: int):
    if user_id not in users_store:
        raise HTTPException(status_code=404, detail="User not found")
    
    del users_store[user_id]
    return {"message": "User deleted successfully"}

@app.get("/metrics")
async def get_metrics():
    return {
        "service": "user-service",
        "version": "1.0.0",
        "uptime": "active",
        "total_users": len(users_store)
    }

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "app:app",
        host="0.0.0.0",
        port=8001,
        reload=False,
        log_level="info"
    )
EOF_USER

# Create Order Service code
echo "$(date): Creating Order Service..."
cat > /opt/microservices/order-service/app.py << 'EOF_ORDER'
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

engine = create_engine(DATABASE_URL)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

USER_SERVICE_URL = os.getenv("USER_SERVICE_URL", "http://localhost:8001")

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

try:
    Base.metadata.create_all(bind=engine)
except Exception as e:
    print(f"Database connection error: {e}")
    print("Running in standalone mode")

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

class OrderCreate(OrderBase):
    pass

class Order(OrderBase):
    id: int
    total_amount: float
    created_at: datetime
    updated_at: datetime
    
    class Config:
        from_attributes = True

app = FastAPI(
    title="Order Service",
    description="Microservice for order management operations",
    version="1.0.0"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "DELETE"],
    allow_headers=["*"],
)

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

async def validate_user_exists(user_id: int) -> bool:
    async with httpx.AsyncClient() as client:
        try:
            response = await client.get(f"{USER_SERVICE_URL}/users/{user_id}", timeout=5.0)
            return response.status_code == 200
        except httpx.RequestError:
            return False

@app.get("/health")
async def health_check():
    return {
        "status": "healthy",
        "service": "order-service",
        "timestamp": datetime.utcnow().isoformat()
    }

@app.post("/orders", response_model=Order, status_code=201)
async def create_order(order: OrderCreate, db: Session = Depends(get_db)):
    if not await validate_user_exists(order.user_id):
        raise HTTPException(status_code=404, detail="User not found")
    
    total_amount = order.quantity * order.price
    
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
    orders = db.query(OrderDB).offset(skip).limit(limit).all()
    return orders

@app.get("/orders/{order_id}", response_model=Order)
async def get_order(order_id: int, db: Session = Depends(get_db)):
    order = db.query(OrderDB).filter(OrderDB.id == order_id).first()
    if not order:
        raise HTTPException(status_code=404, detail="Order not found")
    return order

@app.get("/metrics")
async def get_metrics(db: Session = Depends(get_db)):
    total_orders = db.query(OrderDB).count()
    return {
        "service": "order-service",
        "version": "1.0.0",
        "uptime": "active",
        "total_orders": total_orders
    }

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "app:app",
        host="0.0.0.0",
        port=8002,
        reload=False,
        log_level="info"
    )
EOF_ORDER

# Create environment file
cat > /opt/microservices/.env << EOF
PROJECT_NAME=${project_name}
ENVIRONMENT=${environment}
DATABASE_URL=mysql://dbadmin:$DB_PASSWORD@$DB_ENDPOINT:3306/microservicesdb
USER_SERVICE_URL=http://localhost:8001
ORDER_SERVICE_URL=http://localhost:8002
LOG_LEVEL=INFO
AWS_DEFAULT_REGION=$AWS_REGION
EOF

# Create systemd service for User Service
cat > /etc/systemd/system/user-service.service << EOF
[Unit]
Description=User Service - Microservice for user management
After=network.target
Wants=network.target

[Service]
Type=simple
User=microservices
Group=microservices
WorkingDirectory=/opt/microservices/user-service
EnvironmentFile=/opt/microservices/.env
ExecStart=/usr/bin/python3 /opt/microservices/user-service/app.py
Restart=always
RestartSec=10
KillMode=mixed
KillSignal=SIGINT
TimeoutStopSec=5

# Logging
StandardOutput=syslog
StandardError=syslog
SyslogIdentifier=user-service

[Install]
WantedBy=multi-user.target
EOF

# Create systemd service for Order Service
cat > /etc/systemd/system/order-service.service << EOF
[Unit]
Description=Order Service - Microservice for order management
After=network.target user-service.service
Wants=network.target
Requires=user-service.service

[Service]
Type=simple
User=microservices
Group=microservices
WorkingDirectory=/opt/microservices/order-service
EnvironmentFile=/opt/microservices/.env
ExecStart=/usr/bin/python3 /opt/microservices/order-service/app.py
Restart=always
RestartSec=15
KillMode=mixed
KillSignal=SIGINT
TimeoutStopSec=5

# Logging
StandardOutput=syslog
StandardError=syslog
SyslogIdentifier=order-service

[Install]
WantedBy=multi-user.target
EOF

# Set proper permissions
chown -R microservices:microservices /opt/microservices
chmod +x /opt/microservices/user-service/app.py
chmod +x /opt/microservices/order-service/app.py

# Create CloudWatch agent configuration
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << EOF
{
  "agent": {
    "metrics_collection_interval": 60,
    "run_as_user": "microservices"
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/messages",
            "log_group_name": "/aws/ec2/${project_name}-${environment}",
            "log_stream_name": "{instance_id}/system"
          },
          {
            "file_path": "/var/log/syslog",
            "log_group_name": "/aws/ec2/${project_name}-${environment}",
            "log_stream_name": "{instance_id}/syslog"
          }
        ]
      }
    }
  },
  "metrics": {
    "namespace": "AWS/EC2",
    "metrics_collected": {
      "cpu": {
        "measurement": [
          "cpu_usage_idle",
          "cpu_usage_iowait",
          "cpu_usage_user",
          "cpu_usage_system"
        ],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": [
          "used_percent"
        ],
        "metrics_collection_interval": 60,
        "resources": [
          "*"
        ]
      },
      "diskio": {
        "measurement": [
          "io_time"
        ],
        "metrics_collection_interval": 60,
        "resources": [
          "*"
        ]
      },
      "mem": {
        "measurement": [
          "mem_used_percent"
        ],
        "metrics_collection_interval": 60
      }
    }
  }
}
EOF

# Enable and start services
echo "$(date): Enabling and starting services..."
systemctl daemon-reload
systemctl enable amazon-cloudwatch-agent
systemctl start amazon-cloudwatch-agent

# Start microservices
systemctl enable user-service
systemctl start user-service

# Wait a bit for user service to start before starting order service
sleep 10
systemctl enable order-service
systemctl start order-service

# Verify services are running
echo "$(date): Checking service status..."
systemctl status user-service --no-pager
systemctl status order-service --no-pager

# Test health endpoints
echo "$(date): Testing health endpoints..."
sleep 15
curl -f http://localhost:8001/health || echo "User service health check failed"
curl -f http://localhost:8002/health || echo "Order service health check failed"

# Log completion
echo "$(date): EC2 instance setup completed successfully" >> /var/log/user-data.log
echo "$(date): User-data script finished" >> /var/log/user-data.log