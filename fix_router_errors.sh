#!/bin/bash
# fix_router_errors.sh
# Bu script, NoneType hatasına neden olan router importlarını düzeltir

set -e
echo "🔧 Router Import Hatalarını Düzeltme Başlatılıyor..."

# main.py yedekleme
echo "📦 main.py dosyası yedekleniyor..."
cp main.py main.py.bak.$(date +%Y%m%d%H%M%S)

# Geçici dosya oluştur ve main.py'yi düzelt
echo "📝 main.py dosyası düzeltiliyor..."
cat > main.py.temp << 'EOF'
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

# Test endpoint'leri - API yapısını test etmek için
@app.get("/test-api-root")
async def test_api_root():
    return {"message": "API root test working"}

@app.get(f"{API_PREFIX}/test-api-prefix")
async def test_api_prefix():
    return {"message": f"API prefix test working: {API_PREFIX}"}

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
    if invoice_router is not None:
        app.include_router(invoice_router, prefix=f"{API_PREFIX}/invoices")
        logger.info("Fatura modülü yüklendi")
    else:
        logger.info("Fatura modülü None olarak alındı, route eklenmedi")
except ImportError:
    logger.info("Fatura modülü bulunamadı")

try:
    from routes import taxrefund_router
    if taxrefund_router is not None:
        app.include_router(taxrefund_router, prefix=f"{API_PREFIX}/taxrefunds")
        logger.info("KDV iadesi modülü yüklendi")
    else:
        logger.info("KDV iadesi modülü None olarak alındı, route eklenmedi")
except ImportError:
    logger.info("KDV iadesi modülü bulunamadı")

try:
    from routes import document_router
    if document_router is not None:
        app.include_router(document_router, prefix=f"{API_PREFIX}/documents")
        logger.info("Belge modülü yüklendi")
    else:
        logger.info("Belge modülü None olarak alındı, route eklenmedi")
except ImportError:
    logger.info("Belge modülü bulunamadı")

# Test rotalarını sadece geliştirme ortamında etkinleştir
if ENVIRONMENT != "production":
    try:
        from routes import test_router
        if test_router is not None:
            app.include_router(test_router, prefix=f"{API_PREFIX}/test", tags=["test"])
            logger.warning("Test rotaları etkinleştirildi! ÜRETIM ORTAMINDA KULLANMAYIN!")
        else:
            logger.info("Test modülü None olarak alındı, route eklenmedi")
    except ImportError:
        logger.info("Test modülü bulunamadı")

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

# Yeni main.py dosyasını yerleştir
mv main.py.temp main.py
echo "✅ main.py dosyası güncellendi"

# ROUTES/__init__.py dosyasını düzelt
echo "📝 routes/__init__.py dosyası düzeltiliyor..."
cp routes/__init__.py routes/__init__.py.bak.$(date +%Y%m%d%H%M%S)

cat > routes/__init__.py << 'EOF'
# Kiriktas API routes paketi
from fastapi import APIRouter

# Boş router'lar tanımla (ImportError durumunda kullanılacak)
empty_router = APIRouter()

# Modülleri içe aktar
try:
    from routes.auth_routes import router as auth_router
except ImportError:
    auth_router = empty_router

try:
    from routes.user_routes import router as user_router
except ImportError:
    user_router = empty_router

try:
    from routes.admin_routes import router as admin_router
except ImportError:
    admin_router = empty_router

# Opsiyonel routerlar - bulunamazsa None olacak
invoice_router = None
taxrefund_router = None
document_router = None
test_router = None

# Opsiyonel modülleri içe aktarma denemeleri
try:
    from routes.invoice_routes import router as invoice_router
except ImportError:
    pass

try:
    from routes.taxrefund_routes import router as taxrefund_router
except ImportError:
    pass

try:
    from routes.document_routes import router as document_router
except ImportError:
    pass

try:
    from routes.test_routes import router as test_router
except ImportError:
    pass

# Dışa aktarılacak modüller
__all__ = [
    "auth_router",
    "user_router",
    "admin_router",
    "invoice_router",
    "taxrefund_router",
    "document_router",
    "test_router"
]
EOF
echo "✅ routes/__init__.py dosyası güncellendi"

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

# Log kontrolü
echo "📋 API durumunu kontrol ediyorum..."
sleep 3

if ps -p $PID > /dev/null; then
    echo "✅ API süreci çalışıyor"
    
    # API yanıt veriyor mu kontrol et
    if curl -s -o /dev/null -w "%{http_code}" http://localhost:8001/status 2>/dev/null | grep -q "200"; then
        echo "✅ API yanıt veriyor"
        echo ""
        echo "🎉 API başarıyla çalışıyor! Şimdi diğer düzeltme scriptlerini çalıştırabilirsiniz:"
        echo "   ./fix_failed_tests.sh"
    else
        echo "❌ API yanıt vermedi, logları kontrol edin:"
        tail -n 20 logs/uvicorn.log
    fi
else
    echo "❌ API başlatılamadı, logları kontrol edin:"
    tail -n 20 logs/uvicorn.log
fi
