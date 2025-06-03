#!/bin/bash

echo "🔧 auth_routes.py yeniden yazılıyor..."

cat <<EOF > auth/auth_routes.py
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database import get_db
from models import User
from pydantic import BaseModel
from passlib.hash import bcrypt
from security.jwt_utils import create_token
from security.jwt_utils import decode_token
from security.token_blacklist import blacklist_token
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials

router = APIRouter()
security = HTTPBearer()

class RegisterRequest(BaseModel):
    email: str
    password: str

class LoginRequest(BaseModel):
    email: str
    password: str

class RefreshRequest(BaseModel):
    refresh_token: str

@router.post("/register")
def register(request: RegisterRequest, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.email == request.email).first()
    if user:
        raise HTTPException(status_code=400, detail="Email already registered")

    hashed_password = bcrypt.hash(request.password)
    new_user = User(
        email=request.email,
        username=request.email.split("@")[0],
        hashed_password=hashed_password,
        role="admin"
    )
    db.add(new_user)
    db.commit()
    return {"message": "User registered successfully"}

@router.post("/login")
def login(request: LoginRequest, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.email == request.email).first()
    if not user or not bcrypt.verify(request.password, user.hashed_password):
        raise HTTPException(status_code=401, detail="Invalid email or password")

    access_token = create_token({"sub": str(user.id), "role": user.role})
    refresh_token = create_token({"sub": str(user.id), "type": "refresh"})
    return {
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "bearer"
    }

@router.post("/refresh")
def refresh(request: RefreshRequest):
    try:
        payload = decode_token(request.refresh_token)
        if payload.get("type") != "refresh":
            raise HTTPException(status_code=401, detail="Not a refresh token")
        new_access = create_token({
            "sub": payload["sub"],
            "role": payload.get("role", "user")
        })
        return {"access_token": new_access}
    except:
        raise HTTPException(status_code=401, detail="Invalid refresh token")

@router.post("/logout")
def logout(token: HTTPAuthorizationCredentials = Depends(security)):
    blacklist_token(token.credentials)
    return {"message": "Logged out"}
EOF

echo "✅ auth_routes.py başarıyla güncellendi."
