import jwt
import os
from datetime import datetime, timedelta

# JWT ayarları - token_guard.py ile aynı anahtar kullanılmalı
SECRET_KEY = os.getenv("JWT_SECRET_KEY", "test-secret-key-for-development-only")
ALGORITHM = "HS256"

def verify_refresh_token(token: str):
    """
    Refresh token'ı doğrulayan fonksiyon
    """
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        return payload
    except jwt.PyJWTError:
        return None

def create_refresh_token(data: dict, expires_delta: timedelta = None):
    """
    Refresh token oluşturan fonksiyon
    """
    to_encode = data.copy()
    if expires_delta:
        expire = datetime.utcnow() + expires_delta
    else:
        expire = datetime.utcnow() + timedelta(days=7)  # Varsayılan 7 gün
    
    to_encode.update({"exp": expire})
    encoded_jwt = jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)
    return encoded_jwt
