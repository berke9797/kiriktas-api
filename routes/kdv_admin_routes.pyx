"""
KDV iadesi yönetimi için admin API endpoint'leri
"""
from fastapi import APIRouter, Depends, HTTPException, Query, UploadFile, File, BackgroundTasks
from sqlalchemy.orm import Session
from sqlalchemy import func, desc
from typing import List, Optional
from datetime import datetime, date, timedelta
import uuid
import os
import json

from database import get_db
from models.taxrefund import TaxRefundRequest, TaxRefundInvoice, TaxRefundDocument, TaxRefundStep
from models.invoice import Invoice
from models.customer import Customer
from models.document import Document
from schemas.taxrefund import (
    TaxRefundRequestCreate, TaxRefundRequestOut, TaxRefundRequestUpdate,
    TaxRefundInvoiceCreate, TaxRefundDocumentCreate, TaxRefundStepCreate,
    TaxRefundSummary, TaxRefundStatistics
)
from utils.kdv_utils import calculate_refund_amount, calculate_period_refund_totals
from utils.pdf_generator import generate_refund_application_form, generate_refund_checklist
from utils.xml_utils import parse_e_invoice_xml, extract_invoice_from_xml_file
from security.token_guard import require_token_not_blacklisted
from security.access_control import require_admin

router = APIRouter()

@router.get("/statistics", response_model=TaxRefundStatistics)
async def get_refund_statistics(
    start_date: Optional[date] = None,
    end_date: Optional[date] = None,
    current_user_id: str = Depends(require_token_not_blacklisted),
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi istatistiklerini getirir (Admin)
    """
    if start_date is None:
        start_date = datetime.now().date() - timedelta(days=365)
    if end_date is None:
        end_date = datetime.now().date()
    
    # Toplam iade sayısı ve tutarı
    total_stats = db.query(
        func.count(TaxRefundRequest.id).label("total_count"),
        func.sum(TaxRefundRequest.total_refund_amount).label("total_amount")
    ).filter(
        TaxRefundRequest.created_at >= start_date,
        TaxRefundRequest.created_at <= end_date + timedelta(days=1)
    ).first()
    
    # Durum bazında istatistikler
    status_stats = db.query(
        TaxRefundRequest.status,
        func.count(TaxRefundRequest.id).label("count"),
        func.sum(TaxRefundRequest.total_refund_amount).label("amount")
    ).filter(
        TaxRefundRequest.created_at >= start_date,
        TaxRefundRequest.created_at <= end_date + timedelta(days=1)
    ).group_by(TaxRefundRequest.status).all()
    
    # Müşteri bazında istatistikler
    customer_stats = db.query(
        Customer.id,
        Customer.name,
        func.count(TaxRefundRequest.id).label("count"),
        func.sum(TaxRefundRequest.total_refund_amount).label("amount")
).join(
        TaxRefundRequest, Customer.id == TaxRefundRequest.customer_id# KDV iadesi yönetimi için admin API endpoint'leri devamı
cat >> routes/kdv_admin_routes.py << 'EOL'
        Customer.id == TaxRefundRequest.customer_id
    ).filter(
        TaxRefundRequest.created_at >= start_date,
        TaxRefundRequest.created_at <= end_date + timedelta(days=1)
    ).group_by(Customer.id, Customer.name).order_by(desc("amount")).limit(10).all()
    
    # Aylara göre istatistikler
    month_stats = []
    current_date = start_date.replace(day=1)
    
    while current_date <= end_date:
        next_month = current_date.replace(day=28) + timedelta(days=4)
        next_month = next_month.replace(day=1)
        
        month_data = db.query(
            func.count(TaxRefundRequest.id).label("count"),
            func.sum(TaxRefundRequest.total_refund_amount).label("amount")
        ).filter(
            TaxRefundRequest.created_at >= current_date,
            TaxRefundRequest.created_at < next_month
        ).first()
        
        month_stats.append({
            "period": current_date.strftime("%Y-%m"),
            "month": current_date.strftime("%B %Y"),
            "count": month_data.count or 0,
            "amount": month_data.amount or 0
        })
        
        current_date = next_month
    
    # Sonuçları formatla
    status_data = {}
    for stat in status_stats:
        status_data[stat.status] = {
            "count": stat.count or 0,
            "amount": stat.amount or 0
        }
    
    customer_data = []
    for stat in customer_stats:
        customer_data.append({
            "id": stat.id,
            "name": stat.name,
            "count": stat.count or 0,
            "amount": stat.amount or 0
        })
    
    return {
        "total_count": total_stats.total_count or 0,
        "total_amount": total_stats.total_amount or 0,
        "status": status_data,
        "top_customers": customer_data,
        "monthly_data": month_stats,
        "period": {
            "start_date": start_date.isoformat(),
            "end_date": end_date.isoformat()
        }
    }

@router.get("/pending-approvals", response_model=List[TaxRefundRequestOut])
async def get_pending_approvals(
    limit: int = 10,
    current_user_id: str = Depends(require_token_not_blacklisted),
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    Onay bekleyen KDV iadesi taleplerini listeler (Admin)
    """
    pending_requests = db.query(TaxRefundRequest).filter(
        TaxRefundRequest.status == "pending"
    ).order_by(
        desc(TaxRefundRequest.submission_date)
    ).limit(limit).all()
    
    return pending_requests

@router.post("/{request_id}/approve")
async def approve_refund_request(
    request_id: int,
    notes: Optional[str] = None,
    current_user_id: str = Depends(require_token_not_blacklisted),
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebini onaylar (Admin)
    """
    request = db.query(TaxRefundRequest).filter(
        TaxRefundRequest.id == request_id
    ).first()
    
    if not request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    if request.status != "pending":
        raise HTTPException(status_code=400, detail=f"Talep durumu 'pending' değil, mevcut durum: {request.status}")
    
    # Talebi onayla
    request.status = "approved"
    request.approval_date = datetime.now()
    
    if notes:
        request.notes = notes if not request.notes else f"{request.notes}\n\nOnay Notları: {notes}"
    
    # İlgili adımı tamamla
    approval_step = db.query(TaxRefundStep).filter(
        TaxRefundStep.refund_request_id == request_id,
        TaxRefundStep.step_name.like("%onay%")
    ).first()
    
    if approval_step:
        approval_step.is_completed = True
        approval_step.completion_date = datetime.now()
    
    db.commit()
    db.refresh(request)
    
    return {"message": "KDV iadesi talebi onaylandı", "status": request.status}

@router.post("/{request_id}/reject")
async def reject_refund_request(
    request_id: int,
    rejection_reason: str,
    current_user_id: str = Depends(require_token_not_blacklisted),
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebini reddeder (Admin)
    """
    request = db.query(TaxRefundRequest).filter(
        TaxRefundRequest.id == request_id
    ).first()
    
    if not request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    if request.status not in ["pending", "draft"]:
        raise HTTPException(status_code=400, detail=f"Talep durumu 'pending' veya 'draft' değil, mevcut durum: {request.status}")
    
    # Talebi reddet
    request.status = "rejected"
    request.rejection_reason = rejection_reason
    
    db.commit()
    db.refresh(request)
    
    return {"message": "KDV iadesi talebi reddedildi", "status": request.status}

@router.post("/{request_id}/complete")
async def complete_refund_request(
    request_id: int,
    notes: Optional[str] = None,
    current_user_id: str = Depends(require_token_not_blacklisted),
    is_admin: bool = Depends(require_admin),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi talebini tamamlar (Admin)
    """
    request = db.query(TaxRefundRequest).filter(
        TaxRefundRequest.id == request_id
    ).first()
    
    if not request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    if request.status != "approved":
        raise HTTPException(status_code=400, detail=f"Talep durumu 'approved' değil, mevcut durum: {request.status}")
    
    # Talebi tamamla
    request.status = "completed"
    request.completion_date = datetime.now()
    
    if notes:
        request.notes = notes if not request.notes else f"{request.notes}\n\nTamamlama Notları: {notes}"
    
    # Tüm adımları tamamla
    steps = db.query(TaxRefundStep).filter(
        TaxRefundStep.refund_request_id == request_id
    ).all()
    
    for step in steps:
        step.is_completed = True
        if not step.completion_date:
            step.completion_date = datetime.now()
    
    db.commit()
    db.refresh(request)
    
    return {"message": "KDV iadesi talebi tamamlandı", "status": request.status}

@router.post("/analyze-xml")
async def analyze_xml_invoice(
    file: UploadFile = File(...),
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    XML faturasını KDV iadesi için analiz eder
    """
    # XML dosyasını geçici olarak kaydet
    file_content = await file.read()
    
    # XML'i ayrıştır
    invoice_data = parse_e_invoice_xml(file_content)
    
    if "error" in invoice_data:
        raise HTTPException(status_code=400, detail=invoice_data["error"])
    
    return invoice_data

@router.post("/{request_id}/generate-documents")
async def generate_refund_documents(
    request_id: int,
    document_types: List[str] = Query(["application_form", "checklist"]),
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi belgeleri oluşturur (başvuru formu, kontrol listesi, vb.)
    """
    request = db.query(TaxRefundRequest).filter(
        TaxRefundRequest.id == request_id
    ).first()
    
    if not request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    generated_docs = []
    
    for doc_type in document_types:
        try:
            if doc_type == "application_form":
                # Başvuru formu oluştur
                timestamp = datetime.now().strftime("%Y%m%d%H%M%S")
                uploads_dir = "uploads/tax_refund"
                os.makedirs(uploads_dir, exist_ok=True)
                output_path = f"{uploads_dir}/{timestamp}_{request.reference_number}_basvuru.pdf"
                
                pdf_path = generate_refund_application_form(request, output_path)
                
                # Belge kaydını oluştur
                document = Document(
                    filename=os.path.basename(pdf_path),
                    original_filename=f"KDV_Iadesi_Basvuru_{request.reference_number}.pdf",
                    path=pdf_path,
                    mime_type="application/pdf",
                    size=os.path.getsize(pdf_path),
                    entity_type="tax_refund",
                    entity_id=request_id,
                    uploaded_by=int(current_user_id)
                )
                db.add(document)
                db.flush()
                
                # KDV iadesi belgesini oluştur
                tax_document = TaxRefundDocument(
                    refund_request_id=request_id,
                    document_type="application_form",
                    document_id=document.id,
                    is_required=True
                )
                db.add(tax_document)
                
                generated_docs.append({
                    "type": "application_form",
                    "title": "KDV İadesi Başvuru Formu",
                    "document_id": document.id,
                    "path": pdf_path
                })
                
            elif doc_type == "checklist":
                # Kontrol listesi oluştur
                timestamp = datetime.now().strftime("%Y%m%d%H%M%S")
                uploads_dir = "uploads/tax_refund"
                os.makedirs(uploads_dir, exist_ok=True)
                output_path = f"{uploads_dir}/{timestamp}_{request.reference_number}_checklist.pdf"
                
                pdf_path = generate_refund_checklist(request, output_path)
                
                # Belge kaydını oluştur
                document = Document(
                    filename=os.path.basename(pdf_path),
                    original_filename=f"KDV_Iadesi_Kontrol_Listesi_{request.reference_number}.pdf",
                    path=pdf_path,
                    mime_type="application/pdf",
                    size=os.path.getsize(pdf_path),
                    entity_type="tax_refund",
                    entity_id=request_id,
                    uploaded_by=int(current_user_id)
                )
                db.add(document)
                db.flush()
                
                # KDV iadesi belgesini oluştur
                tax_document = TaxRefundDocument(
                    refund_request_id=request_id,
                    document_type="checklist",
                    document_id=document.id,
                    is_required=False
                )
                db.add(tax_document)
                
                generated_docs.append({
                    "type": "checklist",
                    "title": "KDV İadesi Kontrol Listesi",
                    "document_id": document.id,
                    "path": pdf_path
                })
            
            # İlgili adımı tamamla
            if doc_type == "application_form":
                form_step = db.query(TaxRefundStep).filter(
                    TaxRefundStep.refund_request_id == request_id,
                    TaxRefundStep.step_name.like("%form%")
                ).first()
                
                if form_step:
                    form_step.is_completed = True
                    form_step.completion_date = datetime.now()
        
        except Exception as e:
            db.rollback()
            raise HTTPException(status_code=500, detail=f"{doc_type} oluşturulurken hata: {str(e)}")
    
    db.commit()
    
    return {"message": "Belgeler başarıyla oluşturuldu", "documents": generated_docs}

@router.get("/{request_id}/timeline")
async def get_refund_timeline(
    request_id: int,
    current_user_id: str = Depends(require_token_not_blacklisted),
    db: Session = Depends(get_db)
):
    """
    KDV iadesi zaman çizelgesini getirir
    """
    request = db.query(TaxRefundRequest).filter(
        TaxRefundRequest.id == request_id
    ).first()
    
    if not request:
        raise HTTPException(status_code=404, detail="KDV iadesi talebi bulunamadı")
    
    timeline = []
    
    # Oluşturulma
    timeline.append({
        "event": "created",
        "title": "Talep Oluşturuldu",
        "date": request.created_at.isoformat() if request.created_at else None,
        "description": "KDV iadesi talebi oluşturuldu",
        "status": "completed"
    })
    
    # Gönderilme
    if request.submission_date:
        timeline.append({
            "event": "submitted",
            "title": "Talep Gönderildi",
            "date": request.submission_date.isoformat(),
            "description": "KDV iadesi talebi vergi dairesine gönderildi",
            "status": "completed"
        })
    elif request.status != "draft":
        timeline.append({
            "event": "submitted",
            "title": "Talep Gönderildi",
            "date": None,
            "description": "KDV iadesi talebi vergi dairesine gönderildi",
            "status": "completed"
        })
    
    # Onay
    if request.status in ["approved", "completed"]:
        timeline.append({
            "event": "approved",
            "title": "Talep Onaylandı",
            "date": request.approval_date.isoformat() if request.approval_date else None,
            "description": "KDV iadesi talebi vergi dairesi tarafından onaylandı",
            "status": "completed"
        })
    elif request.status == "pending":
        timeline.append({
            "event": "approved",
            "title": "Talep Onayı Bekleniyor",
            "date": None,
            "description": "KDV iadesi talebi vergi dairesi tarafından inceleniyor",
            "status": "pending"
        })
    elif request.status == "rejected":
        timeline.append({
            "event": "rejected",
            "title": "Talep Reddedildi",
            "date": request.updated_at.isoformat() if hasattr(request, 'updated_at') and request.updated_at else None,
            "description": f"KDV iadesi talebi reddedildi: {request.rejection_reason}",
            "status": "completed"
        })
    
    # Tamamlanma
    if request.status == "completed":
        timeline.append({
            "event": "completed",
            "title": "İade Tamamlandı",
            "date": request.completion_date.isoformat() if request.completion_date else None,
            "description": "KDV iadesi tamamlandı ve ödeme yapıldı",
            "status": "completed"
        })
    elif request.status == "approved":
        timeline.append({
            "event": "completed",
            "title": "Ödeme Bekleniyor",
            "date": None,
            "description": "Onaylanmış KDV iadesi için ödeme bekleniyor",
            "status": "pending"
        })
    
    # Adımlar
    steps = db.query(TaxRefundStep).filter(
        TaxRefundStep.refund_request_id == request_id
    ).order_by(TaxRefundStep.step_order).all()
    
    for step in steps:
        timeline.append({
            "event": f"step_{step.step_order}",
            "title": step.step_name,
            "date": step.completion_date.isoformat() if step.is_completed and step.completion_date else None,
            "deadline": step.deadline_date.isoformat() if step.deadline_date else None,
            "description": step.notes if step.notes else "",
            "status": "completed" if step.is_completed else "pending"
        })
    
    # Tarih sırasına göre sırala
    timeline.sort(key=lambda x: (x["date"] is None, x["date"]))
    
    return {"timeline": timeline}
