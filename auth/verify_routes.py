# 📂 auth/verify_routes.py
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

class EmailVerificationRequest(BaseModel):
    email: EmailStr

# 📬 Doğrulama maili gönderme

def send_verification_email(email: str, token: str):
    verify_link = f"http://localhost:8000/verify-email?token={token}"
    print("Verify link:", verify_link)

    body = f"E-posta adresinizi doğrulamak için bağlantıya tıklayın: {verify_link}"
    msg = MIMEText(body)
    msg["Subject"] = "Kiriktas API - E-Posta Doğrulama"
    msg["From"] = f"{MAIL_FROM_NAME} <{MAIL_FROM}>"
    msg["To"] = email

    try:
        server = smtplib.SMTP()
        server.connect(MAIL_SERVER, MAIL_PORT)
        server.ehlo()
        server.starttls()
        server.ehlo()
        server.login(MAIL_USERNAME, MAIL_PASSWORD)
        server.sendmail(MAIL_FROM, [email], msg.as_string())
        server.quit()
    except Exception as e:
        print("Mail gönderilemedi:", str(e))

# ✅ Kullanıcıya doğrulama maili gönder
@router.post("/send-verification")
def send_verification(request: EmailVerificationRequest, db: Session = Depends(get_db), bg_tasks: BackgroundTasks = None):
    user = db.query(User).filter(User.username == request.email).first()
    if not user:
        raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı")

    payload = {
        "sub": request.email,
        "exp": datetime.utcnow() + timedelta(minutes=15)
    }
    token = jwt.encode(payload, SECRET_KEY, algorithm=ALGORITHM)
    bg_tasks.add_task(send_verification_email, request.email, token)
    return {"message": "Doğrulama bağlantısı gönderildi."}

# ✅ Token üzerinden kullanıcıyı doğrula
@router.get("/verify-email")
def verify_email(token: str, db: Session = Depends(get_db)):
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        email = payload.get("sub")
        user = db.query(User).filter(User.username == email).first()
        if not user:
            raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı")

        user.is_verified = True
        db.commit()
        return {"message": "E-posta doğrulandı."}

    except JWTError:
        raise HTTPException(status_code=400, detail="Geçersiz veya süresi dolmuş token.")

