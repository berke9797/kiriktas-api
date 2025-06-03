#!/bin/bash
# Bu script, main.py dosyasını basitleştirerek sözdizimi hatalarını ortadan kaldırır

set -e
echo "🔧 main.py dosyasını basitleştirme ve düzeltme başlatılıyor..."

# Önce main.py'yi yedekle
cp main.py main.py.bak.$(date +%Y%m%d%H%M%S)
echo "✅ main.py yedeklendi"

# Basitleştirilmiş ve düzeltilmiş main.py oluştur
cat > main.py << 'EOF'
import os
from fastapi import FastAPI, Request, Response, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
import time
import logging
from dotenv import load_dotenv

# Ortam değişkenlerini yükle
load_dotenv()

# Ortam değişkenlerinden konfigürasyon
ENVIRONMENT = os.getenv("ENVIRONMENT", "development")
API_PREFIX = os.getenv("API_PREFIX", "/api/v1")
API_TITLE = os.getenv("API_TITLE", "Kiriktas API")
API_DESCRIPTION = os.getenv("API_DESCRIPTION", "Kiriktas Muhasebe Sistemi API")
API_VERSION = os.getenv("API_VERSION", "1.0.0")
DEBUG = os.getenv("DEBUG", "False").lower() in ("true", "1", "t")

# Log yapılandırması
LOG_LEVEL = os.getenv("LOG_LEVEL", "INFO")
logging.basicConfig(
    level=getattr(logging, LOG_LEVEL),
    format="%(asctime)s - %(name)s - %(levelname)s - %(message)s",
    handlers=[
        logging.FileHandler("logs/app.log"),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger("kiriktas-api")

# Veritabanı oluşturma
from database import engine, Base
import models
Base.metadata.create_all(bind=engine)

# FastAPI Uygulaması
app = FastAPI(
    title=API_TITLE,
    description=API_DESCRIPTION,
    version=API_VERSION,
    debug=DEBUG
)

# CORS ayarları
CORS_ORIGINS = os.getenv("CORS_ORIGINS", "*").split(",")
app.add_middleware(
    CORSMiddleware,
    allow_origins=CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Istek süresi middleware
@app.middleware("http")
async def add_process_time_header(request: Request, call_next):
    start_time = time.time()
    response = await call_next(request)
    process_time = time.time() - start_time
    response.headers["X-Process-Time"] = str(process_time)
    return response

# Hata yakalama middleware
@app.middleware("http")
async def exception_handling(request: Request, call_next):
    try:
        return await call_next(request)
    except Exception as e:
        logger.error(f"Uncaught exception: {str(e)}", exc_info=True)
        return JSONResponse(
            status_code=500,
            content={"detail": "Internal server error"}
        )

# 404 hatası için özel yanıt
@app.exception_handler(404)
async def custom_404_handler(request: Request, exc: HTTPException):
    # API endpointleri için JSON yanıtı
    if request.url.path.startswith(f"{API_PREFIX}"):
        return JSONResponse(
            status_code=404,
            content={"error": "Not Found", "path": request.url.path}
        )
    # Diğer durumlarda basit JSON yanıtı
    return JSONResponse(
        status_code=404,
        content={"detail": "Aradığınız sayfa bulunamadı"}
    )

# Ana route
@app.get("/")
async def root():
    return {
        "name": API_TITLE,
        "version": API_VERSION,
        "status": "active",
        "docs_url": "/docs",
        "redoc_url": "/redoc"
    }

# API status
@app.get("/status")
async def status():
    return {
        "status": "ok",
        "environment": ENVIRONMENT,
        "version": API_VERSION,
        "timestamp": time.time()
    }

# Route'ları ekle
from routes import auth_router, user_router, admin_router

app.include_router(auth_router, prefix=f"{API_PREFIX}/auth")
app.include_router(user_router, prefix=f"{API_PREFIX}/users")
app.include_router(admin_router, prefix=f"{API_PREFIX}/admin")

# Modül route'larını koşullu olarak ekle
try:
    from routes import invoice_router
    app.include_router(invoice_router, prefix=f"{API_PREFIX}/invoices")
    logger.info("Fatura modülü yüklendi")
except ImportError:
    logger.info("Fatura modülü bulunamadı")

try:
    from routes import taxrefund_router
    app.include_router(taxrefund_router, prefix=f"{API_PREFIX}/taxrefunds")
    logger.info("KDV iadesi modülü yüklendi")
except ImportError:
    logger.info("KDV iadesi modülü bulunamadı")

try:
    from routes import document_router
    app.include_router(document_router, prefix=f"{API_PREFIX}/documents")
    logger.info("Belge modülü yüklendi")
except ImportError:
    logger.info("Belge modülü bulunamadı")

# Test rotalarını sadece geliştirme ortamında etkinleştir
if ENVIRONMENT != "production":
    try:
        from routes import test_routes
        app.include_router(test_routes.router, prefix=f"{API_PREFIX}/test", tags=["test"])
        logger.warning("Test rotaları etkinleştirildi! ÜRETIM ORTAMINDA KULLANMAYIN!")
    except ImportError:
        pass

# Statik dosya sunucusu
try:
    app.mount("/static", StaticFiles(directory="static"), name="static")
except Exception as e:
    logger.warning(f"Statik dosya sunucusu yüklenemedi: {str(e)}")

# Yükleme dosyaları
try:
    os.makedirs("uploads", exist_ok=True)
    app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")
except Exception as e:
    logger.warning(f"Upload dosya sunucusu yüklenemedi: {str(e)}")

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "main:app", 
        host=os.getenv("HOST", "0.0.0.0"), 
        port=int(os.getenv("PORT", "8001")),
        reload=ENVIRONMENT != "production"
    )
EOF

echo "✅ main.py dosyası başarıyla basitleştirildi ve düzeltildi"

# Gerekli dizinleri oluştur
mkdir -p logs static uploads
echo "✅ Gerekli dizinler oluşturuldu veya kontrol edildi"

# API'yi yeniden başlat
echo "🚀 API yeniden başlatılıyor..."
if pgrep -f "uvicorn main:app" > /dev/null; then
    pkill -f "uvicorn main:app" || true
    sleep 2
fi

# API'yi başlat
echo "🔄 API başlatılıyor..."
nohup uvicorn main:app --host 0.0.0.0 --port 8001 > ./logs/uvicorn.log 2>&1 &
PID=$!
echo "✅ API başlatıldı (PID: $PID)"
echo ""
echo "🌐 API adresi: http://0.0.0.0:8001"
echo "📚 API dökümantasyonu: http://0.0.0.0:8001/docs"
echo ""
echo "📝 API'yi test etmek için:"
echo "curl http://localhost:8001/status"
