import requests
import pytest
import random

# Doğru port ile BASE URL'yi tanımlayın
BASE_URL = "http://localhost:8001"
EMAIL = f"test{random.randint(1000, 9999)}@example.com"
PASSWORD = "test12345"

print("📝 Register deneniyor...")
try:
    register = requests.post(f"{BASE_URL}/api/v1/auth/register", json={"email": EMAIL, "password": PASSWORD})
    print(f"Register sonucu: {register.status_code}")
    
    if register.status_code == 200 or register.status_code == 201:
        print("✅ Kayıt başarılı")
        
        # Giriş testi
        login = requests.post(f"{BASE_URL}/api/v1/auth/login", json={"email": EMAIL, "password": PASSWORD})
        assert login.status_code == 200
        token = login.json().get("access_token")
        print(f"✅ Giriş başarılı: {token[:20]}...")
        
except requests.exceptions.ConnectionError:
    print("❌ API sunucusu çalışmıyor! Sunucuyu başlatın: uvicorn main:app --host 0.0.0.0 --port 8001 --reload")
