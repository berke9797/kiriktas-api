# 📂 auth/reset_routes.py
from fastapi import APIRouter, BackgroundTasks, HTTPException, Depends
from pydantic import BaseModel, EmailStr
from jose import jwt, JWTError
from datetime import datetime, timedelta
import os
import smtplib
from email.mime.text import MIMEText
from database import get_db
from models.user import User
from sqlalchemy.orm import Session

SECRET_KEY = os.getenv("SECRET_KEY", "kiriktas-secret")
ALGORITHM = "HS256"

MAIL_USERNAME = os.getenv("MAIL_USERNAME")
MAIL_PASSWORD = os.getenv("MAIL_PASSWORD")
MAIL_SERVER = os.getenv("MAIL_SERVER")
MAIL_PORT = int(os.getenv("MAIL_PORT", 587))
MAIL_FROM = os.getenv("MAIL_FROM")
MAIL_FROM_NAME = os.getenv("MAIL_FROM_NAME", "Kiriktas API")

router = APIRouter()

class ForgotPasswordRequest(BaseModel):
    email: EmailStr

class ResetPasswordRequest(BaseModel):
    token: str
    new_password: str

# 📬 Mail gönderme

def send_reset_email(email: str, token: str):
    reset_link = f"http://localhost:8000/reset-password?token={token}"
    print("Reset link:", reset_link)  # terminalde göster

    body = f"Şifre sıfırlama bağlantınız: {reset_link}"
    msg = MIMEText(body)
    msg["Subject"] = "Kiriktas API - Şifre Sıfırlama"
    msg["From"] = f"{MAIL_FROM_NAME} <{MAIL_FROM}>"
    msg["To"] = email

    try:
        with smtplib.SMTP(MAIL_SERVER, MAIL_PORT) as server:
            server.starttls()
            server.login(MAIL_USERNAME, MAIL_PASSWORD)
            server.sendmail(MAIL_FROM, [email], msg.as_string())
    except Exception as e:
        print("Mail gönderilemedi:", str(e))

# 🧠 Token oluştur + mail gönder
@router.post("/forgot-password")
def forgot_password(request: ForgotPasswordRequest, bg_tasks: BackgroundTasks):
    payload = {
        "sub": request.email,
        "exp": datetime.utcnow() + timedelta(minutes=15)
    }
    token = jwt.encode(payload, SECRET_KEY, algorithm=ALGORITHM)
    bg_tasks.add_task(send_reset_email, request.email, token)
    return {"message": "Şifre sıfırlama bağlantısı gönderildi."}

# 🔑 Token'ı doğrula ve şifre güncelle
@router.post("/reset-password")
def reset_password(request: ResetPasswordRequest, db: Session = Depends(get_db)):
    try:
        payload = jwt.decode(request.token, SECRET_KEY, algorithms=[ALGORITHM])
        email = payload.get("sub")
        user = db.query(User).filter(User.username == email).first()
        if not user:
            raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı")
        user.hashed_password = request.new_password
        db.commit()
        return {"message": f"Şifre sıfırlandı: {email}"}
    except JWTError:
        raise HTTPException(status_code=400, detail="Geçersiz veya süresi dolmuş token.")
