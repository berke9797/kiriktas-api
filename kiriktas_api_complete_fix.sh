#!/bin/bash
# kiriktas_api_complete_fix.sh
# Kiriktas API tüm sorunlarını düzeltmek için kapsamlı fix scripti
# Tarih: 21 Mayıs 2025

set -e
TIMESTAMP=$(date +%Y%m%d%H%M%S)

echo "🚀 Kiriktas API Kapsamlı Düzeltme Scripti"
echo "=========================================="
echo "📅 Başlangıç: $(date)"
echo ""

# Renkli çıktı için tanımlamalar
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Dizinleri oluştur
mkdir -p backups/fix_${TIMESTAMP}
mkdir -p logs

# Log dosyası
LOG_FILE="logs/fix_${TIMESTAMP}.log"
touch $LOG_FILE

# Loglama fonksiyonu
log() {
    local message="[$(date +"%H:%M:%S")] $1"
    echo -e "$message" | tee -a $LOG_FILE
}

# Adım loglama
step_log() {
    echo ""
    echo -e "${PURPLE}=== $1 ===${NC}" | tee -a $LOG_FILE
    echo ""
}

# Yedekleme fonksiyonu
backup_files() {
    step_log "YEDEKLEME YAPILIYOR"
    
    log "${YELLOW}📦 Kritik dosyaları ve klasörleri yedekliyorum...${NC}"
    
    # Ana dosyaları yedekle
    for item in main.py database.py requirements.txt .env
    do
        if [ -f "$item" ]; then
            cp "$item" "backups/fix_${TIMESTAMP}/"
            log "${BLUE}✓ Yedeklendi: $item${NC}"
        fi
    done
    
    # Ana klasörleri yedekle
    for dir in models routes security auth schemas config utils services templates static
    do
        if [ -d "$dir" ]; then
            cp -r "$dir" "backups/fix_${TIMESTAMP}/"
            log "${BLUE}✓ Yedeklendi: $dir/${NC}"
        fi
    done
    
    # Veritabanı yedekle
    if [ -f "app.db" ]; then
        cp "app.db" "backups/fix_${TIMESTAMP}/app.db.bak"
        log "${BLUE}✓ Veritabanı yedeklendi${NC}"
    fi
    
    log "${GREEN}✅ Yedekleme tamamlandı${NC}"
}

# Bağımlılıkları kontrol et ve güncelle
update_dependencies() {
    step_log "BAĞIMLILIKLAR KONTROL EDİLİYOR"
    
    log "${YELLOW}📦 Gerekli Python paketleri kontrol ediliyor...${NC}"
    
    # requirements.txt dosyasını güncelle
    cat > requirements.txt << 'EOF'
fastapi>=0.95.0
uvicorn[standard]>=0.22.0
sqlalchemy>=2.0.0
pydantic>=2.0.0
python-jose[cryptography]>=3.3.0
passlib[bcrypt]>=1.7.4
python-multipart>=0.0.6
email-validator>=2.0.0
aiofiles>=23.1.0
python-dotenv>=1.0.0
jinja2>=3.1.2
pydantic-settings>=2.0.0
alembic>=1.12.0
psycopg2-binary>=2.9.6
requests>=2.30.0
pytz>=2023.3
tenacity>=8.2.2
httpx>=0.24.1
EOF
    
    log "${BLUE}✓ requirements.txt güncellendi${NC}"
    
    # Paketleri güncelle
    log "${YELLOW}📦 Python paketleri yükleniyor...${NC}"
    pip install -U -r requirements.txt
    
    log "${GREEN}✅ Bağımlılıklar güncellendi${NC}"
}

# Veritabanı modelleri düzeltme
fix_models() {
    step_log "VERİTABANI MODELLERİ DÜZELTİLİYOR"
    
    log "${YELLOW}🗃️ Models klasörü düzenleniyor...${NC}"
    
    # models klasörü oluştur eğer yoksa
    mkdir -p models
    
    # models/__init__.py dosyasını oluştur
    log "${BLUE}👤 models/__init__.py düzenleniyor...${NC}"
    cat > models/__init__.py << 'EOF'
# Kiriktas API models paketi
from models.user import User
from models.audit import AuditLog

# Koşullu importlar - modüle göre içe aktarma yap
try:
    from models.invoice import Invoice
except ImportError:
    pass

try:
    from models.taxrefund import TaxRefundRequest, TaxRefundInvoice, TaxRefundDocument, TaxRefundStep
except ImportError:
    pass

try:
    from models.document import Document
except ImportError:
    pass

try:
    from models.customer import Customer
except ImportError:
    pass

# Dışarı aktarılacak modellerin listesi
__all__ = [
    "User", 
    "AuditLog",
    "Invoice", 
    "TaxRefundRequest", 
    "TaxRefundInvoice", 
    "TaxRefundDocument", 
    "TaxRefundStep",
    "Document",
    "Customer"
]
EOF
    
    # User modelini düzenle
    log "${BLUE}👤 User modeli düzenleniyor...${NC}"
    
    # User modelini oluştur
    cat > models/user.py << 'EOF'
from sqlalchemy import Boolean, Column, Integer, String, DateTime
from sqlalchemy.sql import func
from database import Base
from passlib.context import CryptContext

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    email = Column(String, unique=True, index=True)
    hashed_password = Column(String)
    full_name = Column(String, nullable=True)
    role = Column(String, default="user")
    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    def verify_password(self, password):
        return pwd_context.verify(password, self.hashed_password)
    
    @staticmethod
    def get_password_hash(password):
        return pwd_context.hash(password)
    
    def __repr__(self):
        return f"<User(id={self.id}, email='{self.email}', role='{self.role}')>"
EOF
    
    # AuditLog modelini oluştur
    log "${BLUE}📝 AuditLog modeli oluşturuluyor...${NC}"
    cat > models/audit.py << 'EOF'
from sqlalchemy import Column, Integer, String, DateTime, ForeignKey, Text
from sqlalchemy.sql import func
from database import Base

class AuditLog(Base):
    __tablename__ = "audit_logs"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    action = Column(String, nullable=False)
    timestamp = Column(DateTime(timezone=True), server_default=func.now())
    details = Column(Text, nullable=True)
    ip_address = Column(String, nullable=True)
    
    def __repr__(self):
        return f"<AuditLog(id={self.id}, action='{self.action}', timestamp='{self.timestamp}')>"
EOF
    
    # Diğer mevcut modellerin kontrolü
    for model in invoice taxrefund document customer; do
        if [ -f "models/${model}.py" ]; then
            log "${BLUE}✓ models/${model}.py dosyası korundu${NC}"
        fi
    done
    
    log "${GREEN}✅ Modeller başarıyla düzeltildi${NC}"
}

# Database yapılandırması düzeltme
fix_database() {
    step_log "VERİTABANI YAPILANDIRMASI DÜZELTİLİYOR"
    
    log "${YELLOW}🗄️ database.py dosyası düzenleniyor...${NC}"
    
    # Database.py dosyasını güncelle
    cat > database.py << 'EOF'
import os
from sqlalchemy import create_engine
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker
from contextlib import contextmanager
from dotenv import load_dotenv

# .env dosyasından ortam değişkenlerini yükle
load_dotenv()

# Veritabanı URL'sini ortam değişkeninden al, yoksa SQLite kullan
SQLALCHEMY_DATABASE_URL = os.getenv(
    "DATABASE_URL", 
    "sqlite:///./app.db"
)

# SQLite için bağlantı parametreleri
connect_args = {}
if SQLALCHEMY_DATABASE_URL.startswith("sqlite"):
    connect_args["check_same_thread"] = False

# Engine oluştur
engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args=connect_args,
    pool_pre_ping=True,
    echo=os.getenv("SQL_ECHO", "False").lower() in ("true", "1", "t")
)

# SessionLocal oluştur
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

# Base model
Base = declarative_base()

# Veritabanı bağlantısı için yardımcı fonksiyon
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# Context manager formatında veritabanı erişimi
@contextmanager
def db_session():
    session = SessionLocal()
    try:
        yield session
        session.commit()
    except Exception:
        session.rollback()
        raise
    finally:
        session.close()
EOF
    
    log "${BLUE}✓ database.py güncellendi${NC}"
    
    # Veritabanı şemasını güncelle
    log "${YELLOW}🗄️ Veritabanı şeması güncelleniyor...${NC}"
    
    # Upgrade script oluştur
    cat > upgrade_db.py << 'EOF'
import sqlalchemy as sa
from sqlalchemy import create_engine, inspect
import os
from dotenv import load_dotenv

# .env dosyasından ortam değişkenlerini yükle
load_dotenv()

# Veritabanı URL'sini ortam değişkeninden al, yoksa SQLite kullan
SQLALCHEMY_DATABASE_URL = os.getenv(
    "DATABASE_URL", 
    "sqlite:///./app.db"
)

# SQLite için bağlantı parametreleri
connect_args = {}
if SQLALCHEMY_DATABASE_URL.startswith("sqlite"):
    connect_args["check_same_thread"] = False

# Engine oluştur
engine = create_engine(
    SQLALCHEMY_DATABASE_URL,
    connect_args=connect_args
)

def upgrade_database():
    """Veritabanı şemasını güncelleyen fonksiyon"""
    conn = engine.connect()
    inspector = inspect(engine)
    
    print(f"Veritabanı şeması güncelleniyor: {SQLALCHEMY_DATABASE_URL}")
    
    # Kullanıcılar tablosunu kontrol et ve güncelle
    if 'users' in inspector.get_table_names():
        users_columns = [column['name'] for column in inspector.get_columns('users')]
        
        # is_active kolonunu kontrol et
        if 'is_active' not in users_columns:
            print("-> 'users' tablosuna 'is_active' kolonu ekleniyor...")
            if SQLALCHEMY_DATABASE_URL.startswith("sqlite"):
                conn.execute(sa.text("ALTER TABLE users ADD COLUMN is_active BOOLEAN DEFAULT 1"))
            else:
                conn.execute(sa.text("ALTER TABLE users ADD COLUMN is_active BOOLEAN DEFAULT TRUE"))
            print("   ✓ 'is_active' kolonu eklendi")
    else:
        print("! 'users' tablosu bulunamadı. Model oluşturulduktan sonra veritabanı tabloları oluşturulacak.")
    
    # audit_logs tablosunu kontrol et
    if 'audit_logs' not in inspector.get_table_names():
        print("-> 'audit_logs' tablosu oluşturuluyor...")
        if SQLALCHEMY_DATABASE_URL.startswith("sqlite"):
            conn.execute(sa.text("""
                CREATE TABLE audit_logs (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    user_id INTEGER REFERENCES users(id),
                    action VARCHAR NOT NULL,
                    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    details TEXT,
                    ip_address VARCHAR
                )
            """))
        else:
            conn.execute(sa.text("""
                CREATE TABLE audit_logs (
                    id SERIAL PRIMARY KEY,
                    user_id INTEGER REFERENCES users(id),
                    action VARCHAR NOT NULL,
                    timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
                    details TEXT,
                    ip_address VARCHAR
                )
            """))
        print("   ✓ 'audit_logs' tablosu oluşturuldu")
    else:
        print("-> 'audit_logs' tablosu zaten var, atlanıyor.")
    
    # Diğer tablolar için yapılacak güncellemeler...
    
    conn.close()
    print("✓ Veritabanı şeması güncelleme tamamlandı!")

if __name__ == "__main__":
    upgrade_database()
EOF
    
    # Veritabanı şemasını güncelle
    log "${YELLOW}🗄️ Veritabanı şeması güncelleniyor...${NC}"
    python upgrade_db.py || log "${RED}❌ Veritabanı şeması güncellenirken hata oluştu${NC}"
    
    log "${GREEN}✅ Veritabanı yapılandırması tamamlandı${NC}"
}

# Güvenlik modüllerini düzeltme
fix_security() {
    step_log "GÜVENLİK MODÜLLERİ DÜZELTİLİYOR"
    
    log "${YELLOW}🔒 Security klasörü düzenleniyor...${NC}"
    
    # Security klasörü oluştur eğer yoksa
    mkdir -p security
    
    # security/__init__.py dosyasını oluştur
    log "${BLUE}📝 security/__init__.py oluşturuluyor...${NC}"
    cat > security/__init__.py << 'EOF'
# Kiriktas API güvenlik modülü
from security.token_guard import require_token, require_token_not_blacklisted
from security.admin_guard import require_admin
from security.token_blacklist import add_token_to_blacklist, is_token_blacklisted
from security.token_service import create_access_token, verify_token

__all__ = [
    "require_token",
    "require_token_not_blacklisted",
    "require_admin",
    "add_token_to_blacklist",
    "is_token_blacklisted",
    "create_access_token",
    "verify_token"
]
EOF
    
    # Token service oluştur/düzelt
    log "${BLUE}🔑 Token servis modülü düzenleniyor...${NC}"
    cat > security/token_service.py << 'EOF'
from datetime import datetime, timedelta
import os
from typing import Any, Dict, Optional, Union
from jose import jwt
from fastapi import HTTPException, status
from dotenv import load_dotenv

# .env dosyasından ortam değişkenlerini yükle
load_dotenv()

# JWT ayarları
SECRET_KEY = os.getenv("SECRET_KEY", "")
ALGORITHM = os.getenv("ALGORITHM", "HS256")
ACCESS_TOKEN_EXPIRE_MINUTES = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", "30"))

# Eğer SECRET_KEY tanımlı değilse uyarı ver
if not SECRET_KEY:
    import secrets
    SECRET_KEY = secrets.token_hex(32)
    print(f"UYARI: SECRET_KEY ortam değişkeni tanımlı değil! Geçici anahtar oluşturuldu.")
    print(f"Lütfen .env dosyasına SECRET_KEY={SECRET_KEY} ekleyin!")

def create_access_token(subject: Union[str, Any], additional_data: Optional[Dict[str, Any]] = None) -> str:
    """
    JWT access token oluşturan fonksiyon
    
    Arguments:
        subject: Token subject'i (genellikle kullanıcı ID'si)
        additional_data: Token'a eklenecek ek veri
        
    Returns:
        Oluşturulan JWT token string'i
    """
    expire = datetime.utcnow() + timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    
    to_encode = {"exp": expire, "sub": str(subject)}
    
    if additional_data:
        to_encode.update(additional_data)
        
    encoded_jwt = jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)
    
    return encoded_jwt

def verify_token(token: str) -> Dict[str, Any]:
    """
    JWT token'ı doğrulayan fonksiyon
    
    Arguments:
        token: Doğrulanacak JWT token
        
    Returns:
        Token payload'ı (claims)
        
    Raises:
        HTTPException: Token geçersizse veya süresi dolmuşsa
    """
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        return payload
    except jwt.JWTError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Geçersiz token",
            headers={"WWW-Authenticate": "Bearer"},
        )
EOF
    
    # Token guard düzelt
    log "${BLUE}🔒 Token guard modülü düzenleniyor...${NC}"
    cat > security/token_guard.py << 'EOF'
from fastapi import Depends, HTTPException, Security, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from security.token_service import verify_token
from security.token_blacklist import is_token_blacklisted

security = HTTPBearer()

def token_is_blacklisted(token: str) -> bool:
    """Token'ın kara listede olup olmadığını kontrol eden fonksiyon"""
    return is_token_blacklisted(token)

async def require_token(credentials: HTTPAuthorizationCredentials = Security(security)):
    """
    Token gerekli olduğunu belirten fonksiyon
    
    Returns:
        Token payload'ı (claims)
    """
    token = credentials.credentials
    payload = verify_token(token)
    return payload

async def require_token_not_blacklisted(credentials: HTTPAuthorizationCredentials = Security(security)):
    """
    Token gerekli olduğunu ve token'ın kara listede olmadığını belirten fonksiyon
    
    Returns:
        Token payload'ının 'sub' değeri (kullanıcı ID'si)
    """
    token = credentials.credentials
    
    if token_is_blacklisted(token):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token is invalidated",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    payload = verify_token(token)
    user_id = payload.get("sub")
    
    return user_id
EOF
    
    # Admin guard düzelt
    log "${BLUE}👮 Admin guard modülü düzenleniyor...${NC}"
    cat > security/admin_guard.py << 'EOF'
from fastapi import Depends, HTTPException, Security, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from security.token_service import verify_token
from database import get_db
from models.user import User

security = HTTPBearer()

async def require_admin(
    credentials: HTTPAuthorizationCredentials = Security(security),
    db: Session = Depends(get_db)
):
    """
    Kullanıcının admin olup olmadığını kontrol eden fonksiyon
    
    Returns:
        True (admin ise)
        
    Raises:
        HTTPException (admin değilse)
    """
    token = credentials.credentials
    payload = verify_token(token)
    
    # Veritabanından kullanıcı rolünü kontrol et
    user_id = payload.get("sub")
    user = db.query(User).filter(User.id == user_id).first()
    
    # Kullanıcı bulunamadı veya admin değil
    if not user or user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Yetki yok: Admin rolü gerekiyor",
        )
    
    return True
EOF
    
    # Token blacklist düzelt
    log "${BLUE}📝 Token blacklist modülü düzenleniyor...${NC}"
    cat > security/token_blacklist.py << 'EOF'
from typing import Set
import os
import json
from pathlib import Path
from datetime import datetime

# Token blacklist'i saklamak için dosya
BLACKLIST_FILE = os.getenv("TOKEN_BLACKLIST_FILE", "security/blacklisted_tokens.json")

# Memory'de saklanan blacklist
_token_blacklist: Set[str] = set()

# Blacklist dosyasını yükle (eğer varsa)
def _load_blacklist() -> None:
    """Disk'ten token blacklist'i yükler"""
    global _token_blacklist
    try:
        if os.path.exists(BLACKLIST_FILE):
            with open(BLACKLIST_FILE, "r") as f:
                data = json.load(f)
                _token_blacklist = set(data.get("tokens", []))
    except Exception as e:
        print(f"Token blacklist yüklenirken hata: {e}")
        _token_blacklist = set()

# Blacklist'i diske kaydet
def _save_blacklist() -> None:
    """Token blacklist'i diske kaydeder"""
    try:
        # Dizin yoksa oluştur
        os.makedirs(os.path.dirname(BLACKLIST_FILE), exist_ok=True)
        
        with open(BLACKLIST_FILE, "w") as f:
            json.dump({
                "tokens": list(_token_blacklist),
                "updated_at": datetime.utcnow().isoformat()
            }, f)
    except Exception as e:
        print(f"Token blacklist kaydedilirken hata: {e}")

# İlk yükleme
_load_blacklist()

def add_token_to_blacklist(token: str) -> None:
    """Token'ı blacklist'e ekler"""
    if token and token not in _token_blacklist:
        _token_blacklist.add(token)
        _save_blacklist()

def is_token_blacklisted(token: str) -> bool:
    """Token'ın blacklist'te olup olmadığını kontrol eder"""
    return token in _token_blacklist

def remove_token_from_blacklist(token: str) -> None:
    """Token'ı blacklist'ten kaldırır"""
    if token in _token_blacklist:
        _token_blacklist.remove(token)
        _save_blacklist()

def get_blacklisted_tokens() -> Set[str]:
    """Blacklist'teki tüm token'ları döndürür"""
    return _token_blacklist
EOF
    
    # Güvenlik sıkılaştırma modülü
    log "${BLUE}🛡️ Güvenlik sıkılaştırma modülü oluşturuluyor...${NC}"
    cat > security/security_hardening.py << 'EOF'
from fastapi import FastAPI
from fastapi.middleware.trustedhost import TrustedHostMiddleware
from starlette.middleware.gzip import GZipMiddleware
from starlette.middleware.cors import CORSMiddleware
import os
from typing import List
from dotenv import load_dotenv

# .env dosyasından ortam değişkenlerini yükle
load_dotenv()

def apply_security(app: FastAPI) -> None:
    """
    API güvenliğini sıkılaştırmak için çeşitli middleware'leri ekleyen fonksiyon
    
    Arguments:
        app: FastAPI uygulaması
    """
    # CORS ayarları
    origins = os.getenv("CORS_ORIGINS", "*").split(",")
    
    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS", "PATCH"],
        allow_headers=["*"],
    )
    
    # Sıkıştırma
    app.add_middleware(GZipMiddleware, minimum_size=1000)
    
    # Güvenilir host middleware
    if os.getenv("ENVIRONMENT", "development") == "production":
        allowed_hosts = os.getenv("ALLOWED_HOSTS", "*").split(",")
        app.add_middleware(
            TrustedHostMiddleware, 
            allowed_hosts=allowed_hosts
        )
EOF
    
    log "${GREEN}✅ Güvenlik modülleri başarıyla düzeltildi${NC}"
}

# Auth modülünü düzeltme
fix_auth() {
    step_log "AUTH MODÜLÜ DÜZELTİLİYOR"
    
    log "${YELLOW}🔑 Auth klasörü düzenleniyor...${NC}"
    
    # Auth klasörü oluştur eğer yoksa
    mkdir -p auth
    
    # auth/__init__.py dosyasını oluştur
    log "${BLUE}📝 auth/__init__.py oluşturuluyor...${NC}"
    cat > auth/__init__.py << 'EOF'
# Kiriktas API auth paketi
from auth.service import authenticate_user, get_current_active_user, get_user_by_email
from auth.password import verify_password, get_password_hash

__all__ = [
    "authenticate_user",
    "get_current_active_user",
    "get_user_by_email",
    "verify_password",
    "get_password_hash"
]
EOF
    
    # auth/service.py dosyasını oluştur
    log "${BLUE}📝 auth/service.py oluşturuluyor...${NC}"
    cat > auth/service.py << 'EOF'
from sqlalchemy.orm import Session
from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from jose import jwt, JWTError
import os
from typing import Optional

from database import get_db
from models.user import User
from auth.password import verify_password
from dotenv import load_dotenv

# .env dosyasından ortam değişkenlerini yükle
load_dotenv()

# JWT ayarları
SECRET_KEY = os.getenv("SECRET_KEY", "")
ALGORITHM = os.getenv("ALGORITHM", "HS256")

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="api/v1/auth/token")

def get_user_by_email(db: Session, email: str) -> Optional[User]:
    """Email ile kullanıcı sorgulama"""
    return db.query(User).filter(User.email == email).first()

def authenticate_user(db: Session, email: str, password: str) -> Optional[User]:
    """
    Kullanıcı kimlik doğrulaması
    
    Arguments:
        db: Veritabanı bağlantısı
        email: Kullanıcı email adresi
        password: Kullanıcı şifresi
        
    Returns:
        Doğrulanmış kullanıcı nesnesi veya None
    """
    user = get_user_by_email(db, email)
    if not user:
        return None
    if not verify_password(password, user.hashed_password):
        return None
    return user

async def get_current_user(
    token: str = Depends(oauth2_scheme),
    db: Session = Depends(get_db)
) -> User:
    """
    Token'dan mevcut kullanıcıyı almak için kullanılan fonksiyon
    
    Arguments:
        token: JWT token
        db: Veritabanı bağlantısı
        
    Returns:
        Kullanıcı nesnesi
        
    Raises:
        HTTPException: Token geçersizse veya kullanıcı bulunamazsa
    """
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Kimlik doğrulanamadı",
        headers={"WWW-Authenticate": "Bearer"},
    )
    
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        user_id: str = payload.get("sub")
        if user_id is None:
            raise credentials_exception
    except JWTError:
        raise credentials_exception
        
    user = db.query(User).filter(User.id == user_id).first()
    if user is None:
        raise credentials_exception
        
    return user

async def get_current_active_user(
    current_user: User = Depends(get_current_user)
) -> User:
    """
    Mevcut kullanıcının aktif olup olmadığını kontrol eden fonksiyon
    
    Arguments:
        current_user: Mevcut kullanıcı
        
    Returns:
        Kullanıcı nesnesi
        
    Raises:
        HTTPException: Kullanıcı aktif değilse
    """
    if not current_user.is_active:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Kullanıcı aktif değil"
        )
    return current_user
EOF
    
    # auth/password.py dosyasını oluştur
    log "${BLUE}📝 auth/password.py oluşturuluyor...${NC}"
    cat > auth/password.py << 'EOF'
from passlib.context import CryptContext

# Şifreleme için CryptContext
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

def verify_password(plain_password: str, hashed_password: str) -> bool:
    """
    Düz metin şifreyi hash'lenmiş şifre ile karşılaştıran fonksiyon
    
    Arguments:
        plain_password: Düz metin şifre
        hashed_password: Hash'lenmiş şifre
        
    Returns:
        Şifrelerin eşleşip eşleşmediği
    """
    return pwd_context.verify(plain_password, hashed_password)

def get_password_hash(password: str) -> str:
    """
    Şifreyi hash'leyen fonksiyon
    
    Arguments:
        password: Hash'lenecek şifre
        
    Returns:
        Hash'lenmiş şifre
    """
    return pwd_context.hash(password)
EOF
    
    log "${GREEN}✅ Auth modülü başarıyla düzeltildi${NC}"
}

# Rotaları düzeltme
fix_routes() {
    step_log "ROTALAR DÜZELTİLİYOR"
    
    log "${YELLOW}🛣️ Routes klasörü düzenleniyor...${NC}"
    
    # Routes klasörü oluştur eğer yoksa
    mkdir -p routes
    
    # routes/__init__.py dosyasını oluştur
    log "${BLUE}📝 routes/__init__.py oluşturuluyor...${NC}"
    cat > routes/__init__.py << 'EOF'
# Kiriktas API routes paketi
from routes.auth_routes import router as auth_router
from routes.user_routes import router as user_router
from routes.admin_routes import router as admin_router

# Dinamik modül yükleme
try:
    from routes.invoice_routes import router as invoice_router
except ImportError:
    invoice_router = None

try:
    from routes.taxrefund_routes import router as taxrefund_router
except ImportError:
    taxrefund_router = None

try:
    from routes.document_routes import router as document_router
except ImportError:
    document_router = None

# Üretim ortamında test route'larını devre dışı bırakmak için
# test_router değişkeni burada oluşturulmaz

# Ana route'lar
__all__ = [
    "auth_router",
    "user_router",
    "admin_router"
]

# Koşullu route'lar
if invoice_router:
    __all__.append("invoice_router")

if taxrefund_router:
    __all__.append("taxrefund_router")

if document_router:
    __all__.append("document_router")
EOF
    
    # auth_routes.py oluştur
    log "${BLUE}📝 auth_routes.py oluşturuluyor...${NC}"
    cat > routes/auth_routes.py << 'EOF'
from fastapi import APIRouter, Depends, HTTPException, status, Request
from fastapi.security import OAuth2PasswordRequestForm
from sqlalchemy.orm import Session
from datetime import timedelta
import os
from pydantic import BaseModel, EmailStr
from typing import Optional

from database import get_db
from auth.service import authenticate_user, get_user_by_email
from models.user import User
from models.audit import AuditLog
from security.token_service import create_access_token
from security.token_blacklist import add_token_to_blacklist
from security.token_guard import require_token_not_blacklisted

# .env dosyasından ortam değişkenlerini yükle
from dotenv import load_dotenv
load_dotenv()

# Router oluştur
router = APIRouter(tags=["auth"])

# Şema modelleri
class Token(BaseModel):
    access_token: str
    token_type: str

class TokenData(BaseModel):
    email: Optional[str] = None

class UserCreate(BaseModel):
    email: EmailStr
    password: str
    full_name: Optional[str] = None

class EmailOnly(BaseModel):
    email: EmailStr

@router.post("/token", response_model=Token)
async def login_for_access_token(
    request: Request,
    form_data: OAuth2PasswordRequestForm = Depends(),
    db: Session = Depends(get_db)
):
    """
    Kullanıcı girişi ve token oluşturma
    """
    user = authenticate_user(db, form_data.username, form_data.password)
    if not user:
        # Audit log kaydı
        db.add(AuditLog(
            action="failed_login",
            details=f"Email: {form_data.username}",
            ip_address=request.client.host if request.client else None
        ))
        db.commit()
        
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Hatalı email veya şifre",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    access_token_expires = timedelta(minutes=int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", "30")))
    
    # Kullanıcı rolünü token'a ekle
    additional_data = {"role": user.role}
    if user.role == "admin":
        additional_data["is_admin"] = True
    
    access_token = create_access_token(
        subject=str(user.id),
        additional_data=additional_data
    )
    
    # Başarılı giriş log kaydı
    db.add(AuditLog(
        user_id=user.id,
        action="login",
        details=f"Başarılı giriş: {user.email}",
        ip_address=request.client.host if request.client else None
    ))
    db.commit()
    
    return {"access_token": access_token, "token_type": "bearer"}

@router.post("/logout")
async def logout(
    request: Request,
    token: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Kullanıcı çıkışı (token'ı blacklist'e ekler)
    """
    # Token'ı blacklist'e ekle
    add_token_to_blacklist(token)
    
    # Çıkış log kaydı
    db.add(AuditLog(
        user_id=token,
        action="logout",
        ip_address=request.client.host if request.client else None
    ))
    db.commit()
    
    return {"detail": "Başarıyla çıkış yapıldı"}

@router.post("/register", response_model=Token)
async def register_user(
    request: Request, 
    user_data: UserCreate,
    db: Session = Depends(get_db)
):
    """
    Yeni kullanıcı kaydı
    """
    # Email adresi kullanılıyor mu kontrol et
    db_user = get_user_by_email(db, user_data.email)
    if db_user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Email adresi zaten kullanılıyor"
        )
    
    # Yeni kullanıcı oluştur
    new_user = User(
        email=user_data.email,
        hashed_password=User.get_password_hash(user_data.password),
        full_name=user_data.full_name,
        role="user"  # Varsayılan olarak normal kullanıcı rolü
    )
    
    db.add(new_user)
    db.commit()
    db.refresh(new_user)
    
    # Kullanıcı oluşturma log kaydı
    db.add(AuditLog(
        user_id=new_user.id,
        action="register",
        details=f"Yeni kullanıcı kaydı: {new_user.email}",
        ip_address=request.client.host if request.client else None
    ))
    db.commit()
    
    # Token oluştur ve döndür
    access_token = create_access_token(
        subject=str(new_user.id),
        additional_data={"role": "user"}
    )
    
    return {"access_token": access_token, "token_type": "bearer"}

@router.post("/password-reset/request")
async def request_password_reset(
    request: Request,
    email_data: EmailOnly,
    db: Session = Depends(get_db)
):
    """
    Şifre sıfırlama isteği
    """
    # Kullanıcıyı bul
    user = get_user_by_email(db, email_data.email)
    if not user:
        # Kullanıcı yoksa bile başarılı döndür (güvenlik amaçlı)
        return {"detail": "Şifre sıfırlama talimatları email adresinize gönderildi"}
    
    # Gerçek uygulamada burada şifre sıfırlama email'i gönderme işlemi yapılır
    # Bu örnekte sadece log kaydı oluşturuyoruz
    db.add(AuditLog(
        user_id=user.id,
        action="password_reset_request",
        ip_address=request.client.host if request.client else None
    ))
    db.commit()
    
    return {"detail": "Şifre sıfırlama talimatları email adresinize gönderildi"}
EOF
    
    # user_routes.py oluştur
    log "${BLUE}📝 user_routes.py oluşturuluyor...${NC}"
    cat > routes/user_routes.py << 'EOF'
from fastapi import APIRouter, Depends, HTTPException, status, Request
from sqlalchemy.orm import Session
from pydantic import BaseModel
from typing import Optional, List

from database import get_db
from models.user import User
from models.audit import AuditLog
from security.token_guard import require_token_not_blacklisted
from auth.password import get_password_hash, verify_password

# Router oluştur
router = APIRouter(tags=["users"])

# Şema modelleri
class UserProfile(BaseModel):
    id: int
    email: str
    full_name: Optional[str] = None
    role: str
    
    class Config:
        orm_mode = True

class UserUpdateProfile(BaseModel):
    full_name: Optional[str] = None

class PasswordChange(BaseModel):
    current_password: str
    new_password: str

@router.get("/me", response_model=UserProfile)
async def get_current_user_profile(
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Mevcut kullanıcının profilini getir
    """
    user = db.query(User).filter(User.id == current_user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Kullanıcı bulunamadı"
        )
    
    return user

@router.put("/me", response_model=UserProfile)
async def update_user_profile(
    request: Request,
    profile_data: UserUpdateProfile,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Kullanıcı profilini güncelle
    """
    user = db.query(User).filter(User.id == current_user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Kullanıcı bulunamadı"
        )
    
    # Profil güncelleme
    if profile_data.full_name is not None:
        user.full_name = profile_data.full_name
    
    db.add(user)
    
    # Audit log
    db.add(AuditLog(
        user_id=user.id,
        action="profile_update",
        ip_address=request.client.host if request.client else None
    ))
    
    db.commit()
    db.refresh(user)
    
    return user

@router.post("/me/change-password")
async def change_password(
    request: Request,
    password_data: PasswordChange,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Kullanıcı şifresi değiştirme
    """
    user = db.query(User).filter(User.id == current_user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Kullanıcı bulunamadı"
        )
    
    # Mevcut şifreyi kontrol et
    if not verify_password(password_data.current_password, user.hashed_password):
        # Başarısız şifre değiştirme log kaydı
        db.add(AuditLog(
            user_id=user.id,
            action="password_change_failed",
            details="Mevcut şifre doğrulanamadı",
            ip_address=request.client.host if request.client else None
        ))
        db.commit()
        
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Mevcut şifre hatalı"
        )
    
    # Şifreyi güncelle
    user.hashed_password = get_password_hash(password_data.new_password)
    
    # Başarılı şifre değiştirme log kaydı
    db.add(AuditLog(
        user_id=user.id,
        action="password_changed",
        ip_address=request.client.host if request.client else None
    ))
    
    db.commit()
    
    return {"detail": "Şifre başarıyla değiştirildi"}
EOF
    
    # admin_routes.py oluştur
    log "${BLUE}📝 admin_routes.py oluşturuluyor...${NC}"
    cat > routes/admin_routes.py << 'EOF'
from fastapi import APIRouter, Depends, HTTPException, status, Request, Query
from sqlalchemy.orm import Session
from pydantic import BaseModel, EmailStr
from typing import Optional, List

from database import get_db
from models.user import User
from models.audit import AuditLog
from security.admin_guard import require_admin

# Router oluştur
router = APIRouter(tags=["admin"])

# Şema modelleri
class UserCreate(BaseModel):
    email: EmailStr
    password: str
    full_name: Optional[str] = None
    role: str = "user"

class UserUpdate(BaseModel):
    full_name: Optional[str] = None
    role: Optional[str] = None
    is_active: Optional[bool] = None

class UserResponse(BaseModel):
    id: int
    email: str
    full_name: Optional[str] = None
    role: str
    is_active: bool
    
    class Config:
        orm_mode = True

class AuditLogResponse(BaseModel):
    id: int
    user_id: Optional[int] = None
    action: str
    timestamp: str
    details: Optional[str] = None
    ip_address: Optional[str] = None
    
    class Config:
        orm_mode = True

@router.get("/users", response_model=List[UserResponse])
async def list_users(
    skip: int = 0,
    limit: int = 100,
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    Tüm kullanıcıları listele (sadece admin)
    """
    users = db.query(User).offset(skip).limit(limit).all()
    return users

@router.post("/users", response_model=UserResponse)
async def create_user(
    request: Request,
    user_data: UserCreate,
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    Yeni kullanıcı oluştur (sadece admin)
    """
    # Email adresi kullanılıyor mu kontrol et
    existing_user = db.query(User).filter(User.email == user_data.email).first()
    if existing_user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Email adresi zaten kullanılıyor"
        )
    
    # Yeni kullanıcı oluştur
    new_user = User(
        email=user_data.email,
        hashed_password=User.get_password_hash(user_data.password),
        full_name=user_data.full_name,
        role=user_data.role
    )
    
    db.add(new_user)
    
    # Admin tarafından kullanıcı oluşturma log kaydı
    admin_id = request.state.user_id if hasattr(request.state, 'user_id') else None
    db.add(AuditLog(
        user_id=admin_id,
        action="admin_create_user",
        details=f"Admin tarafından yeni kullanıcı oluşturuldu: {user_data.email}, Rol: {user_data.role}",
        ip_address=request.client.host if request.client else None
    ))
    
    db.commit()
    db.refresh(new_user)
    
    return new_user

@router.get("/users/{user_id}", response_model=UserResponse)
async def get_user(
    user_id: int,
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    Kullanıcı detaylarını getir (sadece admin)
    """
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Kullanıcı bulunamadı"
        )
    
    return user

@router.put("/users/{user_id}", response_model=UserResponse)
async def update_user(
    request: Request,
    user_id: int,
    user_data: UserUpdate,
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    Kullanıcıyı güncelle (sadece admin)
    """
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Kullanıcı bulunamadı"
        )
    
    # Verileri güncelle
    if user_data.full_name is not None:
        user.full_name = user_data.full_name
    
    if user_data.role is not None:
        user.role = user_data.role
    
    if user_data.is_active is not None:
        user.is_active = user_data.is_active
    
    db.add(user)
    
    # Audit log
    admin_id = request.state.user_id if hasattr(request.state, 'user_id') else None
    db.add(AuditLog(
        user_id=admin_id,
        action="admin_update_user",
        details=f"Admin tarafından kullanıcı güncellendi: ID {user_id}",
        ip_address=request.client.host if request.client else None
    ))
    
    db.commit()
    db.refresh(user)
    
    return user

@router.delete("/users/{user_id}")
async def delete_user(
    request: Request,
    user_id: int,
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    Kullanıcıyı sil (sadece admin)
    """
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Kullanıcı bulunamadı"
        )
    
    # Audit log
    admin_id = request.state.user_id if hasattr(request.state, 'user_id') else None
    db.add(AuditLog(
        user_id=admin_id,
        action="admin_delete_user",
        details=f"Admin tarafından kullanıcı silindi: {user.email}",
        ip_address=request.client.host if request.client else None
    ))
    
    # Kullanıcıyı sil
    db.delete(user)
    db.commit()
    
    return {"detail": "Kullanıcı başarıyla silindi"}

@router.get("/audit-logs", response_model=List[AuditLogResponse])
async def list_audit_logs(
    user_id: Optional[int] = None,
    action: Optional[str] = None,
    limit: int = Query(100, ge=1, le=1000),
    offset: int = Query(0, ge=0),
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    Audit loglarını listele (sadece admin)
    """
    query = db.query(AuditLog)
    
    # Filtreleme
    if user_id is not None:
        query = query.filter(AuditLog.user_id == user_id)
    
    if action is not None:
        query = query.filter(AuditLog.action == action)
    
    # Sıralama ve sayfalama
    logs = query.order_by(AuditLog.timestamp.desc()).offset(offset).limit(limit).all()
    
    return logs
EOF
    
    # test route'larını koşullu hale getir
    if [ -f "routes/test_routes.py" ]; then
        log "${BLUE}📝 test_routes.py güvenli hale getiriliyor...${NC}"
        cp routes/test_routes.py "backups/fix_${TIMESTAMP}/test_routes.py.bak"
        
        # Başına uyarı ekle
        cat > routes/test_routes.py << 'EOF'
"""
!!! UYARI !!!
Bu dosya sadece geliştirme ortamında kullanılmalıdır.
Üretim ortamında bu rotalar devre dışı bırakılmalıdır.

Bu rota dosyası, uygulama main.py içinde ENVIRONMENT != "production" 
koşuluyla kontrol edilecek ve sadece geliştirme ortamında etkinleştirilecektir.
"""

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from typing import Dict, Any

from database import get_db
from models.user import User

router = APIRouter()

@router.get("/info")
async def test_info():
    """
    API test bilgisi
    """
    return {
        "status": "Test modu aktif",
        "not": "!!! UYARI: Bu endpoint sadece geliştirme ortamında kullanılmalıdır !!!"
    }

EOF
        
        log "${BLUE}✓ test_routes.py güvenli hale getirildi${NC}"
    fi
    
    log "${GREEN}✅ Rotalar başarıyla düzeltildi${NC}"
}

# Main.py dosyasını düzeltme
fix_main() {
    step_log "MAIN.PY DOSYASI DÜZELTİLİYOR"
    
    log "${YELLOW}📄 main.py dosyası düzenleniyor...${NC}"
    
    cat > main.py << 'EOF'
import os
from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi.responses import JSONResponse
import time
import logging
from typing import List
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

# Güvenlik ayarları
from security.security_hardening import apply_security
apply_security(app)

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
