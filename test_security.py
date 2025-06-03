import requests
import pytest
import time

# Doğru port ile BASE URL'yi tanımlayın
BASE_URL = "http://localhost:8001"
USERNAME = "security_test_user"
PASSWORD = "securepass123"

print("🔐 1. Giriş ve Refresh Token Testi")
try:
    login = requests.post(f"{BASE_URL}/api/v1/auth/login", json={"username": USERNAME, "password": PASSWORD})
    if login.status_code != 200:
        print(f"❌ Giriş başarısız, durum kodu: {login.status_code}")
        print("🔧 Bu test için kullanıcı oluşturmanız gerekebilir")
    else:
        token = login.json().get("access_token")
        refresh = login.json().get("refresh_token")
        print(f"✅ Giriş başarılı, token: {token[:20]}...")
        
        # Refresh token testi
        refresh_resp = requests.post(f"{BASE_URL}/refresh", json={"token": refresh})
        assert refresh_resp.status_code == 200
        new_token = refresh_resp.json().get("access_token")
        print(f"✅ Token yenileme başarılı: {new_token[:20]}...")
        
except requests.exceptions.ConnectionError:
    print("❌ API sunucusu çalışmıyor! Sunucuyu başlatın: uvicorn main:app --host 0.0.0.0 --port 8001 --reload")
