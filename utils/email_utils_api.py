import os
import secrets
from datetime import datetime, timedelta

# Gerçek bir e-posta göndermek yerine simüle ediyoruz
reset_tokens = {}

def send_password_reset_link(email: str, token: str):
    # E-posta gönderimi burada simüle edildi
    reset_link = f"/reset-password?token={token}&email={email}"
    print(f"Password reset link for {email}: {reset_link}")
    return True

def was_recently_sent(email: str, type_name: str) -> bool:
    # Son 15 dakikada bir e-posta gönderilmiş mi kontrol et
    if email in reset_tokens:
        if datetime.utcnow() - reset_tokens[email]["created_at"] < timedelta(minutes=15):
            return True
    return False

def store_reset_token(email: str) -> str:
    # 32 byte rastgele token oluştur
    token = secrets.token_hex(32)
    reset_tokens[email] = {
        "token": token,
        "created_at": datetime.utcnow()
    }
    return token

def verify_reset_token(email: str, token: str) -> bool:
    if email not in reset_tokens:
        return False
    
    token_data = reset_tokens[email]
    if token_data["token"] != token:
        return False
    
    # Token 1 saat içinde mi?
    if datetime.utcnow() - token_data["created_at"] > timedelta(hours=1):
        return False
    
    # Kullanımdan sonra tokeni sil
    del reset_tokens[email]
    return True
def send_email(to_email, subject, body, html_content=None):
    """
    Email gönderme fonksiyonu. Test amaçlı basit bir implementasyon.
    Gerçek uygulama için SMTP konfigürasyonu gerekir.
    """
    print(f"Email gönderiliyor: {to_email}")
    print(f"Konu: {subject}")
    print(f"İçerik: {body[:50]}...")
    # Gerçek implementasyon burada olacak
    return True
