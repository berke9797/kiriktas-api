#!/bin/bash
# KDV İadesi Modülü - Gün 1 Kurulum
# Bu dosyayı çalıştırmak için: chmod +x kdv_gun1_kurulum.sh && ./kdv_gun1_kurulum.sh

# Ana proje dizini
PROJECT_DIR=$(pwd)

# Yedekleme fonksiyonu
function backup_file() {
    if [ -f "$1" ]; then
        cp "$1" "$1.bak.$(date +%Y%m%d_%H%M%S)"
        echo "✅ $1 dosyası yedeklendi"
    fi
}

echo "🚀 KDV İadesi Modülü - Gün 1: Veri Modelleri Oluşturuluyor..."

# models/ dizininizi kontrol edin
if [ ! -d "models" ]; then
    mkdir -p models
    echo "models/ dizini oluşturuldu"
fi

# taxrefund.py - KDV İadesi veri modeli
echo "📄 models/taxrefund.py oluşturuluyor..."
cat > models/taxrefund.py << 'EOL'
from sqlalchemy import Column, Integer, String, Float, ForeignKey, DateTime, Enum, Boolean, Table
from sqlalchemy.orm import relationship
from database import Base
from datetime import datetime
import enum
import uuid

class RefundStatus(str, enum.Enum):
    DRAFT = "draft"
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"
    COMPLETED = "completed"

class RefundType(str, enum.Enum):
    FULL = "full"
    PARTIAL = "partial"

class DocumentType(str, enum.Enum):
    TAX_RETURN = "tax_return"
    APPLICATION_FORM = "application_form"
    INVOICE_LIST = "invoice_list"
    PAYMENT_PROOF = "payment_proof"
    OTHER = "other"

class TaxRefundRequest(Base):
    __tablename__ = "tax_refund_requests"

    id = Column(Integer, primary_key=True, index=True)
    customer_id = Column(Integer, ForeignKey("customers.id"), nullable=False)
    reference_number = Column(String, unique=True, index=True, nullable=False)
    tax_period_start = Column(DateTime, nullable=False)
    tax_period_end = Column(DateTime, nullable=False)
    total_refund_amount = Column(Float, nullable=False)
    status = Column(String, default=RefundStatus.DRAFT)
    submission_date = Column(DateTime, nullable=True)
    approval_date = Column(DateTime, nullable=True)
    rejection_reason = Column(String, nullable=True)
    completion_date = Column(DateTime, nullable=True)
    notes = Column(String, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    # İlişkiler
    customer = relationship("Customer", back_populates="tax_refund_requests")
    included_invoices = relationship("TaxRefundInvoice", back_populates="refund_request", cascade="all, delete-orphan")
    documents = relationship("TaxRefundDocument", back_populates="refund_request", cascade="all, delete-orphan")
    steps = relationship("TaxRefundStep", back_populates="refund_request", cascade="all, delete-orphan")

    @staticmethod
    def generate_reference_number(customer_id):
        """Benzersiz bir referans numarası oluşturur"""
        today = datetime.utcnow().strftime("%Y%m%d")
        unique_id = uuid.uuid4().hex[:6].upper()
        return f"KDV-{today}-{customer_id}-{unique_id}"

class TaxRefundInvoice(Base):
    __tablename__ = "tax_refund_invoices"

    id = Column(Integer, primary_key=True, index=True)
    refund_request_id = Column(Integer, ForeignKey("tax_refund_requests.id", ondelete="CASCADE"), nullable=False)
    invoice_id = Column(Integer, ForeignKey("invoices.id"), nullable=False)
    refund_type = Column(String, default=RefundType.FULL)
    refund_amount = Column(Float, nullable=False)
    is_verified = Column(Boolean, default=False)
    verification_date = Column(DateTime, nullable=True)
    notes = Column(String, nullable=True)
    
    # İlişkiler
    refund_request = relationship("TaxRefundRequest", back_populates="included_invoices")
    invoice = relationship("Invoice")

class TaxRefundDocument(Base):
    __tablename__ = "tax_refund_documents"

    id = Column(Integer, primary_key=True, index=True)
    refund_request_id = Column(Integer, ForeignKey("tax_refund_requests.id", ondelete="CASCADE"), nullable=False)
    document_type = Column(String, nullable=False)
    document_id = Column(Integer, ForeignKey("documents.id"), nullable=False)
    upload_date = Column(DateTime, default=datetime.utcnow)
    is_required = Column(Boolean, default=True)
    
    # İlişkiler
    refund_request = relationship("TaxRefundRequest", back_populates="documents")
    document = relationship("Document")

class TaxRefundStep(Base):
    __tablename__ = "tax_refund_steps"

    id = Column(Integer, primary_key=True, index=True)
    refund_request_id = Column(Integer, ForeignKey("tax_refund_requests.id", ondelete="CASCADE"), nullable=False)
    step_name = Column(String, nullable=False)
    step_order = Column(Integer, nullable=False)
    is_completed = Column(Boolean, default=False)
    completion_date = Column(DateTime, nullable=True)
    deadline_date = Column(DateTime, nullable=True)
    assigned_user_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    notes = Column(String, nullable=True)
    
    # İlişkiler
    refund_request = relationship("TaxRefundRequest", back_populates="steps")
    assigned_user = relationship("User")
EOL

# Customer modelini güncelleme (ilişki ekleyerek)
echo "📄 Customer modeli kontrol ediliyor ve güncelleniyor..."
if [ -f "models/customer.py" ]; then
    backup_file "models/customer.py"
    
    # Customer sınıfındaki en son kapanış parantezini bul
    # ve ondan önce tax_refund_requests ilişkisini ekle
    TEMP_FILE=$(mktemp)
    awk '{
        print $0;
        if ($0 ~ /class Customer\(Base\):/) {
            in_customer_class = 1;
        }
        if (in_customer_class && $0 ~ /^[ ]*$/) {
            in_customer_class = 0;
            print "    tax_refund_requests = relationship(\"TaxRefundRequest\", back_populates=\"customer\")";
        }
    }' models/customer.py > "$TEMP_FILE"
    
    # Sadece eğer başarılı olursa dosyayı değiştir
    if [ -s "$TEMP_FILE" ]; then
        cp "$TEMP_FILE" models/customer.py
        echo "✅ Customer modeline tax_refund_requests ilişkisi eklendi"
    else
        echo "⚠️ Customer modelini güncellerken hata oluştu"
    fi
    rm -f "$TEMP_FILE"
else
    echo "❌ models/customer.py bulunamadı, lütfen önce müşteri modelinizi oluşturun"
fi

# Belge modeli oluşturma (eğer yoksa)
if [ ! -f "models/document.py" ]; then
    echo "📄 models/document.py oluşturuluyor..."
    cat > models/document.py << 'EOL'
from sqlalchemy import Column, Integer, String, DateTime, ForeignKey
from sqlalchemy.orm import relationship
from database import Base
from datetime import datetime

class Document(Base):
    __tablename__ = "documents"

    id = Column(Integer, primary_key=True, index=True)
    filename = Column(String, nullable=False)
    original_filename = Column(String, nullable=False)
    path = Column(String, nullable=False)
    mime_type = Column(String, nullable=False)
    size = Column(Integer, nullable=False)  # Bayt cinsinden
    entity_type = Column(String, nullable=False)
    entity_id = Column(Integer, nullable=False)
    upload_date = Column(DateTime, default=datetime.utcnow)
    uploaded_by = Column(Integer, ForeignKey("users.id"))
    
    # İlişkiler
    uploader = relationship("User")
EOL
    echo "✅ Document modeli oluşturuldu"
else
    echo "⚠️ Document modeli zaten var, güncellenmiyor"
fi

# Şemaları oluşturma - schemas/taxrefund.py
if [ ! -d "schemas" ]; then
    mkdir -p schemas
    echo "schemas/ dizini oluşturuldu"
fi

echo "📄 schemas/taxrefund.py oluşturuluyor..."
cat > schemas/taxrefund.py << 'EOL'
from pydantic import BaseModel, validator
from typing import List, Optional, Union
from datetime import datetime
from enum import Enum

# Enum sınıfları
class RefundStatus(str, Enum):
    DRAFT = "draft"
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"
    COMPLETED = "completed"

class RefundType(str, Enum):
    FULL = "full"
    PARTIAL = "partial"

class DocumentType(str, Enum):
    TAX_RETURN = "tax_return"
    APPLICATION_FORM = "application_form"
    INVOICE_LIST = "invoice_list"
    PAYMENT_PROOF = "payment_proof"
    OTHER = "other"

# Temel şemalar
class TaxRefundInvoiceBase(BaseModel):
    invoice_id: int
    refund_type: RefundType = RefundType.FULL
    notes: Optional[str] = None

class TaxRefundInvoiceCreate(TaxRefundInvoiceBase):
    pass

class TaxRefundDocumentBase(BaseModel):
    document_id: int
    document_type: DocumentType
    is_required: bool = True

class TaxRefundDocumentCreate(TaxRefundDocumentBase):
    pass

class TaxRefundStepBase(BaseModel):
    step_name: str
    step_order: int
    deadline_date: Optional[datetime] = None
    assigned_user_id: Optional[int] = None
    notes: Optional[str] = None

class TaxRefundStepCreate(TaxRefundStepBase):
    pass

# Temel KDV iadesi şeması
class TaxRefundRequestBase(BaseModel):
    customer_id: int
    tax_period_start: datetime
    tax_period_end: datetime
    notes: Optional[str] = None

class TaxRefundRequestCreate(TaxRefundRequestBase):
    invoices: List[TaxRefundInvoiceCreate]

class TaxRefundRequestUpdate(BaseModel):
    notes: Optional[str] = None
    status: Optional[RefundStatus] = None
    rejection_reason: Optional[str] = None

# Çıktı şemaları
class TaxRefundInvoiceOut(TaxRefundInvoiceBase):
    id: int
    refund_request_id: int
    refund_amount: float
    is_verified: bool
    verification_date: Optional[datetime]
    
    class Config:
        orm_mode = True

class TaxRefundDocumentOut(TaxRefundDocumentBase):
    id: int
    refund_request_id: int
    upload_date: datetime
    
    class Config:
        orm_mode = True

class TaxRefundStepOut(TaxRefundStepBase):
    id: int
    refund_request_id: int
    is_completed: bool
    completion_date: Optional[datetime]
    
    class Config:
        orm_mode = True

class TaxRefundRequestOut(TaxRefundRequestBase):
    id: int
    reference_number: str
    total_refund_amount: float
    status: RefundStatus
    submission_date: Optional[datetime]
    approval_date: Optional[datetime]
    rejection_reason: Optional[str]
    completion_date: Optional[datetime]
    created_at: datetime
    updated_at: datetime
    
    class Config:
        orm_mode = True

class TaxRefundRequestDetailOut(TaxRefundRequestOut):
    included_invoices: List[TaxRefundInvoiceOut] = []
    documents: List[TaxRefundDocumentOut] = []
    steps: List[TaxRefundStepOut] = []
    
    class Config:
        orm_mode = True
EOL

# Veritabanı şemalarını güncelleyin
echo "📄 database.py kontrol ediliyor ve güncelleniyor..."
if [ -f "database.py" ]; then
    backup_file "database.py"
    
    # init_db fonksiyonuna yeni modelleri ekleyin
    # NOT: Bu sadece bir örnek yaklaşımdır, sizin database.py dosyanız farklı olabilir
    if grep -q "def init_db" "database.py"; then
        # init_db fonksiyonunda import bölümünü bul ve modelleri ekle
        TEMP_FILE=$(mktemp)
        awk '{
            print $0;
            if ($0 ~ /def init_db/,/import/) {
                if ($0 ~ /from models/ && !added) {
                    added = 1;
                    print "    from models.taxrefund import TaxRefundRequest, TaxRefundInvoice, TaxRefundDocument, TaxRefundStep";
                    print "    from models.document import Document";
                }
            }
        }' database.py > "$TEMP_FILE"
        
        # Sadece eğer başarılı olursa dosyayı değiştir
        if [ -s "$TEMP_FILE" ]; then
            cp "$TEMP_FILE" database.py
            echo "✅ database.py içindeki init_db fonksiyonuna yeni modeller eklendi"
        else
            echo "⚠️ database.py güncellerken hata oluştu"
        fi
        rm -f "$TEMP_FILE"
    else
        echo "⚠️ database.py içinde init_db fonksiyonu bulunamadı, lütfen manuel olarak modelleri ekleyin"
    fi
else
    echo "❌ database.py bulunamadı, lütfen veritabanı yapılandırmanızı kontrol edin"
fi

# Veritabanını oluşturmak için test betiği
echo "📄 test_taxrefund_models.py oluşturuluyor..."
mkdir -p tests

cat > tests/test_taxrefund_models.py << 'EOL'
import pytest
from sqlalchemy.orm import Session
from datetime import datetime, timedelta

from models.taxrefund import TaxRefundRequest, TaxRefundInvoice, TaxRefundDocument, TaxRefundStep
from models.customer import Customer
from models.invoice import Invoice
from database import engine, Base, get_db

def test_create_tax_refund_models():
    # Modellerin başarıyla oluşturulduğunu doğrulayın
    try:
        Base.metadata.create_all(bind=engine)
        print("✅ KDV iadesi tabloları başarıyla oluşturuldu!")
    except Exception as e:
        print(f"❌ KDV iadesi tabloları oluşturulurken hata: {e}")
        raise

def test_tax_refund_relationships():
    # İlişkilerin doğru çalıştığını test edin
    # NOT: Bu test, veritabanında test verileri oluşturacaktır
    
    db = next(get_db())
    
    try:
        # Test müşterisi oluştur
        customer = Customer(
            name="Test Müşteri",
            tax_id="1234567890",
            email="test@example.com"
        )
        db.add(customer)
        db.flush()
        
        # Test faturası oluştur
        invoice = Invoice(
            customer_id=customer.id,
            invoice_number="TEST-INV-001",
            issue_date=datetime.utcnow() - timedelta(days=15),
            due_date=datetime.utcnow() + timedelta(days=15),
            total_amount=1000.0
        )
        db.add(invoice)
        db.flush()
        
        # KDV iadesi isteği oluştur
        refund_request = TaxRefundRequest(
            customer_id=customer.id,
            reference_number=TaxRefundRequest.generate_reference_number(customer.id),
            tax_period_start=datetime.utcnow() - timedelta(days=30),
            tax_period_end=datetime.utcnow(),
            total_refund_amount=180.0,
            status="draft"
        )
        db.add(refund_request)
        db.flush()
        
        # KDV iadesi faturası oluştur
        refund_invoice = TaxRefundInvoice(
            refund_request_id=refund_request.id,
            invoice_id=invoice.id,
            refund_type="full",
            refund_amount=180.0
        )
        db.add(refund_invoice)
        
        # KDV iadesi adımı oluştur
        refund_step = TaxRefundStep(
            refund_request_id=refund_request.id,
            step_name="Faturaların doğrulanması",
            step_order=1,
            is_completed=False
        )
        db.add(refund_step)
        db.commit()
        
        print("✅ KDV iadesi test verileri başarıyla oluşturuldu!")
        
        # Temizlik (test verilerini silmek için)
        db.delete(refund_request)  # Cascade sayesinde ilişkili kayıtlar da silinecek
        db.delete(invoice)
        db.delete(customer)
        db.commit()
        
    except Exception as e:
        db.rollback()
        print(f"❌ KDV iadesi test verileri oluşturulurken hata: {e}")
        raise
    finally:
        db.close()

# Testleri çalıştırın (eğer bu dosya doğrudan çalıştırılırsa)
if __name__ == "__main__":
    test_create_tax_refund_models()
    test_tax_refund_relationships()
EOL

echo "📝 utils/taxrefund_utils.py oluşturuluyor..."
mkdir -p utils

cat > utils/taxrefund_utils.py << 'EOL'
from datetime import datetime, timedelta
from models.taxrefund import TaxRefundStep

def setup_standard_steps(refund_request_id, db_session):
    """
    KDV iadesi için standart adımları oluşturur
    
    Args:
        refund_request_id: KDV iadesi isteği ID'si
        db_session: Veritabanı oturumu
    """
    standard_steps = [
        {"name": "Faturaların doğrulanması", "order": 1, "days": 3},
        {"name": "Belgelerin hazırlanması", "order": 2, "days": 5},
        {"name": "Başvuru formunun doldurulması", "order": 3, "days": 2},
        {"name": "Vergi dairesine başvuru", "order": 4, "days": 10},
        {"name": "İade takibi", "order": 5, "days": 15}
    ]
    
    for step in standard_steps:
        db_step = TaxRefundStep(
            refund_request_id=refund_request_id,
            step_name=step["name"],
            step_order=step["order"],
            is_completed=False,
            deadline_date=datetime.utcnow() + timedelta(days=step["days"])
        )
        db_session.add(db_step)
    
    db_session.commit()
    
def calculate_refund_amount(invoice, refund_type="full"):
    """
    KDV iade tutarını hesaplar
    
    Args:
        invoice: Fatura nesnesi
        refund_type: İade türü ("full" veya "partial")
        
    Returns:
        float: Hesaplanan KDV iade tutarı
    """
    # Faturadaki KDV tutarını kontrol et
    if hasattr(invoice, "tax_amount") and invoice.tax_amount is not None:
        total_tax = invoice.tax_amount
    elif hasattr(invoice, "total_tax") and invoice.total_tax is not None:
        total_tax = invoice.total_tax
    else:
        # Eğer KDV tutarı açıkça belirtilmemişse, toplam tutardan hesapla (varsayılan %18)
        total_amount = getattr(invoice, "total_amount", 0)
        tax_rate = getattr(invoice, "tax_rate", 18)  # Varsayılan KDV oranı %18
        total_tax = total_amount * (tax_rate / 100)
    
    # İade türüne göre hesapla
    if refund_type == "full":
        return total_tax
    elif refund_type == "partial":
        # Fatura türüne göre kısmi iade oranını belirle
        # Bu kısım işletmenin ve mevzuatın gereksinimlerine göre özelleştirilebilir
        
        # İhracat kontrolü
        is_export = getattr(invoice, "invoice_type", "") == "export"
        
        if is_export:
            return total_tax  # İhracat için tam iade
        else:
            # Diğer durumlarda varsayılan olarak KDV'nin %50'si iade edilir
            # Gerçek uygulamada bu oranlar farklı olabilir ve daha karmaşık kurallar içerebilir
            return total_tax * 0.5
    
    return 0
EOL

# Veritabanı migrasyonlarını çalıştırma komutunu burada çıktı olarak verin
echo ""
echo "✅ GÜN 1 KURULUMU TAMAMLANDI!"
echo ""
echo "Sıradaki adımlar:"
echo "1. Bu değişiklikleri uygulamak için veritabanını güncelleyin:"
echo "   python -c 'from database import init_db; init_db()'"
echo ""
echo "2. Modelleri test etmek için:"
echo "   python tests/test_taxrefund_models.py"
echo ""
echo "3. Çalışan bir FastAPI uygulamasında, modelleri manuel olarak içe aktarın:"
echo "   from models.taxrefund import TaxRefundRequest, TaxRefundInvoice, TaxRefundDocument, TaxRefundStep"
echo "   from models.document import Document"
echo ""
echo "GÜN 2'de KDV İadesi API endpoint'lerini oluşturacağız."
