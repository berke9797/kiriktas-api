import requests
import time
import pytest

# Doğru port ile BASE URL'yi tanımlayın
BASE = "http://localhost:8001"

print("🔐 1. Giriş yapılıyor (admin)")
try:
    login = requests.post(f"{BASE}/login", json={"username": "admin", "password": "adminpass"})
    assert login.status_code == 200
    admin_token = login.json()["access_token"]
    print(f"✅ Giriş başarılı: {admin_token[:20]}...")
    
    # Admin-only endpoint testi
    print("👑 2. Admin yetkisi gerektiren endpoint test ediliyor")
    admin_resp = requests.get(
        f"{BASE}/admin-only", 
        headers={"Authorization": f"Bearer {admin_token}"}
    )
    assert admin_resp.status_code == 200
    print(f"✅ Admin endpoint yanıtı: {admin_resp.json()}")
    
except requests.exceptions.ConnectionError:
    print("❌ API sunucusu çalışmıyor! Sunucuyu başlatın: uvicorn main:app --host 0.0.0.0 --port 8001 --reload")
