"""
KDV iadesi yönetimi için admin API endpoint'leri
"""
from fastapi import APIRouter, Depends, HTTPException, Query, UploadFile, File
from sqlalchemy.orm import Session
from sqlalchemy import func, desc
from typing import List, Optional, Dict, Any
from datetime import datetime, date, timedelta
import os

from database import get_db
from models.taxrefund import TaxRefundRequest, TaxRefundInvoice, TaxRefundDocument, TaxRefundStep
from models.invoice import Invoice
from models.customer import Customer
from models.document import Document
from security.token_guard import require_token_not_blacklisted
from security.access_control import require_admin

router = APIRouter()

@router.get("/statistics")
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
        TaxRefundRequest, Customer.id == TaxRefundRequest.customer_id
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

@router.get("/pending-approvals")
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
        desc(TaxRefundRequest.created_at)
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
    
    # Tüm adımları tamamla
    steps = db.query(TaxRefundStep).filter(
        TaxRefundStep.refund_request_id == request_id
    ).all()
    
    for step in steps:
        step.is_completed = True
        if not hasattr(step, 'completion_date') or not step.completion_date:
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
    
    # Sahte XML analiz sonucu
    invoice_data = {
        "invoice_number": "XML12345",
        "invoice_date": "2024-05-01",
        "supplier_name": "XML Tedarikçisi A.Ş.",
        "supplier_tax_number": "1234567890",
        "total_amount": 1180.00,
        "tax_amount": 180.00,
        "tax_rate": 18,
        "items": [
            {
                "name": "Ürün A",
                "quantity": 2,
                "unit_price": 500.00,
                "total": 1000.00,
                "tax": 180.00
            }
        ]
    }
    
    return invoice_data
