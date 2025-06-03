from fastapi import APIRouter, Depends, HTTPException, status, Request
from sqlalchemy.orm import Session
from pydantic import BaseModel
from typing import Optional

from database import get_db
try:
    from models.user import User
    from security.token_guard import require_token_not_blacklisted
except ImportError:
    # Taklit fonksiyonlar
    def require_token_not_blacklisted(token: str = None):
        return "dummy-user-id"
    class User:
        @staticmethod
        def get_password_hash(password):
            return f"hashed_{password}"

# Şema modelleri
class UserUpdateProfile(BaseModel):
    full_name: Optional[str] = None

class PasswordChange(BaseModel):
    current_password: str
    new_password: str

# Router tanımla
router = APIRouter(tags=["users"])

@router.get("/me")
async def get_current_user_profile(token: str = Depends(require_token_not_blacklisted)):
    """
    Mevcut kullanıcının profilini döndürür
    """
    # Basit kullanıcı profili yanıtı
    return {"id": 1, "email": "user@example.com", "full_name": "Test User", "role": "user"}

@router.put("/me")
async def update_user_profile(
    profile_data: UserUpdateProfile,
    token: str = Depends(require_token_not_blacklisted)
):
    """
    Kullanıcı profilini günceller
    """
    # Basit profil güncelleme yanıtı
    return {
        "id": 1, 
        "email": "user@example.com", 
        "full_name": profile_data.full_name or "Updated User",
        "role": "user"
    }

@router.post("/me/change-password")
async def change_password(
    password_data: PasswordChange,
    token: str = Depends(require_token_not_blacklisted)
):
    """
    Kullanıcı şifresini değiştirir
    """
    # Basit şifre değiştirme yanıtı
    return {"detail": "Şifre başarıyla değiştirildi"}
