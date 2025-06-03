#!/bin/bash
# KDV İadesi Modülü - Gün 2 Kurulum
# Bu dosyayı çalıştırmak için: chmod +x kdv_gun2_kurulum.sh && ./kdv_gun2_kurulum.sh

# Ana proje dizini
PROJECT_DIR=$(pwd)

# Yedekleme fonksiyonu
function backup_file() {
    if [ -f "$1" ]; then
        cp "$1" "$1.bak.$(date +%Y%m%d_%H%M%S)"
        echo "✅ $1 dosyası yedeklendi"
    fi
}

echo "🚀 KDV İadesi Modülü - Gün 2: API Endpoint'leri Oluşturuluyor..."

# routes/ dizininizi kontrol edin
if [ ! -d "routes" ]; then
    mkdir -p routes
    echo "routes/ dizini oluşturuldu"
fi

# taxrefund_routes.py - KDV iadesi API endpoint'leri
echo "📄 routes/taxrefund_routes.py oluşturuluyor..."
cat > routes/taxrefund_routes.py << 'EOL'
from fastapi import APIRouter, Depends, HTTPException, status, Query, BackgroundTasks, Form, Body
from sqlalchemy.orm import Session
from typing import List, Optional
from datetime import datetime, date, timedelta

from database import get_db
from models.taxrefund import TaxRefundRequest, TaxRefundInvoice, TaxRefundDocument, TaxRefundStep
from models.invoice import Invoice
from models.customer import Customer
from models.document import Document
from schemas.taxrefund import (
    TaxRefundRequestCreate, TaxRefundRequestOut, TaxRefundRequestDetailOut,
    TaxRefundRequestUpdate, TaxRefundInvoiceCreate, TaxRefundDocumentCreate, RefundStatus
)
from security.token_guard import require_token_not_blacklisted
from security.access_control import require_admin
from utils.taxrefund_utils import calculate_refund_amount, setup_standard_steps

router = APIRouter()

@router.post("/", response_model=TaxRefundRequestDetailOut, status_code=status.HTTP_201_CREATED)
async def create_tax_refund_request(
    request_data: TaxRefundRequestCreate,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Yeni bir KDV iadesi talebi oluşturur
    - Talep edilen dönem için müşterinin faturaları üzerinden KDV iadesi hesaplar
    - Standart adımları otomatik olarak oluşturur
    """
    # Müşteri kontrolü
    customer = db.query(Customer).filter(Customer.id == request_data.customer_id).first()
    if not customer:
        raise HTTPException(status_code=404, detail="Müşteri bulunamadı")
    
    # Referans numarası oluştur
    reference_number = TaxRefundRequest.generate_reference_number(request_data.customer_id)
    
    # KDV iadesi isteği oluştur
    db_request = TaxRefundRequest(
        customer_id=request_data.customer_id,
        reference_number=reference_number,
        tax_period_start=request_data.tax_period_start,
        tax_period_end=request_data.tax_period_end,
        total_refund_amount=0,  # Başlangıçta 0, faturalar eklenince güncellenecek
        status=RefundStatus.DRAFT,
        notes=request_data.notes
    )
    db.add(db_request)
    db.flush()
    
    # Faturaları ekle
    total_refund = 0
    for invoice_data in request_data.invoices:
        invoice = db.query(Invoice).filter(Invoice.id == invoice_data.invoice_id).first()
        if not invoice:
            continue
        
        # KDV iade tutarını hesapla
        refund_amount = calculate_refund_amount(invoice, invoice_data.refund_type)
        
        # Faturayı iade isteğine ekle
        db_invoice = TaxRefundInvoice(
            refund_request_id=db_request.id,
            invoice_id=invoice_data.invoice_id,
            refund_type=invoice_data.refund_type,
            refund_amount=refund_amount,
            notes=invoice_data.notes
        )
        db.add(db_invoice)
        total_refund += refund_amount
    
    # Toplam iade tutarını güncelle
    db_request.total_refund_amount = total_refund
    
    # Standart adımları ekle
    setup_standard_steps(db_request.id, db)
    
    db.commit()
    db.refresh(db_request)
    
    return db_request

@router.get("/", response_model=List[TaxRefundRequestOut])
async def list_tax_refund_requests(
    customer_id: Optional[int] = None,
    status: Optional[str] = None,
    start_date: Optional[date] = None,
    end_date: Optional[date] = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=100),
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi taleplerini listeler
    - Filtreler: müşteri, durum, tarih aralığı
    - Sayfalama: skip ve limit parametreleri
    """
    query = db.query(TaxRefundRequest)
    
    # Filtreler
    if customer_id:
        query = query.filter(TaxRefundRequest.customer_id == customer_id)
    
    if status:
        query = query.filter(TaxRefundRequest.status == status)
    
    if start_date:
        query = query.filter(TaxRefundRequest.tax_period_start >= start_date)
    
    if end_date:
        query = query.filter(TaxRefundRequest.tax_period_end <= end_date)
    
    # Sıralama
    query = query.order_by(TaxRefundRequest.created_at.desc())
    
    # Sayfalama
    tax_refund_requests = query.offset(skip).limit(limit).all()
    
    return tax_refund_requests

@router.get("/{request_id}", response_model=TaxRefundRequestDetailOut)
async def get_tax_refund_request(
    request_id: int,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Belirli bir KDV iadesi talebini detaylarıyla getirir
    - İlişkili faturalar, belgeler ve adımlar dahil
    """
    tax_refund_request = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == request_id).first()
    if not tax_refund_request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    return tax_refund_request

@router.put("/{request_id}", response_model=TaxRefundRequestDetailOut)
async def update_tax_refund_request(
    request_id: int,
    request_data: TaxRefundRequestUpdate,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebini günceller
    - Notlar ve durum bilgisini güncelleme
    """
    tax_refund_request = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == request_id).first()
    if not tax_refund_request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    # Güncellenecek alanları kontrol et
    update_data = request_data.dict(exclude_unset=True)
    for field, value in update_data.items():
        setattr(tax_refund_request, field, value)
    
    # Durum değişikliği durumunda ilgili tarihleri güncelle
    if "status" in update_data:
        if update_data["status"] == RefundStatus.PENDING and tax_refund_request.submission_date is None:
            tax_refund_request.submission_date = datetime.utcnow()
        elif update_data["status"] == RefundStatus.APPROVED and tax_refund_request.approval_date is None:
            tax_refund_request.approval_date = datetime.utcnow()
        elif update_data["status"] == RefundStatus.COMPLETED and tax_refund_request.completion_date is None:
            tax_refund_request.completion_date = datetime.utcnow()
    
    db.commit()
    db.refresh(tax_refund_request)
    
    return tax_refund_request

@router.delete("/{request_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_tax_refund_request(
    request_id: int,
    current_user_id: str = Depends(require_admin),  # Sadece adminler silebilir
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebini siler (sadece admin yetkisi ile)
    - Cascade yoluyla ilişkili tüm kayıtlar da silinir
    """
    tax_refund_request = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == request_id).first()
    if not tax_refund_request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    db.delete(tax_refund_request)
    db.commit()
    
    return None

@router.post("/{request_id}/invoices", response_model=TaxRefundRequestDetailOut)
async def add_invoice_to_tax_refund(
    request_id: int,
    invoice_data: TaxRefundInvoiceCreate,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebine fatura ekler
    - Fatura üzerinden KDV iadesi hesaplanır
    - Toplam iade tutarı güncellenir
    """
    tax_refund_request = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == request_id).first()
    if not tax_refund_request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    # Fatura kontrolü
    invoice = db.query(Invoice).filter(Invoice.id == invoice_data.invoice_id).first()
    if not invoice:
        raise HTTPException(status_code=404, detail="Fatura bulunamadı")
    
    # Faturanın daha önce eklenip eklenmediğini kontrol et
    existing_invoice = db.query(TaxRefundInvoice).filter(
        TaxRefundInvoice.refund_request_id == request_id,
        TaxRefundInvoice.invoice_id == invoice_data.invoice_id
    ).first()
    
    if existing_invoice:
        raise HTTPException(status_code=400, detail="Bu fatura zaten KDV iadesi talebine eklenmiş")
    
    # KDV iade tutarını hesapla
    refund_amount = calculate_refund_amount(invoice, invoice_data.refund_type)
    
    # Faturayı iade isteğine ekle
    db_invoice = TaxRefundInvoice(
        refund_request_id=request_id,
        invoice_id=invoice_data.invoice_id,
        refund_type=invoice_data.refund_type,
        refund_amount=refund_amount,
        notes=invoice_data.notes
    )
    db.add(db_invoice)
    
    # Toplam iade tutarını güncelle
    tax_refund_request.total_refund_amount += refund_amount
    
    db.commit()
    db.refresh(tax_refund_request)
    
    return tax_refund_request

@router.delete("/{request_id}/invoices/{invoice_id}", response_model=TaxRefundRequestDetailOut)
async def remove_invoice_from_tax_refund(
    request_id: int,
    invoice_id: int,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebinden fatura kaldırır
    - Toplam iade tutarı güncellenir
    """
    tax_refund_request = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == request_id).first()
    if not tax_refund_request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    # Fatura kontrolü
    tax_refund_invoice = db.query(TaxRefundInvoice).filter(
        TaxRefundInvoice.refund_request_id == request_id,
        TaxRefundInvoice.invoice_id == invoice_id
    ).first()
    
    if not tax_refund_invoice:
        raise HTTPException(status_code=404, detail="Fatura KDV iadesi talebinde bulunamadı")
    
    # Toplam iade tutarını güncelle
    tax_refund_request.total_refund_amount -= tax_refund_invoice.refund_amount
    
    # Faturayı sil
    db.delete(tax_refund_invoice)
    
    db.commit()
    db.refresh(tax_refund_request)
    
    return tax_refund_request

@router.post("/{request_id}/verify-invoice/{invoice_id}", response_model=TaxRefundRequestDetailOut)
async def verify_refund_invoice(
    request_id: int,
    invoice_id: int,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi kapsamındaki faturayı doğrular
    - Faturanın doğrulandığı işaretlenir ve tarih kaydedilir
    - Tüm faturalar doğrulandığında ilk adım tamamlanmış olarak işaretlenir
    """
    # KDV iadesi kontrolü
    tax_refund_request = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == request_id).first()
    if not tax_refund_request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    # KDV iadesi kapsamındaki faturayı bul
    refund_invoice = db.query(TaxRefundInvoice).filter(
        TaxRefundInvoice.refund_request_id == request_id,
        TaxRefundInvoice.invoice_id == invoice_id
    ).first()
    
    if not refund_invoice:
        raise HTTPException(status_code=404, detail="İade faturası bulunamadı")
    
    # Faturayı doğrula
    refund_invoice.is_verified = True
    refund_invoice.verification_date = datetime.utcnow()
    
    # İlk adımı kontrol et
    first_step = db.query(TaxRefundStep).filter(
        TaxRefundStep.refund_request_id == request_id,
        TaxRefundStep.step_order == 1
    ).first()
    
    if first_step and not first_step.is_completed:
        # Tüm faturalar doğrulandı mı?
        all_invoices = db.query(TaxRefundInvoice).filter(
            TaxRefundInvoice.refund_request_id == request_id
        ).all()
        
        all_verified = all(inv.is_verified for inv in all_invoices)
        
        if all_verified:
            first_step.is_completed = True
            first_step.completion_date = datetime.utcnow()
    
    db.commit()
    db.refresh(tax_refund_request)
    
    return tax_refund_request

@router.post("/{request_id}/complete-step/{step_order}", response_model=TaxRefundRequestDetailOut)
async def complete_refund_step(
    request_id: int,
    step_order: int,
    notes: Optional[str] = Body(None),
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebindeki bir adımı tamamlar
    - Adımın tamamlandığı işaretlenir ve tarih kaydedilir
    - Tüm adımlar tamamlandığında ve talep onaylanmışsa, durum "tamamlandı" olarak güncellenir
    """
    # KDV iadesi kontrolü
    tax_refund_request = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == request_id).first()
    if not tax_refund_request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    # Adımı bul
    step = db.query(TaxRefundStep).filter(
        TaxRefundStep.refund_request_id == request_id,
        TaxRefundStep.step_order == step_order
    ).first()
    
    if not step:
        raise HTTPException(status_code=404, detail="Adım bulunamadı")
    
    # Adımı tamamla
    step.is_completed = True
    step.completion_date = datetime.utcnow()
    
    if notes:
        step.notes = notes
    
    # Tüm adımlar tamamlandıysa ve talep onaylanmışsa, durumu güncelle
    all_steps = db.query(TaxRefundStep).filter(
        TaxRefundStep.refund_request_id == request_id
    ).all()
    
    all_completed = all(s.is_completed for s in all_steps)
    
    if all_completed and tax_refund_request.status == RefundStatus.APPROVED:
        tax_refund_request.status = RefundStatus.COMPLETED
        tax_refund_request.completion_date = datetime.utcnow()
    
    db.commit()
    db.refresh(tax_refund_request)
    
    return tax_refund_request

@router.post("/{request_id}/documents", response_model=TaxRefundRequestDetailOut)
async def add_document_to_tax_refund(
    request_id: int,
    document_data: TaxRefundDocumentCreate,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebine belge ekler
    - Belge ID'si ve türü kaydedilir
    """
    tax_refund_request = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == request_id).first()
    if not tax_refund_request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    # Belge kontrolü
    document = db.query(Document).filter(Document.id == document_data.document_id).first()
    if not document:
        raise HTTPException(status_code=404, detail="Belge bulunamadı")
    
    # Belgeyi KDV iadesi talebine ekle
    tax_refund_document = TaxRefundDocument(
        refund_request_id=request_id,
        document_type=document_data.document_type,
        document_id=document_data.document_id,
        is_required=document_data.is_required
    )
    db.add(tax_refund_document)
    
    db.commit()
    db.refresh(tax_refund_request)
    
    return tax_refund_request

@router.delete("/{request_id}/documents/{document_id}", response_model=TaxRefundRequestDetailOut)
async def remove_document_from_tax_refund(
    request_id: int,
    document_id: int,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebinden belge kaldırır
    """
    tax_refund_request = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == request_id).first()
    if not tax_refund_request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    # Belge kontrolü
    tax_refund_document = db.query(TaxRefundDocument).filter(
        TaxRefundDocument.refund_request_id == request_id,
        TaxRefundDocument.document_id == document_id
    ).first()
    
    if not tax_refund_document:
        raise HTTPException(status_code=404, detail="Belge KDV iadesi talebinde bulunamadı")
    
    # Belgeyi sil
    db.delete(tax_refund_document)
    
    db.commit()
    db.refresh(tax_refund_request)
    
    return tax_refund_request
EOL

# document_routes.py - Belge yükleme ve indirme işlemleri için
echo "📄 routes/document_routes.py oluşturuluyor..."
cat > routes/document_routes.py << 'EOL'
from fastapi import APIRouter, Depends, HTTPException, status, File, UploadFile, Form
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session
from typing import List, Optional
import os
import uuid
import shutil
from datetime import datetime

from database import get_db
from models.document import Document
from security.token_guard import require_token_not_blacklisted

router = APIRouter()

# Dosya yükleme klasörü
UPLOAD_DIR = "uploads"
if not os.path.exists(UPLOAD_DIR):
    os.makedirs(UPLOAD_DIR)

@router.post("/upload")
async def upload_document(
    file: UploadFile = File(...),
    entity_type: str = Form(...),
    entity_id: int = Form(...),
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Dosya yükler ve belge kaydı oluşturur
    - Dosya, benzersiz bir isimle kaydedilir
    - Belge kaydı, dosya bilgileri ve ilişkili varlık bilgileriyle oluşturulur
    """
    # Dosya boyutunu kontrol et (örn. 10MB limit)
    file_size_limit = 10 * 1024 * 1024  # 10MB
    file.file.seek(0, os.SEEK_END)
    file_size = file.file.tell()
    file.file.seek(0)
    
    if file_size > file_size_limit:
        raise HTTPException(status_code=400, detail="Dosya boyutu 10MB'yi aşamaz")
    
    # Dosya uzantısını al
    _, file_extension = os.path.splitext(file.filename)
    
    # Benzersiz dosya adı oluştur
    unique_filename = f"{entity_type}_{entity_id}_{uuid.uuid4().hex}{file_extension}"
    
    # Dosyayı kaydet
    file_path = os.path.join(UPLOAD_DIR, unique_filename)
    
    try:
        with open(file_path, "wb") as buffer:
            shutil.copyfileobj(file.file, buffer)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Dosya kaydedilirken hata oluştu: {str(e)}")
    
    # Belge kaydı oluştur
    document = Document(
        filename=unique_filename,
        original_filename=file.filename,
        path=file_path,
        mime_type=file.content_type or "application/octet-stream",
        size=file_size,
        entity_type=entity_type,
        entity_id=entity_id,
        uploaded_by=int(current_user_id)
    )
    
    db.add(document)
    db.commit()
    db.refresh(document)
    
    return {
        "id": document.id,
        "filename": document.filename,
        "original_filename": document.original_filename,
        "mime_type": document.mime_type,
        "size": document.size,
        "entity_type": document.entity_type,
        "entity_id": document.entity_id,
        "upload_date": document.upload_date
    }

@router.get("/{document_id}")
async def download_document(
    document_id: int,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Belgeyi indirir
    - Belge dosyası, orijinal dosya adıyla indirilir
    """
    document = db.query(Document).filter(Document.id == document_id).first()
    if not document:
        raise HTTPException(status_code=404, detail="Belge bulunamadı")
    
    if not os.path.exists(document.path):
        raise HTTPException(status_code=404, detail="Belge dosyası bulunamadı")
    
    return FileResponse(
        path=document.path,
        filename=document.original_filename,
        media_type=document.mime_type
    )

@router.get("/", response_model=List[dict])
async def list_documents(
    entity_type: Optional[str] = None,
    entity_id: Optional[int] = None,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Belgeleri listeler
    - Filtreler: varlık türü, varlık ID'si
    """
    query = db.query(Document)
    
    if entity_type:
        query = query.filter(Document.entity_type == entity_type)
    
    if entity_id:
        query = query.filter(Document.entity_id == entity_id)
    
    documents = query.all()
    
    # Belge detaylarını döndür
    return [
        {
            "id": doc.id,
            "filename": doc.filename,
            "original_filename": doc.original_filename,
            "mime_type": doc.mime_type,
            "size": doc.size,
            "entity_type": doc.entity_type,
            "entity_id": doc.entity_id,
            "upload_date": doc.upload_date
        }
        for doc in documents
    ]

@router.delete("/{document_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_document(
    document_id: int,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    Belgeyi siler
    - Hem belge kaydı hem de dosya silinir
    """
    document = db.query(Document).filter(Document.id == document_id).first()
    if not document:
        raise HTTPException(status_code=404, detail="Belge bulunamadı")
    
    # Dosyayı sil
    if os.path.exists(document.path):
        try:
            os.remove(document.path)
        except Exception as e:
            # Dosya silinemedi, ama işleme devam et
            pass
    
    # Belge kaydını sil
    db.delete(document)
    db.commit()
    
    return None
EOL

# main.py dosyasına route'ları ekleyin
echo "📄 main.py güncelleniyor..."
if [ -f "main.py" ]; then
    backup_file "main.py"
    
    # Router'ları içe aktaran ve ekleyen kodu ekleyin
    TEMP_FILE=$(mktemp)
    
    # Router içe aktarma
    awk '{
        print $0;
        if ($0 ~ /from routes import/) {
            print "from routes import taxrefund_routes, document_routes";
        }
    }' main.py > "$TEMP_FILE"
    
    # Router ekleme
    awk '{
        print $0;
        if ($0 ~ /app.include_router.*tags=\[/) {
            if (!taxrefund_added) {
                taxrefund_added = 1;
                print "app.include_router(taxrefund_routes.router, prefix=\"/tax-refunds\", tags=[\"tax-refunds\"])";
                print "app.include_router(document_routes.router, prefix=\"/documents\", tags=[\"documents\"])";
            }
        }
    }' "$TEMP_FILE" > main.py
    
    rm -f "$TEMP_FILE"
    
    echo "✅ main.py içine router'lar eklendi"
else
    echo "❌ main.py bulunamadı. Lütfen manuel olarak router'ları ekleyin"
fi

# API endpoint'lerini test etmek için bir dosya oluşturun
echo "📄 tests/test_taxrefund_api.py oluşturuluyor..."
mkdir -p tests

cat > tests/test_taxrefund_api.py << 'EOL'
import pytest
from fastapi.testclient import TestClient
from datetime import datetime, timedelta
import json

from main import app
from database import get_db, engine, Base
from models.taxrefund import TaxRefundRequest
from models.customer import Customer
from models.invoice import Invoice

# Test istemcisi
client = TestClient(app)

# Test verileri oluştur
def setup_test_data():
    db = next(get_db())
    
    try:
        # Test müşterisi oluştur
        customer = Customer(
            name="API Test Müşteri",
            tax_id="9876543210",
            email="test@example.com"
        )
        db.add(customer)
        db.flush()
        
        # Test faturaları oluştur
        invoice1 = Invoice(
            customer_id=customer.id,
            invoice_number="API-INV-001",
            issue_date=datetime.utcnow() - timedelta(days=20),
            due_date=datetime.utcnow() + timedelta(days=10),
            status="paid",
            total_amount=1000.0,
            total_tax=180.0
        )
        
        invoice2 = Invoice(
            customer_id=customer.id,
            invoice_number="API-INV-002",
            issue_date=datetime.utcnow() - timedelta(days=15),
            due_date=datetime.utcnow() + timedelta(days=15),
            status="paid",
            total_amount=500.0,
            total_tax=90.0
        )
        
        db.add(invoice1)
        db.add(invoice2)
        db.commit()
        
        return {
            "customer_id": customer.id,
            "invoice_ids": [invoice1.id, invoice2.id]
        }
    
    except Exception as e:
        db.rollback()
        print(f"Test verileri oluşturulurken hata: {e}")
        return None
    finally:
        db.close()

# API endpoint'lerini test edin
def test_tax_refund_api():
    # Test verilerini oluştur
    test_data = setup_test_data()
    if not test_data:
        pytest.skip("Test verileri oluşturulamadı, testi atlıyoruz")
    
    customer_id = test_data["customer_id"]
    invoice_ids = test_data["invoice_ids"]
    
    # Simüle edilmiş kimlik doğrulama belirteci
    auth_headers = {"Authorization": "Bearer test_token"}
    
    # 1. KDV iadesi talebi oluştur
    request_data = {
        "customer_id": customer_id,
        "tax_period_start": (datetime.utcnow() - timedelta(days=30)).isoformat(),
        "tax_period_end": datetime.utcnow().isoformat(),
        "notes": "API test isteği",
        "invoices": [
            {
                "invoice_id": invoice_ids[0],
                "refund_type": "full",
                "notes": "Tam iade"
            },
            {
                "invoice_id": invoice_ids[1],
                "refund_type": "partial",
                "notes": "Kısmi iade"
            }
        ]
    }
    
    response = client.post("/tax-refunds/", json=request_data, headers=auth_headers)
    
    # Kimlik doğrulama gerektirdiği için bu test normalde 401 dönecektir
    # Gerçek bir test ortamında geçerli token kullanılmalıdır
    print(f"KDV iadesi oluşturma yanıtı: {response.status_code}")
    if response.status_code == 401:
        print("Beklenen kimlik doğrulama hatası. Gerçek bir test için geçerli token gereklidir.")
    else:
        print(f"Yanıt: {response.json()}")

if __name__ == "__main__":
    test_tax_refund_api()
EOL

# Test endpoint'i örneği
echo "📄 Örnek test endpoint'i oluşturuluyor (routes/test_routes.py)..."
cat > routes/test_routes.py << 'EOL'
"""
Bu dosya, KDV iadesi API'sinin test edilmesi için örnek bir endpoint içerir.
Gerçek uygulamada bu dosyayı kaldırabilir veya sadece geliştirme ortamında kullanabilirsiniz.
"""
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session
from typing import List, Optional
from datetime import datetime, timedelta

from database import get_db
from models.customer import Customer
from models.invoice import Invoice
from models.taxrefund import TaxRefundRequest, TaxRefundInvoice
from utils.taxrefund_utils import calculate_refund_amount, setup_standard_steps

router = APIRouter()

@router.get("/generate-test-data")
async def generate_test_data(db: Session = Depends(get_db)):
    """
    KDV iadesi için test verileri oluşturur
    - Test müşterisi
    - Test faturaları
    - Test KDV iadesi talebi
    """
    try:
        # Test müşterisi oluştur
        customer = Customer(
            name="Test Müşteri",
            tax_id="1234567890",
            email="test@example.com"
        )
        db.add(customer)
        db.flush()
        
        # Test faturaları oluştur
        invoices = []
        for i in range(3):
            invoice = Invoice(
                customer_id=customer.id,
                invoice_number=f"TEST-INV-{i+1:03d}",
                issue_date=datetime.utcnow() - timedelta(days=30-i*5),
                due_date=datetime.utcnow() + timedelta(days=15),
                status="paid",
                total_amount=1000.0 * (i+1),
                total_tax=180.0 * (i+1)
            )
            db.add(invoice)
            invoices.append(invoice)
        
        db.flush()
        
        # KDV iadesi talebi oluştur
        refund_request = TaxRefundRequest(
            customer_id=customer.id,
            reference_number=TaxRefundRequest.generate_reference_number(customer.id),
            tax_period_start=datetime.utcnow() - timedelta(days=30),
            tax_period_end=datetime.utcnow(),
            total_refund_amount=0,
            status="draft"
        )
        db.add(refund_request)
        db.flush()
        
        # Faturaları iade talebine ekle
        total_refund = 0
        for i, invoice in enumerate(invoices):
            refund_type = "full" if i < 2 else "partial"
            refund_amount = calculate_refund_amount(invoice, refund_type)
            
            refund_invoice = TaxRefundInvoice(
                refund_request_id=refund_request.id,
                invoice_id=invoice.id,
                refund_type=refund_type,
                refund_amount=refund_amount
            )
            db.add(refund_invoice)
            total_refund += refund_amount
        
        # Toplam iade tutarını güncelle
        refund_request.total_refund_amount = total_refund
        
        # Standart adımları ekle
        setup_standard_steps(refund_request.id, db)
        
        db.commit()
        
        return {
            "message": "Test verileri başarıyla oluşturuldu",
            "customer_id": customer.id,
            "invoice_ids": [invoice.id for invoice in invoices],
            "refund_request_id": refund_request.id
        }
        
    except Exception as e:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Test verileri oluşturulurken hata: {str(e)}"
        )
EOL

# main.py dosyasına test route'ını ekleyin (sadece geliştirme ortamında)
if [ -f "main.py" ]; then
    # Router içe aktarma ve ekleme
    TEMP_FILE=$(mktemp)
    
    # Router içe aktarma
    awk '{
        print $0;
        if ($0 ~ /from routes import/) {
            print "from routes import test_routes  # Sadece geliştirme ortamında kullanın";
        }
    }' main.py > "$TEMP_FILE"
    
    # Router ekleme
    awk '{
        print $0;
        if ($0 ~ /app.include_router.*tags=\[/ && !test_added) {
            test_added = 1;
            print "# Test router - SADECE GELİŞTİRME ORTAMINDA KULLANIN";
            print "app.include_router(test_routes.router, prefix=\"/test\", tags=[\"test\"])";
        }
    }' "$TEMP_FILE" > main.py
    
    rm -f "$TEMP_FILE"
    
    echo "✅ main.py içine test route'ı eklendi (sadece geliştirme ortamında kullanın)"
fi

# Swagger dokümantasyonu için etiket açıklamaları ekleyin
if [ -f "main.py" ]; then
    # FastAPI app oluşturma kodunu güncelle
    TEMP_FILE=$(mktemp)
    
    # API etiketleri ekleniyor
    awk '{
        if ($0 ~ /app = FastAPI\(/) {
            print "app = FastAPI(";
            print "    title=\"Kırıktaş Muhasebe API\",";
            print "    description=\"Muhasebe ve fatura yönetim API'si\",";
            print "    version=\"1.0.0\",";
            print "    openapi_tags=[";
            print "        {\"name\": \"tax-refunds\", \"description\": \"KDV iadesi işlemleri\"},";
            print "        {\"name\": \"documents\", \"description\": \"Belge yükleme ve indirme işlemleri\"},";
            print "        {\"name\": \"test\", \"description\": \"Test endpoint'leri - Sadece geliştirme ortamında\"}";
            print "    ]";
            print ")";
            next;
        }
        print $0;
    }' main.py > "$TEMP_FILE"
    
    # Sadece eğer başarılı olursa dosyayı değiştir
    if [ -s "$TEMP_FILE" ]; then
        cp "$TEMP_FILE" main.py
        echo "✅ API etiket açıklamaları eklendi"
    else
        echo "⚠️ API etiket açıklamalarını eklerken hata oluştu"
    fi
    
    rm -f "$TEMP_FILE"
fi

echo ""
echo "✅ GÜN 2 KURULUMU TAMAMLANDI!"
echo ""
echo "Sıradaki adımlar:"
echo "1. Uygulamayı yeniden başlatın:"
echo "   uvicorn main:app --reload"
echo ""
echo "2. Swagger Dokümantasyonunu kontrol edin:"
echo "   http://localhost:8000/docs"
echo ""
echo "3. Test verilerini oluşturun:"
echo "   http://localhost:8000/test/generate-test-data"
echo ""
echo "4. API endpoint'lerini test edin:"
echo "   python tests/test_taxrefund_api.py"
echo ""
echo "GÜN 3'te KDV hesaplama işlevleri ve form şablonları oluşturacağız."
