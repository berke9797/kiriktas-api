import os

os.makedirs("security", exist_ok=True)
os.makedirs("routes", exist_ok=True)

files = {
    "security/jwt_utils.py": """
from datetime import datetime, timedelta
from jose import jwt
from fastapi import HTTPException

SECRET_KEY = "access-secret"
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 15

def create_access_token(data: dict, expires_delta: timedelta = None):
    to_encode = data.copy()
    expire = datetime.utcnow() + (expires_delta or timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES))
    to_encode.update({"exp": expire})
    return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)

def decode_token(token: str):
    try:
        return jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
    except Exception:
        raise HTTPException(status_code=401, detail="Geçersiz token")
""",

    "security/token_blacklist.py": """
token_blacklist = set()

def blacklist_token(token: str):
    token_blacklist.add(token)

def is_token_blacklisted(token: str) -> bool:
    return token in token_blacklist
""",

    "security/token_guard.py": """
from fastapi import HTTPException, Depends
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from security.token_blacklist import is_token_blacklisted

security = HTTPBearer()

def require_token_not_blacklisted(token: HTTPAuthorizationCredentials = Depends(security)) -> str:
    if not token or not token.credentials:
        raise HTTPException(status_code=401, detail="Eksik veya geçersiz token")
    if is_token_blacklisted(token.credentials):
        raise HTTPException(status_code=401, detail="Token kara listede")
    return token.credentials
""",

    "dependencies.py": """
from fastapi import Depends, HTTPException
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy.orm import Session
from database import get_db
from models.user import User
from security.jwt_utils import decode_token

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/login")

def get_current_user(token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)):
    try:
        payload = decode_token(token)
        user_id = int(payload.get("sub"))
    except Exception:
        raise HTTPException(status_code=401, detail="Geçersiz token")

    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı")

    return user
""",

    "routes/dev_bypass.py": """
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database import get_db
from models.user import User
from security.jwt_utils import create_access_token

router = APIRouter()

@router.get("/dev/bypass-auth")
def bypass_auth(email: str, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.email == email).first()
    if not user:
        raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı")

    token = create_access_token({"sub": user.id})
    return {"access_token": token}
""",

    "routes/admin_routes.py": """
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database import get_db
from models.user import User
from dependencies import get_current_user
from security.access_control import require_admin
from security.token_guard import require_token_not_blacklisted

router = APIRouter()

@router.get("/users", dependencies=[Depends(require_token_not_blacklisted), Depends(require_admin)])
def list_users(db: Session = Depends(get_db)):
    users = db.query(User).all()
    return [{"id": u.id, "email": u.email, "role": u.role} for u in users]
"""
}

for path, content in files.items():
    with open(path, "w") as f:
        f.write(content.strip() + "\n")

print("✅ Tüm auth & security dosyaları başarıyla oluşturuldu.")
