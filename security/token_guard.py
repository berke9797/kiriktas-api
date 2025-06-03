from fastapi import Depends, HTTPException, status, Security
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
import jwt
from datetime import datetime
import os

security = HTTPBearer()

SECRET_KEY = os.getenv("JWT_SECRET_KEY", "test-secret-key-for-development-only")
ALGORITHM = "HS256"

def verify_token(token: str):
    """
    Token'ı doğrulayan fonksiyon
    """
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        if "sub" not in payload:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid authentication credentials",
                headers={"WWW-Authenticate": "Bearer"},
            )
        return payload
    except jwt.PyJWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid authentication credentials",
            headers={"WWW-Authenticate": "Bearer"},
        )

def token_is_blacklisted(token: str) -> bool:
    """
    Token'ın kara listede olup olmadığını kontrol eden fonksiyon
    """
    # Bu basitleştirilmiş implementasyonda hiçbir token kara listede değil
    return False

async def require_token_not_blacklisted(credentials: HTTPAuthorizationCredentials = Security(security)):
    """
    Token'ın geçerli ve kara listede olmadığını kontrol eden fonksiyon
    """
    token = credentials.credentials
    if token_is_blacklisted(token):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token has been blacklisted",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    payload = verify_token(token)
    return payload.get("sub")

async def get_current_user_id(credentials: HTTPAuthorizationCredentials = Security(security)):
    """
    Token'dan kullanıcı ID'sini çıkaran fonksiyon
    """
    token = credentials.credentials
    if token_is_blacklisted(token):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token has been blacklisted",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    payload = verify_token(token)
    return payload.get("sub")
