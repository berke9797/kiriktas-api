#!/bin/bash

echo "🛡️ KiriktasAPI Güvenlik Sistemi Kurulumu Başlatılıyor..."

# 📁 Klasörler
mkdir -p security backups

# 📦 Gereken Python paketlerini yükle
echo "📦 Gerekli pip paketleri yükleniyor..."
pip install python-jose pyotp cryptography > /dev/null

# 🧠 Mevcut dosyaların yedeğini al
echo "💾 Dosya yedekleri alınıyor..."
cp auth/auth_routes.py backups/auth_routes.py.bak
cp main.py backups/main.py.bak
cp config/config.py backups/config.py.bak 2>/dev/null || true

# 🔐 Modül 1: refresh_token.py
cat <<EOF > security/refresh_token.py
from datetime import datetime, timedelta
from jose import jwt
from typing import Optional
import os

REFRESH_SECRET_KEY = os.getenv("REFRESH_SECRET_KEY", "refresh-secret")
ALGORITHM = "HS256"
REFRESH_TOKEN_EXPIRE_MINUTES = 60 * 24 * 7

def create_refresh_token(data: dict, expires_delta: Optional[timedelta] = None):
    to_encode = data.copy()
    expire = datetime.utcnow() + (expires_delta or timedelta(minutes=REFRESH_TOKEN_EXPIRE_MINUTES))
    to_encode.update({"exp": expire})
    return jwt.encode(to_encode, REFRESH_SECRET_KEY, algorithm=ALGORITHM)

def verify_refresh_token(token: str):
    try:
        payload = jwt.decode(token, REFRESH_SECRET_KEY, algorithms=[ALGORITHM])
        return payload
    except jwt.ExpiredSignatureError:
        return None
    except jwt.JWTError:
        return None
EOF

# 🔐 Modül 2: token_blacklist.py
cat <<EOF > security/token_blacklist.py
from typing import Set
from fastapi import Request

token_blacklist: Set[str] = set()

def blacklist_token(token: str):
    token_blacklist.add(token)

def is_token_blacklisted(token: str):
    return token in token_blacklist
EOF

# 🔐 Modül 3: 2fa_utils.py
cat <<EOF > security/2fa_utils.py
import pyotp
import time

def generate_otp(secret: str) -> str:
    totp = pyotp.TOTP(secret)
    return totp.now()

def verify_otp(secret: str, code: str) -> bool:
    totp = pyotp.TOTP(secret)
    return totp.verify(code, valid_window=1)
EOF
# 🔐 Modül 4: access_control.py
cat <<EOF > security/access_control.py
from fastapi import HTTPException, Depends, status
from fastapi.security import OAuth2PasswordBearer
from jose import jwt
import os

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="token")
SECRET_KEY = os.getenv("SECRET_KEY", "access-secret")
ALGORITHM = "HS256"

def require_admin(token: str = Depends(oauth2_scheme)):
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        if payload.get("role") != "admin":
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Yetkisiz erişim")
    except:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Geçersiz token")
EOF

# 🔐 Modül 5: anomaly_logger.py
cat <<EOF > security/anomaly_logger.py
from datetime import datetime
import os

def log
EOF
