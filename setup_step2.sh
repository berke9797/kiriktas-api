#!/bin/bash

cd /root/kiriktas-api
source venv/bin/activate

echo "▶️ 3. Gerekli paketler yükleniyor..."
pip install fastapi uvicorn python-dotenv

echo "▶️ 4. Dosyalar oluşturuluyor..."
cat <<EOT >> main.py
from fastapi import FastAPI
from dotenv import load_dotenv
import os

load_dotenv()
app = FastAPI()

@app.get("/")
def root():
    return {"message": "Kırıktaş API ayakta!"}
EOT

echo "APP_ENV=development" > .env
echo "SECRET_KEY=kiriktas-rocks" >> .env
pip freeze > requirements.txt

echo "✅ Dosyalar hazır."
