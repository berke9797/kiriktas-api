import pyotp
import time

def generate_otp(secret: str) -> str:
    totp = pyotp.TOTP(secret)
    return totp.now()

def verify_otp(secret: str, code: str) -> bool:
    totp = pyotp.TOTP(secret)
    return totp.verify(code, valid_window=1)
