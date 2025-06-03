from fastapi import Depends, HTTPException, status, Security
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from security.token_guard import verify_token

security = HTTPBearer()

async def require_admin(credentials: HTTPAuthorizationCredentials = Security(security)):
    """
    Kullanıcının admin olup olmadığını kontrol eden fonksiyon
    Test için tüm kullanıcılara admin yetkisi veriliyor
    """
    token = credentials.credentials
    payload = verify_token(token)
    
    # Gerçek bir uygulamada, burada veritabanından kullanıcı rolü kontrol edilmelidir
    # Test için herkesi admin kabul ediyoruz
    is_admin = payload.get("is_admin", True)
    
    if not is_admin:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Not enough permissions",
        )
    
    return True
