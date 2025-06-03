from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database import get_db
from models.user import User
from schemas import RegisterRequest, LoginModel, TokenInput
from utils.auth_utils import register_user, login_user
from security.refresh_token import verify_refresh_token
from security.token_blacklist import blacklist_token
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from datetime import datetime, timedelta
from jose import jwt
import os

router = APIRouter()
security = HTTPBearer()
SECRET_KEY = os.getenv("SECRET_KEY", "super-secret-key-for-development-only")

@router.post("/register")
def register(request: RegisterRequest, db: Session = Depends(get_db)):
    return register_user(request.email, request.password, db)

@router.post("/login")
def login(request: LoginModel, db: Session = Depends(get_db)):
    return login_user(request.username, request.password, db)

@router.post("/refresh")
def refresh(request: TokenInput):
    payload = verify_refresh_token(request.token)
    if not payload:
        raise HTTPException(status_code=401, detail="Geçersiz refresh token")
    new_token = jwt.encode({
        "sub": payload["sub"],
        "exp": datetime.utcnow() + timedelta(minutes=15)
    }, SECRET_KEY, algorithm="HS256")
    return {"access_token": new_token}

@router.post("/logout")
def logout(token: HTTPAuthorizationCredentials = Depends(security)):
    blacklist_token(token.credentials)
    return {"message": "Çıkış yapıldı"}
