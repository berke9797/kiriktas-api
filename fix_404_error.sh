#!/bin/bash
# 404 Hatası için Düzeltme Scripti
# Bu script, 404.html şablonu ile ilgili sorunları düzeltir

set -e

echo "🔧 404 Hatası Düzeltme Scripti Başlatılıyor..."

# Templates dizini kontrol edilir ve oluşturulur
if [ ! -d "templates" ]; then
    echo "📁 templates dizini oluşturuluyor..."
    mkdir -p templates
fi

# 404.html şablonu oluşturulur
echo "📝 404.html şablonu oluşturuluyor..."
cat > templates/404.html << 'EOF'
<!DOCTYPE html>
<html lang="tr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>404 - Sayfa Bulunamadı</title>
    <style>
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            background-color: #f7f8fc;
            color: #333;
            display: flex;
            justify-content: center;
            align-items: center;
            height: 100vh;
            margin: 0;
            padding: 20px;
            text-align: center;
        }
        .container {
            max-width: 600px;
            padding: 40px;
            background-color: white;
            border-radius: 8px;
            box-shadow: 0 4px 15px rgba(0, 0, 0, 0.1);
        }
        h1 {
            color: #e74c3c;
            font-size: 3rem;
            margin-bottom: 10px;
        }
        p {
            font-size: 1.2rem;
            margin-bottom: 25px;
            line-height: 1.6;
        }
        .btn {
            display: inline-block;
            padding: 12px 24px;
            background-color: #3498db;
            color: white;
            text-decoration: none;
            border-radius: 4px;
            font-weight: 600;
            transition: background-color 0.2s;
        }
        .btn:hover {
            background-color: #2980b9;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>404</h1>
        <p>Aradığınız sayfa bulunamadı.</p>
        <p>İstediğiniz sayfa taşınmış, silinmiş veya geçici olarak kullanılamıyor olabilir.</p>
        <a href="/" class="btn">Ana Sayfaya Dön</a>
    </div>
</body>
</html>
EOF

# main.py'deki hata yönetimini düzelt
echo "🔄 main.py dosyasında özel 404 işleyicisini kontrol ediyorum..."

# main.py içinde 404 işleyicisini kontrol et
if grep -q "custom_404_handler" main.py; then
    echo "⚠️ Mevcut özel 404 işleyicisi tespit edildi. Düzeltiliyor..."
    
    # Yedekleme yap
    cp main.py main.py.bak.$(date +%Y%m%d%H%M%S)
    
    # templates değişkenini kontrol et
    if ! grep -q "templates = Jinja2Templates" main.py; then
        echo "➕ Jinja2Templates konfigürasyonu ekleniyor..."
        sed -i '/from fastapi import FastAPI/a\from fastapi.templating import Jinja2Templates\nfrom fastapi import Request, status\nfrom fastapi.responses import JSONResponse' main.py
        sed -i '/# FastAPI Uygulaması/a\# Template dizini\ntemplates = Jinja2Templates(directory="templates")' main.py
    fi
    
    # Eğer custom_404_handler fonksiyonu varsa düzelt
    sed -i 's/def custom_404_handler.*/\@app.exception_handler(404)\nasync def custom_404_handler(request: Request, exc: HTTPException):\n    return JSONResponse(\n        status_code=404,\n        content={"detail": "Aradığınız sayfa bulunamadı"}\n    )/' main.py
    
    echo "✅ 404 işleyicisi JSON yanıt verecek şekilde güncellendi"
else
    echo "ℹ️ Özel 404 işleyicisi bulunamadı. Ekleniyor..."
    
    # Yedekleme yap
    cp main.py main.py.bak.$(date +%Y%m%d%H%M%S)
    
    # İmport ifadelerini ekle
    if ! grep -q "HTTPException" main.py; then
        sed -i '/from fastapi import FastAPI/a\from fastapi import Request, HTTPException, status\nfrom fastapi.responses import JSONResponse' main.py
    fi
    
    # 404 işleyicisini ekle
    sed -i '/# Hata yakalama middleware/a\@app.exception_handler(404)\nasync def custom_404_handler(request: Request, exc: HTTPException):\n    return JSONResponse(\n        status_code=404,\n        content={"detail": "Aradığınız sayfa bulunamadı"}\n    )' main.py
    
    echo "✅ 404 işleyicisi eklendi"
fi

# Pydantic orm_mode hatası düzeltmesi
echo "🔍 Pydantic shema dosyalarını kontrol ediyorum..."

# Şema dosyalarını bul ve orm_mode'u from_attributes ile değiştir
find . -type f -name "*.py" -exec grep -l "orm_mode" {} \; | while read file; do
    echo "🔄 Düzeltiliyor: $file"
    sed -i 's/orm_mode = True/from_attributes = True/g' "$file"
done

echo "✅ Pydantic shema düzeltmeleri tamamlandı"

# API'yi yeniden başlat
echo "🔄 API sunucusu yeniden başlatılıyor..."

# Çalışan uvicorn süreçlerini bul ve sonlandır
if pgrep -f "uvicorn main:app" > /dev/null; then
    echo "⚠️ Çalışan uvicorn süreçleri sonlandırılıyor..."
    pkill -f "uvicorn main:app" || true
    sleep 2
fi

# API'yi yeniden başlat
echo "🚀 API başlatılıyor..."
nohup uvicorn main:app --host 0.0.0.0 --port 8001 > ./logs/uvicorn.log 2>&1 &

# PID'i kaydet
PID=$!
echo $PID > .pid

echo "✅ API başlatıldı (PID: $PID)"
echo "🌐 API adresi: http://0.0.0.0:8001"
echo "📚 API dökümantasyonu: http://0.0.0.0:8001/docs"
echo ""
echo "✨ 404 hatası ve Pydantic uyarısı düzeltmeleri tamamlandı!"
