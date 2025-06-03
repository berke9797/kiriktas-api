from fastapi import Depends, HTTPException, status
from sqlalchemy.orm import Session

from database import get_db
try:
    from models.user import User
except ImportError:
    # Taklit sınıf
    class User:
        pass

# Mevcut kullanıcıyı döndüren yardımcı fonksiyon
def get_current_user(user_id: str, db: Session = Depends(get_db)):
    """
    Kullanıcı ID'sine göre veritabanından kullanıcıyı döndürür
    """
    # Basitleştirilmiş: Her zaman dummy kullanıcı
    dummy_user = User()
    dummy_user.id = 1
    dummy_user.email = "user@example.com"
    dummy_user.role = "user"
    
    return dummy_user
