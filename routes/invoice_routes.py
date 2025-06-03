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
