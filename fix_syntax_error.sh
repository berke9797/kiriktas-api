#!/bin/bash
# Sözdizimi Hatası Düzeltme Scripti
# Bu script main.py dosyasındaki sözdizimi hatasını düzeltir

set -e

echo "🔧 Sözdizimi Hatası Düzeltme Scripti Başlatılıyor..."

# main.py dosyasını yedekle
echo "📦 main.py dosyası yedekleniyor..."
cp main.py main.py.bak.$(date +%Y%m%d%H%M%S)

# Hatalı satırı düzelt
echo "🔧 Sözdizimi hatası düzeltiliyor..."
sed -i 's/async @app.exception_handler(404)/@app.exception_handler(404)\nasync/' main.py

# Hata kontrolü
if grep -q "async @app" main.py; then
    echo "❌ Hata düzeltilemedi. Manuel düzeltme gerekiyor."
    echo "main.py dosyasında async @app.exception_handler(404) satırını düzeltin:"
    echo "Bu satır yerine:"
    echo "@app.exception_handler(404)"
    echo "async def custom_404_handler(request: Request, exc: HTTPException):"
    echo "şeklinde olmalıdır."
    exit 1
else
    echo "✅ Sözdizimi hatası başarıyla düzeltildi."
fi

# API'yi yeniden başlat
echo "🚀 API yeniden başlatılıyor..."
if pgrep -f "uvicorn main:app" > /dev/null; then
    pkill -f "uvicorn main:app" || true
    sleep 2
fi

# API'yi yeniden başlat
nohup uvicorn main:app --host 0.0.0.0 --port 8001 > ./logs/uvicorn.log 2>&1 &
PID=$!

echo "✅ API başlatıldı (PID: $PID)"
echo "🌐 API adresi: http://0.0.0.0:8001"
echo "📚 API dökümantasyonu: http://0.0.0.0:8001/docs"

# Eğer başlatılamazsa
sleep 2
if ! ps -p $PID > /dev/null; then
    echo "❌ API başlatılamadı! Log dosyasını kontrol et:"
    tail -n 20 logs/uvicorn.log
    exit 1
fi

echo "🎉 Sorun başarıyla çözüldü!"

# API'nin çalıştığını test et
echo "🔍 API durumu test ediliyor..."
sleep 3
if curl -s http://localhost:8001/status > /dev/null; then
    echo "✅ API başarıyla çalışıyor!"
else
    echo "❌ API yanıt vermiyor. Log dosyasını kontrol et:"
    tail -n 20 logs/uvicorn.log
fi
