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
