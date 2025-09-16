"""
User Service - Microservice for user management operations
Handles CRUD operations for users with in-memory storage for demo
"""
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, EmailStr
from datetime import datetime
from typing import List, Optional
import threading

# In-memory storage for demo (replace with database in production)
users_store = {}
next_user_id = 1
store_lock = threading.Lock()  # Thread safety for concurrent access

# Pydantic Models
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

# FastAPI app
app = FastAPI(
    title="User Service",
    description="Microservice for user management operations",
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

# Health check endpoint
@app.get("/health")
async def health_check():
    """Health check endpoint"""
    return {
        "status": "healthy",
        "service": "user-service",
        "timestamp": datetime.utcnow().isoformat()
    }

# User endpoints
@app.post("/users", response_model=User, status_code=201)
async def create_user(user: UserCreate):
    """Create a new user"""
    global next_user_id
    
    # Check if user already exists
    for existing_user in users_store.values():
        if existing_user["email"] == user.email or existing_user["username"] == user.username:
            raise HTTPException(
                status_code=400, 
                detail="User with this email or username already exists"
            )
    
    # Create new user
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
    """Get all users with pagination"""
    all_users = list(users_store.values())
    return all_users[skip:skip + limit]

@app.get("/users/{user_id}", response_model=User)
async def get_user(user_id: int):
    """Get a specific user by ID"""
    if user_id not in users_store:
        raise HTTPException(status_code=404, detail="User not found")
    
    return users_store[user_id]

@app.put("/users/{user_id}", response_model=User)
async def update_user(user_id: int, user_update: UserUpdate):
    """Update a specific user"""
    if user_id not in users_store:
        raise HTTPException(status_code=404, detail="User not found")
    
    user = users_store[user_id]
    
    # Update fields
    update_data = user_update.dict(exclude_unset=True)
    for field, value in update_data.items():
        user[field] = value
    
    user["updated_at"] = datetime.utcnow()
    
    return user

@app.delete("/users/{user_id}")
async def delete_user(user_id: int):
    """Delete a specific user"""
    if user_id not in users_store:
        raise HTTPException(status_code=404, detail="User not found")
    
    del users_store[user_id]
    
    return {"message": "User deleted successfully"}

# API metrics endpoint
@app.get("/metrics")
async def get_metrics():
    """Metrics endpoint for monitoring"""
    return {
        "service": "user-service",
        "version": "1.0.0",
        "uptime": "active",
        "total_users": len(users_store),
        "endpoints": [
            "/health",
            "/users",
            "/users/{user_id}",
            "/metrics"
        ]
    }

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "app:app",
        host="0.0.0.0",
        port=8001,
        reload=True,
        log_level="info"
    )