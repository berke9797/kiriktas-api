import requests

# === CONFIG ===
BASE_URL = "http://localhost:8000"
USERNAME = "admin"  # dikkat: bu username artık
PASSWORD = "adminpass"

# === 1. Login Testi ===
print("🔐 1. Giriş ve Token Testi")
login = requests.post(
    f"{BASE_URL}/login",
    json={"username": USERNAME, "password": PASSWORD}
)

print("Login cevabı:", login.status_code, login.text)

if login.status_code != 200:
    print("❌ Login başarısız, test durduruldu.")
    exit()

tokens = login.json()
access_token = tokens.get("access_token")
refresh_token = tokens.get("refresh_token")

if not access_token or not refresh_token:
    print("❌ Tokenlar alınamadı, test durduruldu.")
    exit()

print("✅ Giriş başarılı, tokenlar alındı 🎉")
print("🔑 Access Token:", access_token)
print("🔁 Refresh Token:", refresh_token)

