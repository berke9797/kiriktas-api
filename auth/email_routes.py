
from fastapi import APIRouter, HTTPException
from utils.email_service import send_verification_email, send_password_reset_email

router = APIRouter()

@router.post("/send-verification")
def send_verification(email: str):
    try:
        send_verification_email(email, token="dummy-verification-token")
        return {"message": "Doğrulama maili gönderildi."}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.post("/send-reset")
def send_reset(email: str):
    try:
        send_password_reset_email(email, token="dummy-reset-token")
        return {"message": "Şifre sıfırlama maili gönderildi."}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

