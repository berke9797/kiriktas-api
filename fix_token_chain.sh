#!/bin/bash

echo "🚀 KırıktaşAPI Token Zinciri Onarımı Başlıyor..."

# 1. .env dosyasını oluştur veya güncelle
echo "✅ .env ayarlanıyor..."
cat <<EOF > .env
SECRET_KEY=kiriktas-super-secret-key
ALGORITHM=HS256
ACCESS_TOKEN_EXPIRE_MINUTES=15
EOF

# 2. jwt_utils.py yaz
echo "✅ jwt_utils.py yazılıyor..."
cat <<EOF > security/jwt_utils.py
from jose import jwt, JWTError
from datetime import datetime, timedelta
import os
from dotenv import load_dotenv

load_dotenv()

SECRET_KEY = os.getenv("SECRET_KEY", "kiriktas-super-secret-key")
ALGORITHM = os.getenv("ALGORITHM", "HS256")
ACCESS_TOKEN_EXPIRE_MINUTES = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", 15))

def create_token(data: dict):
    to_encode = data.copy()
    expire = datetime.utcnow() + timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    to_encode.update({"exp": expire})
    return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)

def decode_token(token: str):
    try:
        return jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
    except JWTError as e:
        print("❌ JWT decode hatası:", str(e))
        raise
EOF

# 3. token_guard.py yaz
echo "✅ token_guard.py yazılıyor..."
cat <<EOF > security/token_guard.py
from fastapi import Depends, HTTPException
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from security.jwt_utils import decode_token
from security.token_blacklist import is_token_blacklisted

security = HTTPBearer()

def require_token_not_blacklisted(token: HTTPAuthorizationCredentials = Depends(security)):
    token_str = token.credentials
    if is_token_blacklisted(token_str):
        raise HTTPException(status_code=401, detail="Kara listeye alınmış token")

    try:
        payload = decode_token(token_str)
        return payload
    except Exception as e:
        print("❌ Token geçersiz:", str(e))
        raise HTTPException(status_code=401, detail="Geçersiz token")
EOF

# 4. main.py dosyasına load_dotenv ekle
echo "✅ main.py düzenleniyor..."
if ! grep -q "from dotenv import load_dotenv" main.py; then
    sed -i '1ifrom dotenv import load_dotenv\nload_dotenv()\n' main.py
    echo "➕ load_dotenv eklendi"
else
    echo "ℹ️ main.py zaten load_dotenv içeriyor"
fi

echo "🎉 Tamamlandı! Artık token zincirin sağlam."
echo "💡 Şimdi sunucunu yeniden başlat: pkill -f uvicorn && nohup uvicorn main:app --host 0.0.0.0 --port 8000 &"
