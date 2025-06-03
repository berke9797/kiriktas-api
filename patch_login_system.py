# 📦 patch_login_system.py
from pathlib import Path

# 1. schemas.py -> LoginModel ekle
schemas_path = Path("schemas.py")
schemas_code = '\n\nclass LoginModel(BaseModel):\n    username: str\n    password: str\n'
if "LoginModel" not in schemas_path.read_text():
    with schemas_path.open("a") as f:
        f.write(schemas_code)

# 2. auth_utils.py -> login_user fonksiyonu ekle
auth_utils_path = Path("utils/auth_utils.py")
if "def login_user(" not in auth_utils_path.read_text():
    login_user_code = """
from models.user import User
from passlib.hash import bcrypt
from fastapi import HTTPException
from jose import jwt
from datetime import datetime, timedelta
import os
from sqlalchemy.orm import Session

SECRET_KEY = os.getenv("SECRET_KEY", "access-secret")
ALGORITHM = "HS256"

def login_user(username: str, password: str, db: Session):
    user = db.query(User).filter(User.username == username).first()
    if not user:
        raise HTTPException(status_code=401, detail="Kullanıcı bulunamadı")

    if not bcrypt.verify(password, user.hashed_password):
        raise HTTPException(status_code=401, detail="Şifre hatalı")

    access_token = jwt.encode({
        "sub": user.username,
        "role": user.role,
        "exp": datetime.utcnow() + timedelta(minutes=15)
    }, SECRET_KEY, algorithm=ALGORITHM)

    refresh_token = jwt.encode({
        "sub": user.username,
        "exp": datetime.utcnow() + timedelta(days=7)
    }, SECRET_KEY, algorithm=ALGORITHM)

    return {
        "access_token": access_token,
        "refresh_token": refresh_token
    }
"""
    with auth_utils_path.open("a") as f:
        f.write(login_user_code)

# 3. main.py -> login endpointi ekle
main_path = Path("main.py")
main_code = main_path.read_text()
if "@app.post(\"/login\")" not in main_code:
    insert = """
from schemas import LoginModel
from utils.auth_utils import login_user
from database import get_db
from sqlalchemy.orm import Session
from fastapi import Depends

@app.post("/login")
def login(req: LoginModel, db: Session = Depends(get_db)):
    return login_user(req.username, req.password, db)
"""
    with main_path.open("a") as f:
        f.write(insert)

print("✅ Tüm giriş sistemi başarıyla eklendi!")
