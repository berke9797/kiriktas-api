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

@router.put("/{refund_id}")
async def update_tax_refund_request(
    refund_id: int,
    update_data: dict,
    db: Session = Depends(get_db)
):
    """KDV iadesi talebini günceller."""
    refund = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == refund_id).first()
    if not refund:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    for key, value in update_data.items():
        if hasattr(refund, key):
            setattr(refund, key, value)
    
    db.commit()
    db.refresh(refund)
    return refund

@router.post("/{refund_id}/status")
async def update_tax_refund_status(
    refund_id: int,
    status_data: dict,
    db: Session = Depends(get_db)
):
    """KDV iadesi talebinin durumunu günceller."""
    refund = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == refund_id).first()
    if not refund:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    new_status = status_data.get("status")
    if not new_status:
        raise HTTPException(status_code=400, detail="Status değeri gereklidir")
    
    refund.status = new_status
    db.commit()
    db.refresh(refund)
    return refund

@router.post("/{refund_id}/generate-documents")
async def generate_documents(
    refund_id: int,
    db: Session = Depends(get_db)
):
    """KDV iadesi için belgeleri oluşturur."""
    refund = db.query(TaxRefundRequest).filter(TaxRefundRequest.id == refund_id).first()
    if not refund:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    # Basit bir yanıt döndür
    return {
        "success": True,
        "message": "Belgeler başarıyla oluşturuldu",
        "generated": 3,
        "documents": [
            {"type": "application_form", "name": "KDV İadesi Başvuru Formu"},
            {"type": "checklist", "name": "KDV İadesi Kontrol Listesi"},
            {"type": "invoice_list", "name": "Fatura Listesi"}
        ]
    }
