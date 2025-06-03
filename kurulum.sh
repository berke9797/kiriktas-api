#!/bin/bash

# 📦 Otomatik Kurulum: JWT + Mail + Şifre Sıfırlama

echo "🚀 Klasörler oluşturuluyor..."
mkdir -p kiriktas-api/{utils,db,templates,frontend}
cd kiriktas-api

# 📄 .env dosyası
cat <<EOF > .env
MAILERSEND_API_KEY=BURAYA_API_KEY_YAZ
FROM_EMAIL=no-reply@kiriktasapi.com
JWT_SECRET_KEY=kiriktas-jwt-secret-123
EOF

# 📄 requirements.txt
cat <<EOF > requirements.txt
fastapi
uvicorn
python-dotenv
requests
jinja2
slowapi
pyjwt
passlib[bcrypt]
EOF

# 📄 main.py
cat <<EOF > main.py
from fastapi import FastAPI, Request, HTTPException, Depends, Form
from fastapi.responses import HTMLResponse
from fastapi.templating import Jinja2Templates
from pydantic import BaseModel, EmailStr
from utils.email_utils_api import *
from utils.auth import *
from utils.rate_limiter import limiter
from utils.admin_logs import get_logs
from slowapi.middleware import SlowAPIMiddleware
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
import jwt
import os

app = FastAPI()
app.state.limiter = limiter
app.add_middleware(SlowAPIMiddleware)
templates = Jinja2Templates(directory="frontend")
JWT_SECRET = os.getenv("JWT_SECRET_KEY")
security = HTTPBearer()

class RegisterRequest(BaseModel):
    email: EmailStr
    password: str

class LoginRequest(BaseModel):
    email: EmailStr
    password: str

class EmailOnly(BaseModel):
    email: EmailStr

class TokenInput(BaseModel):
    email: EmailStr
    token: str

@app.post("/register")
def register(req: RegisterRequest):
    return register_user(req.email, req.password)

@app.post("/login")
def login(req: LoginRequest):
    return login_user(req.email, req.password)

@app.post("/send-reset")
def send_reset(req: EmailOnly):
    if was_recently_sent(req.email, "token"):
        raise HTTPException(429, "Yakın zamanda gönderildi.")
    token = store_reset_token(req.email)
    send_password_reset_link(req.email, token)
    return {"message": "Sıfırlama bağlantısı gönderildi."}

@app.get("/reset-password", response_class=HTMLResponse)
def reset_form(request: Request, token: str = "", email: str = ""):
    return templates.TemplateResponse("reset_form.html", {"request": request, "token": token, "email": email})

@app.post("/reset-password")
def reset_post(email: str = Form(...), token: str = Form(...), password: str = Form(...)):
    if not verify_reset_token(email, token):
        raise HTTPException(400, "Token geçersiz veya süresi dolmuş.")
    update_user_password(email, password)
    return {"message": "Şifre başarıyla güncellendi."}

@app.get("/", response_class=HTMLResponse)
def home(request: Request):
    return templates.TemplateResponse("index.html", {"request": request})
EOF

# 📄 utils/auth.py
cat <<EOF > utils/auth.py
import sqlite3, os
from passlib.hash import bcrypt
import jwt
from datetime import datetime, timedelta
from dotenv import load_dotenv
load_dotenv()

JWT_SECRET = os.getenv("JWT_SECRET_KEY")

def get_conn():
    conn = sqlite3.connect("db/users.db")
    c = conn.cursor()
    c.execute("""
        CREATE TABLE IF NOT EXISTS users (
            email TEXT PRIMARY KEY,
            password TEXT
        )
    """)
    return conn, c

def register_user(email, password):
    conn, c = get_conn()
    c.execute("SELECT * FROM users WHERE email = ?", (email,))
    if c.fetchone():
        conn.close()
        raise Exception("Zaten kayıtlı.")
    hashed = bcrypt.hash(password)
    c.execute("INSERT INTO users VALUES (?, ?)", (email, hashed))
    conn.commit()
    conn.close()
    return {"message": "Kayıt başarılı."}

def login_user(email, password):
    conn, c = get_conn()
    c.execute("SELECT password FROM users WHERE email = ?", (email,))
    row = c.fetchone()
    conn.close()
    if not row or not bcrypt.verify(password, row[0]):
        raise Exception("Giriş başarısız.")
    token = jwt.encode({"email": email, "exp": datetime.utcnow() + timedelta(hours=2)}, JWT_SECRET, algorithm="HS256")
    return {"token": token}

def update_user_password(email, password):
    conn, c = get_conn()
    hashed = bcrypt.hash(password)
    c.execute("UPDATE users SET password = ? WHERE email = ?", (hashed, email))
    conn.commit()
    conn.close()
EOF

# 📄 utils/rate_limiter.py
cat <<EOF > utils/rate_limiter.py
from slowapi import Limiter
from slowapi.util import get_remote_address
limiter = Limiter(key_func=get_remote_address)
EOF

# 📄 templates/reset_form.html
cat <<EOF > templates/reset_form.html
<!DOCTYPE html>
<html>
<head><title>Şifre Sıfırla</title></head>
<body>
  <h2>Yeni Şifre Belirle</h2>
  <form method="post">
    <input type="hidden" name="email" value="{{ email }}">
    <input type="hidden" name="token" value="{{ token }}">
    <input type="password" name="password" placeholder="Yeni şifre">
    <button type="submit">Gönder</button>
  </form>
</body>
</html>
EOF

# 📄 frontend/index.html
cat <<EOF > frontend/index.html
<!DOCTYPE html>
<html>
<head><title>Kırıktaş Auth</title></head>
<body>
  <h2>Hoş geldin!</h2>
  <p>JWT login sistemi + şifre sıfırlama entegre edildi.</p>
</body>
</html>
EOF

# ✅ Email fonksiyonları (zaten tanımlı)
# Daha önceki utils/email_utils_api.py dosyan sistemde var varsayılıyor.

# 🔧 Kurulum ve başlatma
pip install -r requirements.txt
kill -9 $(lsof -t -i :8000)
nohup uvicorn main:app --host 0.0.0.0 --port 8000 --reload > log.txt 2>&1 &

echo "✅ Sistem ayağa kalktı. http://localhost:8000 adresinden test edebilirsin."
