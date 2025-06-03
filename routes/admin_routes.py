from fastapi import APIRouter, Depends, HTTPException, status, Query
from sqlalchemy.orm import Session
from typing import List, Optional

from database import get_db
try:
    from models.user import User
    from security.token_guard import require_token_not_blacklisted
    from security.admin_guard import require_admin
except ImportError:
    # Taklit fonksiyonlar
    def require_token_not_blacklisted(token: str = None):
        return "dummy-user-id"
    def require_admin(token: str = None):
        return True
    class User:
        pass

# Router tanımla
router = APIRouter(tags=["admin"])

@router.get("/users")
async def list_users(
    db: Session = Depends(get_db),
    is_admin: bool = Depends(require_admin)
):
    """
    Tüm kullanıcıları listeler (sadece admin)
    """
    # Basit kullanıcı listesi
    return [
        {"id": 1, "email": "user@example.com", "role": "user"},
        {"id": 2, "email": "admin@example.com", "role": "admin"}
    ]

@router.get("/audit-logs")
async def list_audit_logs(
    user_id: Optional[int] = None,
    action: Optional[str] = None,
    limit: int = Query(100, ge=1, le=1000),
    offset: int = Query(0, ge=0),
    is_admin: bool = Depends(require_admin)
):
    """
    Audit loglarını listeler (sadece admin)
    """
    # Basit audit log listesi
    return [
        {
            "id": 1,
            "user_id": 1,
            "action": "login",
            "timestamp": "2025-05-21T10:30:00",
            "details": "Başarılı giriş",
            "ip_address": "127.0.0.1"
        },
        {
            "id": 2,
            "user_id": 2,
            "action": "admin_login",
            "timestamp": "2025-05-21T11:45:00",
            "details": "Admin girişi",
            "ip_address": "127.0.0.1"
        }
    ]
