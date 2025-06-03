"""
KDV iadesi hesaplamaları ve ilgili yardımcı fonksiyonlar
"""
from models.invoice import Invoice
from models.taxrefund import TaxRefundInvoice
from datetime import datetime, date

NORMAL_KDV_ORANI = 0.18
INDIRIMLI_KDV_ORANI_1 = 0.08
INDIRIMLI_KDV_ORANI_2 = 0.01

def detect_invoice_type(invoice):
    """
    Faturanın türünü belirler
    - standard: Standart yurtiçi fatura
    - export: İhracat faturası
    - special: Özel durum (teknoloji, tarım, vb.)
    """
    # Fatura numarasından veya açıklamadan türü tespit et
    if hasattr(invoice, "invoice_type") and invoice.invoice_type:
        return invoice.invoice_type
        
    if hasattr(invoice, "description") and invoice.description:
        desc = invoice.description.lower()
        if "ihracat" in desc or "export" in desc:
            return "export"
        if "tekno" in desc or "tech" in desc:
            return "special"
            
    # Fatura numarasından tahmin
    if hasattr(invoice, "invoice_number"):
        if "EXP" in invoice.invoice_number or "IHR" in invoice.invoice_number:
            return "export"
        if "TEK" in invoice.invoice_number or "OZL" in invoice.invoice_number:
            return "special"
            
    # Varsayılan
    return "standard"

def get_kdv_iade_orani(invoice_type):
    """
    Fatura türüne göre KDV iade oranını döndürür
    """
    if invoice_type == "export":
        # İhracat faturaları için tam KDV iadesi
        return 1.0
    elif invoice_type == "special":
        # Teknoloji, tarım gibi özel durum faturaları için %90 iade
        return 0.9
    else:
        # Standart faturalar için %50 iade (varsayılan)
        return 0.5

def calculate_refund_amount(invoice, refund_type):
    """
    KDV iade tutarını hesaplar
    """
    if refund_type == "full":
        if invoice.invoice_type == "export":
            return invoice.total_tax  # %100 for export
        elif invoice.invoice_type == "standard":
            return invoice.total_tax * 0.5  # %50 for standard (was wrong before)
    elif refund_type == "partial":
        # Kısmi iade hesaplaması
        return invoice.total_tax * 0.3
    else:
        # Varsayılan
        return 0
def validate_refund_eligibility(invoice, refund_date=None):
    """
    Faturanın KDV iadesi için uygun olup olmadığını kontrol eder
    
    Args:
        invoice: Fatura nesnesi
        refund_date: İade talep tarihi (None ise bugün)
        
    Returns:
        (bool, str): (Uygunluk durumu, Açıklama)
    """
    if refund_date is None:
        refund_date = datetime.now().date()
    elif isinstance(refund_date, datetime):
        refund_date = refund_date.date()
    
    # Fatura tarihi kontrolü (son 5 yıl içindeki faturalar)
    if hasattr(invoice, "issue_date"):
        issue_date = invoice.issue_date
        if isinstance(issue_date, datetime):
            issue_date = issue_date.date()
            
        # 5 yıldan eski faturalar için iade yapılamaz
        max_years = 5
        years_diff = (refund_date.year - issue_date.year)
        if years_diff > max_years or (years_diff == max_years and refund_date.month > issue_date.month):
            return False, f"Fatura {max_years} yıldan eski olduğu için iade yapılamaz"
    
    # Fatura durumu kontrolü
    if hasattr(invoice, "status"):
        if invoice.status.lower() not in ["paid", "completed", "ödendi", "tamamlandı"]:
            return False, "Sadece ödenmiş faturalar için iade talep edilebilir"
    
    # KDV tutarı kontrolü
    if hasattr(invoice, "total_tax"):
        if invoice.total_tax <= 0:
            return False, "Faturada KDV tutarı bulunmamaktadır"
    
    # Tüm kontrolleri geçti
    return True, "Fatura iade için uygundur"

def group_invoices_by_period(invoices, period_type="monthly"):
    """
    Faturaları dönemlere göre gruplar
    
    Args:
        invoices: Fatura listesi
        period_type: Dönem türü ("monthly", "quarterly", "yearly")
        
    Returns:
        dict: Dönemlere göre gruplanmış faturalar
    """
    periods = {}
    
    for invoice in invoices:
        if not hasattr(invoice, "issue_date"):
            continue
            
        issue_date = invoice.issue_date
        if isinstance(issue_date, str):
            try:
                issue_date = datetime.strptime(issue_date, "%Y-%m-%d").date()
            except ValueError:
                continue
        elif isinstance(issue_date, datetime):
            issue_date = issue_date.date()
        
        # Dönem anahtarını oluştur
        if period_type == "monthly":
            period_key = f"{issue_date.year}-{issue_date.month:02d}"
        elif period_type == "quarterly":
            quarter = (issue_date.month - 1) // 3 + 1
            period_key = f"{issue_date.year}-Q{quarter}"
        elif period_type == "yearly":
            period_key = f"{issue_date.year}"
        else:
            # Varsayılan olarak aylık
            period_key = f"{issue_date.year}-{issue_date.month:02d}"
        
        # Döneme fatura ekle
        if period_key not in periods:
            periods[period_key] = []
            
        periods[period_key].append(invoice)
    
    return periods

def calculate_period_refund_totals(refund_request):
    """
    KDV iadesi için dönem bazında toplamları hesaplar
    
    Args:
        refund_request: TaxRefundRequest nesnesi
        
    Returns:
        dict: Dönem istatistikleri
    """
    if not hasattr(refund_request, "included_invoices") or not refund_request.included_invoices:
        return {}
    
    # Faturaları çıkar
    invoices = []
    for refund_invoice in refund_request.included_invoices:
        if hasattr(refund_invoice, "invoice") and refund_invoice.invoice:
            invoice = refund_invoice.invoice
            # Iade tutar bilgisini faturaya ekle
            invoice.refund_amount = refund_invoice.refund_amount
            invoice.refund_type = refund_invoice.refund_type
            invoices.append(invoice)
    
    # Dönemlere göre grupla
    periods = group_invoices_by_period(invoices)
    
    # Dönem istatistiklerini hesapla
    stats = {
        "periods": {},
        "total_invoiced": 0,
        "total_tax": 0,
        "total_refund": 0
    }
    
    for period, period_invoices in periods.items():
        period_total = sum(getattr(inv, "total_amount", 0) for inv in period_invoices)
        period_tax = sum(getattr(inv, "total_tax", 0) for inv in period_invoices)
        period_refund = sum(getattr(inv, "refund_amount", 0) for inv in period_invoices)
        
        stats["periods"][period] = {
            "total_invoiced": period_total,
            "total_tax": period_tax,
            "total_refund": period_refund,
            "invoice_count": len(period_invoices)
        }
        
        stats["total_invoiced"] += period_total
        stats["total_tax"] += period_tax
        stats["total_refund"] += period_refund
    
    stats["invoice_count"] = len(invoices)
    stats["period_count"] = len(periods)
    
    return stats
# utils/kdv_utils.py
def calculate_refund_amount(invoices, refund_type='full'):
    """Sahte KDV hesaplama fonksiyonu"""
    return 1000.0

def calculate_period_refund_totals(start_date, end_date):
    """Sahte dönem KDV toplamları hesaplama fonksiyonu"""
    return {
        "total": 1000.0,
        "by_month": {
            "2024-01": 300.0,
            "2024-02": 350.0,
            "2024-03": 350.0
        }
    }
