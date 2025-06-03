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
