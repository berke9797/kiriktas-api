from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from datetime import datetime, timedelta
import random

from database import get_db
from models.taxrefund import TaxRefundRequest, TaxRefundInvoice, TaxRefundStep
from models.customer import Customer
from models.invoice import Invoice

router = APIRouter()

@router.get("/tax-refunds/generate-test-customers")
def generate_test_customers(count: int = 5, db: Session = Depends(get_db)):
    """Test müşterileri oluşturur."""
    generated = 0
    
    for i in range(count):
        customer = Customer(
            name=f"Test Müşteri {i+1}",
            tax_number=f"123456789{i}",
            tax_office=f"Test Vergi Dairesi {i+1}",
            address=f"Test Adresi {i+1}, İstanbul",
            phone=f"05551234{i:03d}",
            email=f"test{i+1}@example.com"
        )
        db.add(customer)
        generated += 1
    
    db.commit()
    return {"message": f"{generated} test müşterisi oluşturuldu."}

@router.get("/tax-refunds/generate-test-invoices")
def generate_test_invoices(count: int = 20, db: Session = Depends(get_db)):
    """Test faturaları oluşturur."""
    # Müşterileri getir
    customers = db.query(Customer).limit(5).all()
    if not customers:
        return {"message": "Önce test müşterileri oluşturun."}
    
    generated = 0
    
    for i in range(count):
        customer = random.choice(customers)
        
        invoice_date = datetime.now() - timedelta(days=random.randint(1, 90))
        
        invoice = Invoice(
            invoice_number=f"INV-2024-{i+1:04d}",
            invoice_date=invoice_date,
            customer_id=customer.id,
            supplier_name=f"Test Tedarikçi {i%5 + 1}",
            supplier_tax_number=f"987654321{i%5}",
            total_amount=random.randint(1000, 10000),
            tax_amount=random.randint(100, 1800),
            tax_rate=18,
            currency="TRY",
            status="active"
        )
        db.add(invoice)
        generated += 1
    
    db.commit()
    return {"message": f"{generated} test faturası oluşturuldu."}

@router.get("/tax-refunds/generate-test-refund-requests")
def generate_test_refund_requests(count: int = 5, db: Session = Depends(get_db)):
    """Test KDV iadesi talepleri oluşturur."""
    # Müşterileri getir
    customers = db.query(Customer).limit(5).all()
    if not customers:
        return {"message": "Önce test müşterileri oluşturun."}
    
    # Faturaları getir
    invoices = db.query(Invoice).limit(20).all()
    if not invoices:
        return {"message": "Önce test faturaları oluşturun."}
    
    generated = 0
    statuses = ["draft", "pending", "approved", "rejected", "completed"]
    
    for i in range(count):
        customer = random.choice(customers)
        
        period_start = datetime(2024, (i % 4) + 1, 1)
        period_end = datetime(2024, (i % 4) + 3, 28)
        
        # Yeni KDV iadesi talebi oluştur
        refund = TaxRefundRequest(
            customer_id=customer.id,
            reference_number=f"KDV-2024-{i+1:04d}",
            tax_period_start=period_start.date(),
            tax_period_end=period_end.date(),
            total_refund_amount=0,  # Faturalar eklendiğinde güncellenecek
            status=statuses[i % len(statuses)]
        )
        db.add(refund)
        db.flush()  # ID atanması için
        
        # Müşteriye ait faturaları bul
        customer_invoices = [inv for inv in invoices if inv.customer_id == customer.id]
        if not customer_invoices:
            customer_invoices = invoices[:3]  # Eğer yoksa, ilk 3 faturayı al
            
        # Bazı faturaları KDV iadesine ekle
        total_refund = 0
        for j, invoice in enumerate(customer_invoices[:3]):
            refund_invoice = TaxRefundInvoice(
                refund_request_id=refund.id,
                invoice_id=invoice.id,
                refund_type="full" if j % 2 == 0 else "partial",
                refund_amount=invoice.tax_amount if j % 2 == 0 else invoice.tax_amount * 0.5,
                is_verified=j < 2  # İlk iki fatura doğrulanmış
            )
            db.add(refund_invoice)
            total_refund += refund_invoice.refund_amount
        
        # Toplam iade tutarını güncelle
        refund.total_refund_amount = total_refund
        
        # Adımlar ekle
        steps = [
            TaxRefundStep(
                refund_request_id=refund.id,
                step_order=1,
                step_name="Talep Oluşturma",
                is_completed=True,
                completion_date=datetime.now() - timedelta(days=10)
            ),
            TaxRefundStep(
                refund_request_id=refund.id,
                step_order=2,
                step_name="Faturaları Doğrulama",
                is_completed=refund.status != "draft",
                completion_date=datetime.now() - timedelta(days=7) if refund.status != "draft" else None
            ),
            TaxRefundStep(
                refund_request_id=refund.id,
                step_order=3,
                step_name="Belgeleri Oluşturma",
                is_completed=refund.status not in ["draft", "pending"],
                completion_date=datetime.now() - timedelta(days=5) if refund.status not in ["draft", "pending"] else None
            ),
            TaxRefundStep(
                refund_request_id=refund.id,
                step_order=4,
                step_name="İade Onayı",
                is_completed=refund.status in ["approved", "completed"],
                completion_date=datetime.now() - timedelta(days=3) if refund.status in ["approved", "completed"] else None
            ),
            TaxRefundStep(
                refund_request_id=refund.id,
                step_order=5,
                step_name="İade Tamamlama",
                is_completed=refund.status == "completed",
                completion_date=datetime.now() - timedelta(days=1) if refund.status == "completed" else None
            )
        ]
        
        for step in steps:
            db.add(step)
        
        generated += 1
    
    db.commit()
    return {"message": f"{generated} test KDV iadesi talebi oluşturuldu."}
