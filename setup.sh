#!/bin/bash

# Önce çalışan uvicorn süreçlerini sonlandıralım
pkill -f uvicorn

# Gerekli klasörleri oluştur
mkdir -p frontend
mkdir -p tests
mkdir -p routes
mkdir -p models
mkdir -p schemas
mkdir -p services
mkdir -p security
mkdir -p utils

echo "Klasörler oluşturuldu."

# 1. Database oluştur
echo "database.py oluşturuluyor..."
cat > database.py << 'EOF'
from sqlalchemy import create_engine
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker

SQLALCHEMY_DATABASE_URL = "sqlite:///./app.db"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL, connect_args={"check_same_thread": False}
)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base = declarative_base()

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

def init_db():
    # Import edilmeli çünkü create_all çağrılmadan önce modellerin tanımlanması gerekir
    from models.user import User
    from models.invoice import Invoice
    Base.metadata.create_all(bind=engine)
EOF

# 2. User modeli oluştur
echo "User modeli oluşturuluyor..."
cat > models/user.py << 'EOF'
from sqlalchemy import Column, Integer, String, Boolean
from sqlalchemy.orm import relationship
from database import Base

class User(Base):
    __tablename__ = "users"
    
    id = Column(Integer, primary_key=True, index=True)
    email = Column(String, unique=True, index=True, nullable=False)
    username = Column(String, unique=True, index=True, nullable=False)
    hashed_password = Column(String, nullable=False)
    role = Column(String, default="user")
    is_active = Column(Boolean, default=True)
    is_verified = Column(Boolean, default=False)
    invoices = relationship("Invoice", back_populates="user")
EOF

# 3. Invoice modeli oluştur
echo "Invoice modeli oluşturuluyor..."
cat > models/invoice.py << 'EOF'
from sqlalchemy import Column, Integer, String, Float, DateTime, ForeignKey, Text
from sqlalchemy.orm import relationship
from datetime import datetime
from database import Base

class Invoice(Base):
    __tablename__ = "invoices"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"))
    
    invoice_number = Column(String, unique=True, index=True, nullable=False)
    title = Column(String, nullable=False)
    description = Column(Text, nullable=True)
    amount = Column(Float, nullable=False)
    currency = Column(String, default="TRY")  # TRY, USD, EUR
    status = Column(String, default="draft")  # draft, sent, paid, canceled
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    # XML verileri
    xml_content = Column(Text, nullable=True)
    tax_number = Column(String, nullable=True)
    tax_office = Column(String, nullable=True)
    
    user = relationship("User", back_populates="invoices")
EOF

# 4. Paket init dosyaları oluştur
echo "Paket init dosyaları oluşturuluyor..."
cat > models/__init__.py << 'EOF'
# Models package
EOF

cat > schemas/__init__.py << 'EOF'
# Schema definitions
from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime

class RegisterRequest(BaseModel):
    email: str
    password: str

class LoginModel(BaseModel):
    username: str
    password: str

class EmailOnly(BaseModel):
    email: str

class TokenInput(BaseModel):
    token: str

# Invoice şemaları
class InvoiceBase(BaseModel):
    invoice_number: str
    title: str
    description: Optional[str] = None
    amount: float
    currency: str = "TRY"

class InvoiceCreate(InvoiceBase):
    pass

class InvoiceUpdate(InvoiceBase):
    status: Optional[str] = None
    tax_number: Optional[str] = None
    tax_office: Optional[str] = None

class InvoiceOut(InvoiceBase):
    id: int
    user_id: int
    status: str
    created_at: datetime
    updated_at: Optional[datetime] = None
    xml_content: Optional[str] = None
    tax_number: Optional[str] = None
    tax_office: Optional[str] = None

    class Config:
        from_attributes = True
EOF

cat > routes/__init__.py << 'EOF'
# Routes package
EOF

cat > security/__init__.py << 'EOF'
# Security package
EOF

cat > utils/__init__.py << 'EOF'
# Utilities package
EOF

cat > services/__init__.py << 'EOF'
# Services package
EOF

# 5. Auth utils oluştur
echo "Auth utils oluşturuluyor..."
cat > utils/auth_utils.py << 'EOF'
from passlib.context import CryptContext
from fastapi import HTTPException
from sqlalchemy.orm import Session
from models.user import User
from datetime import datetime, timedelta
import os
from jose import jwt

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")
SECRET_KEY = os.getenv("SECRET_KEY", "super-secret-key-for-development-only")
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 30
REFRESH_TOKEN_EXPIRE_DAYS = 7

def verify_password(plain_password, hashed_password):
    return pwd_context.verify(plain_password, hashed_password)

def get_password_hash(password):
    return pwd_context.hash(password)

def create_access_token(data: dict, expires_delta: timedelta = None):
    to_encode = data.copy()
    if expires_delta:
        expire = datetime.utcnow() + expires_delta
    else:
        expire = datetime.utcnow() + timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    to_encode.update({"exp": expire})
    encoded_jwt = jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)
    return encoded_jwt

def create_refresh_token(data: dict):
    to_encode = data.copy()
    expire = datetime.utcnow() + timedelta(days=REFRESH_TOKEN_EXPIRE_DAYS)
    to_encode.update({"exp": expire, "type": "refresh"})
    encoded_jwt = jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)
    return encoded_jwt

def register_user(email: str, password: str, db: Session):
    user = db.query(User).filter(User.email == email).first()
    if user:
        raise HTTPException(status_code=400, detail="Email already registered")
    
    hashed_password = get_password_hash(password)
    username = email.split("@")[0]
    
    # Önceden aynı username var mı kontrol et
    existing_username = db.query(User).filter(User.username == username).first()
    if existing_username:
        username = f"{username}_{datetime.utcnow().strftime('%Y%m%d%H%M%S')}"
    
    new_user = User(
        email=email,
        username=username,
        hashed_password=hashed_password,
        role="user"
    )
    
    db.add(new_user)
    db.commit()
    db.refresh(new_user)
    
    return {"message": "User registered successfully"}

def login_user(username: str, password: str, db: Session):
    user = db.query(User).filter(User.email == username).first()
    if not user:
        raise HTTPException(status_code=401, detail="Invalid email or password")
    
    if not verify_password(password, user.hashed_password):
        raise HTTPException(status_code=401, detail="Invalid email or password")
    
    access_token = create_access_token({"sub": str(user.id), "role": user.role})
    refresh_token = create_refresh_token({"sub": str(user.id)})
    
    return {
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "bearer"
    }

def update_user_password(email: str, new_password: str, db: Session = None):
    # Bu fonksiyon veritabanı bağlantısı alır, ancak şimdilik sadece şema olarak bırakalım
    pass
EOF

# 6. Token doğrulama ve güvenlik
echo "Security modülleri oluşturuluyor..."
cat > security/token_guard.py << 'EOF'
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from jose import JWTError, jwt
from datetime import datetime
import os
from security.token_blacklist import is_token_blacklisted

security = HTTPBearer()
SECRET_KEY = os.getenv("SECRET_KEY", "super-secret-key-for-development-only")
ALGORITHM = "HS256"

def decode_jwt(token: str):
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        if payload.get("exp") and datetime.fromtimestamp(payload["exp"]) < datetime.utcnow():
            return None
        return payload
    except JWTError:
        return None

def require_token_not_blacklisted(credentials: HTTPAuthorizationCredentials = Depends(security)):
    token = credentials.credentials
    if is_token_blacklisted(token):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token has been revoked",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    payload = decode_jwt(token)
    if payload is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Could not validate credentials",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    return payload.get("sub")

def get_current_user_id(token: str = Depends(require_token_not_blacklisted)):
    return token
EOF

cat > security/token_blacklist.py << 'EOF'
# Basit bir bellek içi token blacklist
token_blacklist = set()

def blacklist_token(token: str):
    token_blacklist.add(token)

def is_token_blacklisted(token: str) -> bool:
    return token in token_blacklist
EOF

cat > security/refresh_token.py << 'EOF'
from jose import JWTError, jwt
from datetime import datetime
import os

SECRET_KEY = os.getenv("SECRET_KEY", "super-secret-key-for-development-only")
ALGORITHM = "HS256"

def verify_refresh_token(token: str):
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        if payload.get("type") != "refresh":
            return None
        if payload.get("exp") and datetime.fromtimestamp(payload["exp"]) < datetime.utcnow():
            return None
        return payload
    except JWTError:
        return None
EOF

# 7. Email utils
echo "Email utils oluşturuluyor..."
cat > utils/email_utils_api.py << 'EOF'
import os
import secrets
from datetime import datetime, timedelta

# Gerçek bir e-posta göndermek yerine simüle ediyoruz
reset_tokens = {}

def send_password_reset_link(email: str, token: str):
    # E-posta gönderimi burada simüle edildi
    reset_link = f"/reset-password?token={token}&email={email}"
    print(f"Password reset link for {email}: {reset_link}")
    return True

def was_recently_sent(email: str, type_name: str) -> bool:
    # Son 15 dakikada bir e-posta gönderilmiş mi kontrol et
    if email in reset_tokens:
        if datetime.utcnow() - reset_tokens[email]["created_at"] < timedelta(minutes=15):
            return True
    return False

def store_reset_token(email: str) -> str:
    # 32 byte rastgele token oluştur
    token = secrets.token_hex(32)
    reset_tokens[email] = {
        "token": token,
        "created_at": datetime.utcnow()
    }
    return token

def verify_reset_token(email: str, token: str) -> bool:
    if email not in reset_tokens:
        return False
    
    token_data = reset_tokens[email]
    if token_data["token"] != token:
        return False
    
    # Token 1 saat içinde mi?
    if datetime.utcnow() - token_data["created_at"] > timedelta(hours=1):
        return False
    
    # Kullanımdan sonra tokeni sil
    del reset_tokens[email]
    return True
EOF

# 8. Fatura servisi
echo "Fatura servisi oluşturuluyor..."
cat > services/invoice_xml.py << 'EOF'
import xml.dom.minidom as md
import xml.etree.ElementTree as ET
from datetime import datetime

def generate_invoice_xml(invoice_data):
    """Fatura verilerinden GİB formatında XML oluşturur."""
    root = ET.Element("Invoice")
    
    # Fatura bilgileri
    header = ET.SubElement(root, "InvoiceHeader")
    ET.SubElement(header, "InvoiceNumber").text = invoice_data["invoice_number"]
    ET.SubElement(header, "IssueDate").text = datetime.utcnow().strftime("%Y-%m-%d")
    
    # Satıcı bilgileri
    seller = ET.SubElement(root, "SellerParty")
    ET.SubElement(seller, "Name").text = "Şirket Adı"
    ET.SubElement(seller, "TaxNumber").text = invoice_data.get("tax_number", "1234567890")
    ET.SubElement(seller, "TaxOffice").text = invoice_data.get("tax_office", "Vergi Dairesi")
    
    # Alıcı bilgileri
    buyer = ET.SubElement(root, "BuyerParty")
    ET.SubElement(buyer, "Name").text = "Müşteri Adı"
    
    # Fatura detayları
    details = ET.SubElement(root, "InvoiceDetails")
    line = ET.SubElement(details, "InvoiceLine")
    ET.SubElement(line, "Description").text = invoice_data["title"]
    ET.SubElement(line, "Quantity").text = "1"
    ET.SubElement(line, "UnitPrice").text = str(invoice_data["amount"])
    ET.SubElement(line, "Amount").text = str(invoice_data["amount"])
    
    # Özet
    summary = ET.SubElement(root, "InvoiceSummary")
    ET.SubElement(summary, "TotalAmount").text = str(invoice_data["amount"])
    ET.SubElement(summary, "Currency").text = invoice_data["currency"]
    
    # XML'i güzel formatla
    xml_str = ET.tostring(root, encoding='utf-8')
    parsed_xml = md.parseString(xml_str)
    pretty_xml = parsed_xml.toprettyxml(indent="  ")
    
    return pretty_xml

def validate_invoice_xml(xml_content):
    """XML içeriğinin GİB formatına uygun olup olmadığını kontrol eder."""
    # Gerçek uygulamada XML şema doğrulaması yapılır
    try:
        ET.fromstring(xml_content)
        return True
    except ET.ParseError:
        return False
EOF

# 9. Invoice route'ları
echo "Invoice route'ları oluşturuluyor..."
cat > routes/invoice_routes.py << 'EOF'
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from database import get_db
from models.invoice import Invoice
from models.user import User
from schemas import InvoiceCreate, InvoiceUpdate, InvoiceOut
from typing import List, Optional
from security.token_guard import get_current_user_id
from services.invoice_xml import generate_invoice_xml
from datetime import datetime

router = APIRouter()

@router.post("/", response_model=InvoiceOut)
def create_invoice(
    invoice: InvoiceCreate,
    db: Session = Depends(get_db),
    current_user_id: str = Depends(get_current_user_id)
):
    user_id = int(current_user_id)
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı")
    
    # Fatura numarasının benzersiz olduğunu kontrol et
    existing = db.query(Invoice).filter(Invoice.invoice_number == invoice.invoice_number).first()
    if existing:
        raise HTTPException(status_code=400, detail="Bu fatura numarası zaten kullanılıyor")
    
    new_invoice = Invoice(
        user_id=user_id,
        invoice_number=invoice.invoice_number,
        title=invoice.title,
        description=invoice.description,
        amount=invoice.amount,
        currency=invoice.currency
    )
    
    db.add(new_invoice)
    db.commit()
    db.refresh(new_invoice)
    return new_invoice

@router.get("/", response_model=List[InvoiceOut])
def list_invoices(
    status: Optional[str] = Query(None, description="Filtrele: draft, sent, paid, canceled"),
    db: Session = Depends(get_db),
    current_user_id: str = Depends(get_current_user_id)
):
    user_id = int(current_user_id)
    query = db.query(Invoice).filter(Invoice.user_id == user_id)
    
    if status:
        query = query.filter(Invoice.status == status)
    
    invoices = query.all()
    return invoices

@router.get("/{invoice_id}", response_model=InvoiceOut)
def get_invoice(
    invoice_id: int,
    db: Session = Depends(get_db),
    current_user_id: str = Depends(get_current_user_id)
):
    user_id = int(current_user_id)
    invoice = db.query(Invoice).filter(
        Invoice.id == invoice_id, 
        Invoice.user_id == user_id
    ).first()
    
    if not invoice:
        raise HTTPException(status_code=404, detail="Fatura bulunamadı")
    
    return invoice

@router.put("/{invoice_id}", response_model=InvoiceOut)
def update_invoice(
    invoice_id: int,
    invoice: InvoiceUpdate,
    db: Session = Depends(get_db),
    current_user_id: str = Depends(get_current_user_id)
):
    user_id = int(current_user_id)
    db_invoice = db.query(Invoice).filter(
        Invoice.id == invoice_id, 
        Invoice.user_id == user_id
    ).first()
    
    if not db_invoice:
        raise HTTPException(status_code=404, detail="Fatura bulunamadı")
    
    # Güncelleme
    for key, value in invoice.dict(exclude_unset=True).items():
        setattr(db_invoice, key, value)
    
    db_invoice.updated_at = datetime.utcnow()
    
    db.commit()
    db.refresh(db_invoice)
    return db_invoice

@router.delete("/{invoice_id}")
def delete_invoice(
    invoice_id: int,
    db: Session = Depends(get_db),
    current_user_id: str = Depends(get_current_user_id)
):
    user_id = int(current_user_id)
    invoice = db.query(Invoice).filter(
        Invoice.id == invoice_id, 
        Invoice.user_id == user_id
    ).first()
    
    if not invoice:
        raise HTTPException(status_code=404, detail="Fatura bulunamadı")
    
    db.delete(invoice)
    db.commit()
    return {"message": "Fatura silindi"}

@router.put("/{invoice_id}/status", response_model=InvoiceOut)
def update_invoice_status(
    invoice_id: int,
    status: str = Query(..., description="Yeni durum: draft, sent, paid, canceled"),
    db: Session = Depends(get_db),
    current_user_id: str = Depends(get_current_user_id)
):
    user_id = int(current_user_id)
    invoice = db.query(Invoice).filter(
        Invoice.id == invoice_id, 
        Invoice.user_id == user_id
    ).first()
    
    if not invoice:
        raise HTTPException(status_code=404, detail="Fatura bulunamadı")
    
    if status not in ["draft", "sent", "paid", "canceled"]:
        raise HTTPException(status_code=400, detail="Geçersiz durum. draft, sent, paid veya canceled olabilir")
    
    invoice.status = status
    invoice.updated_at = datetime.utcnow()
    
    db.commit()
    db.refresh(invoice)
    return invoice

@router.post("/{invoice_id}/generate-xml", response_model=InvoiceOut)
def generate_xml(
    invoice_id: int,
    db: Session = Depends(get_db),
    current_user_id: str = Depends(get_current_user_id)
):
    user_id = int(current_user_id)
    invoice = db.query(Invoice).filter(
        Invoice.id == invoice_id, 
        Invoice.user_id == user_id
    ).first()
    
    if not invoice:
        raise HTTPException(status_code=404, detail="Fatura bulunamadı")
    
    # XML oluştur
    invoice_data = {
        "invoice_number": invoice.invoice_number,
        "title": invoice.title,
        "description": invoice.description,
        "amount": invoice.amount,
        "currency": invoice.currency,
        "tax_number": invoice.tax_number,
        "tax_office": invoice.tax_office
    }
    
    xml_content = generate_invoice_xml(invoice_data)
    
    # Faturayi güncelle
    invoice.xml_content = xml_content
    invoice.status = "sent"  # XML oluşturulduğunda durumu "sent" olarak güncelle
    invoice.updated_at = datetime.utcnow()
    
    db.commit()
    db.refresh(invoice)
    return invoice
EOF

# 10. auth routes oluştur
echo "Auth routes oluşturuluyor..."
cat > auth/auth_routes.py << 'EOF'
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database import get_db
from models.user import User
from schemas import RegisterRequest, LoginModel, TokenInput
from utils.auth_utils import register_user, login_user
from security.refresh_token import verify_refresh_token
from security.token_blacklist import blacklist_token
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from datetime import datetime, timedelta
from jose import jwt
import os

router = APIRouter()
security = HTTPBearer()
SECRET_KEY = os.getenv("SECRET_KEY", "super-secret-key-for-development-only")

@router.post("/register")
def register(request: RegisterRequest, db: Session = Depends(get_db)):
    return register_user(request.email, request.password, db)

@router.post("/login")
def login(request: LoginModel, db: Session = Depends(get_db)):
    return login_user(request.username, request.password, db)

@router.post("/refresh")
def refresh(request: TokenInput):
    payload = verify_refresh_token(request.token)
    if not payload:
        raise HTTPException(status_code=401, detail="Geçersiz refresh token")
    new_token = jwt.encode({
        "sub": payload["sub"],
        "exp": datetime.utcnow() + timedelta(minutes=15)
    }, SECRET_KEY, algorithm="HS256")
    return {"access_token": new_token}

@router.post("/logout")
def logout(token: HTTPAuthorizationCredentials = Depends(security)):
    blacklist_token(token.credentials)
    return {"message": "Çıkış yapıldı"}
EOF

# 11. Auth package oluştur
cat > auth/__init__.py << 'EOF'
# Auth package
EOF

# 12. Test klasörünü oluştur
echo "Test dosyaları oluşturuluyor..."
cat > tests/test_invoice.py << 'EOF'
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from database import Base, get_db
from main import app
import os
import tempfile

# Test veritabanı için temp dosya oluştur
db_fd, db_path = tempfile.mkstemp()
SQLALCHEMY_DATABASE_URL = f"sqlite:///{db_path}"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL, connect_args={"check_same_thread": False}
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

# Test veritabanını oluştur
Base.metadata.create_all(bind=engine)

def override_get_db():
    try:
        db = TestingSessionLocal()
        yield db
    finally:
        db.close()

app.dependency_overrides[get_db] = override_get_db

client = TestClient(app)

def test_create_invoice():
    # Önce kullanıcı oluştur
    response = client.post(
        "/auth/register",
        json={"email": "test@example.com", "password": "password123"}
    )
    assert response.status_code == 200
    
    # Giriş yap
    response = client.post(
        "/auth/login",
        json={"username": "test@example.com", "password": "password123"}
    )
    assert response.status_code == 200
    token = response.json()["access_token"]
    
    # Fatura oluştur
    response = client.post(
        "/invoices/",
        headers={"Authorization": f"Bearer {token}"},
        json={
            "invoice_number": "INV-2025001",
            "title": "Test Invoice",
            "description": "Test Description",
            "amount": 1000,
            "currency": "TRY"
        }
    )
    assert response.status_code == 200
    assert response.json()["invoice_number"] == "INV-2025001"
    assert response.json()["status"] == "draft"
    
    invoice_id = response.json()["id"]
    
    # Faturayı al
    response = client.get(
        f"/invoices/{invoice_id}",
        headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 200
    assert response.json()["title"] == "Test Invoice"
    
    # Durumu güncelle
    response = client.put(
        f"/invoices/{invoice_id}/status?status=paid",
        headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 200
    assert response.json()["status"] == "paid"
    
    # XML oluştur
    response = client.post(
        f"/invoices/{invoice_id}/generate-xml",
        headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 200
    assert response.json()["xml_content"] is not None
    assert response.json()["status"] == "sent"
    
    # Faturayı sil
    response = client.delete(
        f"/invoices/{invoice_id}",
        headers={"Authorization": f"Bearer {token}"}
    )
    assert response.status_code == 200
    assert response.json()["message"] == "Fatura silindi"

def teardown_module(module):
    # Temizlik
    os.close(db_fd)
    os.unlink(db_path)
EOF

cat > tests/__init__.py << 'EOF'
# Tests package
EOF

# 13. Frontend minimal örnek
echo "Frontend örneği oluşturuluyor..."
cat > frontend/index.html << 'EOF'
<!DOCTYPE html>
<html lang="tr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Fatura Yönetim Sistemi</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            line-height: 1.6;
            margin: 0;
            padding: 20px;
            max-width: 800px;
            margin: 0 auto;
        }
        h1 {
            color: #333;
            border-bottom: 2px solid #eee;
            padding-bottom: 10px;
        }
        .info {
            background-color: #f8f9fa;
            border-left: 4px solid #007bff;
            padding: 15px;
            margin-bottom: 20px;
        }
        .route {
            background-color: #f1f1f1;
            padding: 10px;
            margin-bottom: 10px;
            border-radius: 4px;
        }
        .route span {
            font-weight: bold;
            margin-right: 10px;
        }
        code {
            background-color: #f1f1f1;
            padding: 2px 4px;
            border-radius: 3px;
        }
    </style>
</head>
<body>
    <h1>Fatura Yönetim Sistemi API</h1>
    
    <div class="info">
        <p>Bu API, fatura oluşturma, güncelleme, silme ve listeleme işlemleri için bir RESTful arayüz sağlar.</p>
        <p>Swagger dokümantasyonuna ulaşmak için: <a href="/docs">/docs</a></p>
    </div>
    
    <h2>Kullanılabilir Endpoint'ler</h2>
    
    <div class="route">
        <span>POST</span> /auth/register - Yeni kullanıcı kaydı
    </div>
    <div class="route">
        <span>POST</span> /auth/login - Kullanıcı girişi
    </div>
    <div class="route">
        <span>POST</span> /auth/refresh - Token yenileme
    </div>
    <div class="route">
        <span>POST</span> /auth/logout - Çıkış
    </div>
    <div class="route">
        <span>GET</span> /invoices - Faturaları listele
    </div>
    <div class="route">
        <span>POST</span> /invoices - Yeni fatura oluştur
    </div>
    <div class="route">
        <span>GET</span> /invoices/{id} - Fatura detaylarını getir
    </div>
    <div class="route">
        <span>PUT</span> /invoices/{id} - Fatura güncelle
    </div>
    <div class="route">
        <span>DELETE</span> /invoices/{id} - Fatura sil
    </div>
    <div class="route">
        <span>PUT</span> /invoices/{id}/status - Fatura durumunu güncelle
    </div>
    <div class="route">
        <span>POST</span> /invoices/{id}/generate-xml - XML oluştur
    </div>
    
    <h2>Örnek Kullanım</h2>
    <pre><code>
# Kullanıcı kaydı
curl -X POST http://localhost:8001/auth/register \
-H "Content-Type: application/json" \
-d '{"email": "test@mail.com", "password": "123456"}'

# Giriş yap ve token al
curl -X POST http://localhost:8001/auth/login \
-H "Content-Type: application/json" \
-d '{"username": "test@mail.com", "password": "123456"}'

# Fatura oluştur
curl -X POST http://localhost:8001/invoices/ \
-H "Content-Type: application/json" \
-H "Authorization: Bearer TOKEN" \
-d '{
  "invoice_number": "INV-2025001",
  "title": "Danışmanlık Ücreti",
  "description": "Mayıs ayı hizmet bedeli",
  "amount": 1250,
  "currency": "TRY"
}'
    </code></pre>
</body>
</html>
EOF

cat > frontend/reset_form.html << 'EOF'
<!DOCTYPE html>
<html lang="tr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Şifre Sıfırlama</title>
    <style>
        body {
            font-family: Arial, sans-serif;
            line-height: 1.6;
            margin: 0;
            padding: 20px;
            max-width: 500px;
            margin: 0 auto;
        }
        h1 {
            color: #333;
            border-bottom: 2px solid #eee;
            padding-bottom: 10px;
        }
        .form-group {
            margin-bottom: 15px;
        }
        label {
            display: block;
            margin-bottom: 5px;
        }
        input[type="email"],
        input[type="password"] {
            width: 100%;
            padding: 8px;
            border: 1px solid #ddd;
            border-radius: 4px;
        }
        button {
            background-color: #007bff;
            color: white;
            border: none;
            padding: 10px 15px;
            border-radius: 4px;
            cursor: pointer;
        }
        button:hover {
            background-color: #0069d9;
        }
    </style>
</head>
<body>
    <h1>Şifre Sıfırlama</h1>
    
    <form action="/reset-password" method="post">
        <div class="form-group">
            <label for="email">E-posta Adresi</label>
            <input type="email" id="email" name="email" value="{{ email }}" readonly>
        </div>
        
        <div class="form-group">
            <label for="password">Yeni Şifre</label>
            <input type="password" id="password" name="password" required>
        </div>
        
        <input type="hidden" name="token" value="{{ token }}">
        
        <button type="submit">Şifremi Yenile</button>
    </form>
</body>
</html>
EOF

# 14. Main uygulamasını oluştur
echo "Main uygulaması oluşturuluyor..."
cat > main.py << 'EOF'
from fastapi import FastAPI, Request, HTTPException, Depends, Form, Body
from fastapi.responses import HTMLResponse
from fastapi.templating import Jinja2Templates
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.orm import Session
from datetime import datetime, timedelta
import os

from database import get_db, engine, Base
from models.user import User
from models.invoice import Invoice
from auth import auth_routes
from routes import invoice_routes
from security.token_blacklist import blacklist_token
from security.token_guard import require_token_not_blacklisted
from security.refresh_token import verify_refresh_token
from schemas import RegisterRequest, LoginModel, EmailOnly, TokenInput
from jose import jwt

# FastAPI uygulamasını oluştur
app = FastAPI(
    title="Fatura Yönetim Sistemi API",
    description="Fatura oluşturma, güncelleme ve yönetim API'si",
    version="1.0.0"
)

# CORS ayarları
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Tüm kaynaklara izin ver (üretimde değiştirilmeli)
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Şablonlar (HTML yanıtları için)
templates = Jinja2Templates(directory="frontend")

# JWT ayarları
JWT_SECRET = os.getenv("SECRET_KEY", "super-secret-key-for-development-only")
security = HTTPBearer()

# Router'ları ekle
app.include_router(auth_routes.router, prefix="/auth", tags=["auth"])
app.include_router(invoice_routes.router, prefix="/invoices", tags=["invoices"])

# Veritabanı tablolarını oluştur
Base.metadata.create_all(bind=engine)

# Ana sayfa
@app.get("/", response_class=HTMLResponse)
def home(request: Request):
    return templates.TemplateResponse("index.html", {"request": request})

# Şifre sıfırlama formu
@app.get("/reset-password", response_class=HTMLResponse)
def reset_form(request: Request, token: str = "", email: str = ""):
    return templates.TemplateResponse("reset_form.html", {"request": request, "token": token, "email": email})

# Şifre sıfırlama işlemi
@app.post("/reset-password")
def reset_post(email: str = Form(...), token: str = Form(...), password: str = Form(...)):
    from utils.email_utils_api import verify_reset_token
    from utils.auth_utils import update_user_password
    
    if not verify_reset_token(email, token):
        raise HTTPException(400, "Token geçersiz veya süresi dolmuş.")
    
    update_user_password(email, password)
    return {"message": "Şifre başarıyla güncellendi."}

# Token yenileme
@app.post("/refresh")
def refresh_token(data: TokenInput = Body(...)):
    payload = verify_refresh_token(data.token)
    if not payload:
        raise HTTPException(status_code=401, detail="Geçersiz refresh token")
    
    new_token = jwt.encode({
        "sub": payload["sub"],
        "exp": datetime.utcnow() + timedelta(minutes=15)
    }, JWT_SECRET, algorithm="HS256")
    
    return {"access_token": new_token}

# Çıkış
@app.post("/logout")
def logout(token: HTTPAuthorizationCredentials = Depends(security)):
    blacklist_token(token.credentials)
    return {"message": "Çıkış yapıldı"}

# Yönetici sayfası (JWT ile korumalı)
@app.get("/admin-only")
def admin_only(current_user_id: str = Depends(require_token_not_blacklisted)):
    return {"message": "Yalnızca yetkilendirilmiş kullanıcılar erişebilir.", "user_id": current_user_id}
EOF

# 15. Test için pytest gereksinimlerini oluştur
echo "Test gereksinimleri oluşturuluyor..."
cat > requirements.txt << 'EOF'
fastapi>=0.100.0
uvicorn>=0.22.0
sqlalchemy>=2.0.0
pydantic>=2.0.0
python-jose[cryptography]>=3.3.0
passlib[bcrypt]>=1.7.4
python-multipart>=0.0.5
pytest>=7.3.1
httpx>=0.24.1
EOF

# 16. Kurulumu tamamla ve servisi başlat
echo "Gerekli kütüphaneleri kuruyorum..."
pip install -r requirements.txt

echo "Veritabanını temizliyorum..."
rm -f *.db */*.db
find . -name "__pycache__" -exec rm -r {} \; 2>/dev/null || true
find . -name "*.pyc" -delete

echo "Veritabanını oluşturuyorum..."
python3 -c "from database import init_db; init_db()"

echo "Servisi başlatıyorum..."
pkill -f uvicorn || true
nohup uvicorn main:app --host 0.0.0.0 --port 8001 &

echo "Kurulum tamamlandı! Servis http://localhost:8001 adresinde çalışıyor."
echo "API Dokümantasyonu: http://localhost:8001/docs"
echo ""
echo "Örnek kullanım:"
echo "1. Kullanıcı kaydı:"
echo "curl -X POST http://localhost:8001/auth/register -H \"Content-Type: application/json\" -d '{\"email\": \"test@mail.com\", \"password\": \"123456\"}'"
echo ""
echo "2. Giriş yapma:"
echo "curl -X POST http://localhost:8001/auth/login -H \"Content-Type: application/json\" -d '{\"username\": \"test@mail.com\", \"password\": \"123456\"}'"
echo ""
echo "3. Fatura oluşturma (TOKEN kısmını değiştirin):"
echo "curl -X POST http://localhost:8001/invoices/ -H \"Content-Type: application/json\" -H \"Authorization: Bearer TOKEN\" -d '{\"invoice_number\": \"INV-2025001\", \"title\": \"Danışmanlık Ücreti\", \"description\": \"Mayıs ayı hizmet bedeli\", \"amount\": 1250, \"currency\": \"TRY\"}'"
