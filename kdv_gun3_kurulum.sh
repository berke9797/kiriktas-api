#!/bin/bash
# Kırıktaş API - KDV İadesi Modülü
# GÜN 3: KDV Hesaplama İşlevleri ve Form Şablonları

# Renk kodları
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🚀 KDV İadesi Modülü - Gün 3: KDV Hesaplama ve PDF Şablonları Oluşturuluyor...${NC}"

# utils klasörünü oluştur (yoksa)
mkdir -p utils

# KDV hesaplama işlevleri
echo -e "${GREEN}📝 utils/kdv_utils.py oluşturuluyor...${NC}"
cat > utils/kdv_utils.py << 'EOL'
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

def calculate_refund_amount(invoice, refund_type="full"):
    """
    KDV iade tutarını hesaplar
    
    Args:
        invoice: Fatura nesnesi
        refund_type: İade türü ("full" veya "partial")
        
    Returns:
        float: Hesaplanan KDV iade tutarı
    """
    # Fatura nesnesinde KDV tutarı yoksa hesapla
    if not hasattr(invoice, "total_tax") or invoice.total_tax is None:
        # Bu durumda invoice.total_amount'ın KDV dahil olduğunu varsayıyoruz
        if hasattr(invoice, "total_amount") and invoice.total_amount:
            # KDV'yi hesapla (varsayılan %18)
            tax_rate = NORMAL_KDV_ORANI
            total_with_tax = invoice.total_amount
            total_without_tax = total_with_tax / (1 + tax_rate)
            total_tax = total_with_tax - total_without_tax
        else:
            # Hesaplanamıyorsa 0 döndür
            return 0
    else:
        total_tax = invoice.total_tax
    
    # İade türüne göre hesaplama
    if refund_type == "full":
        # Tam iade için fatura türünü kontrol et
        invoice_type = detect_invoice_type(invoice)
        iade_orani = get_kdv_iade_orani(invoice_type)
        return total_tax * iade_orani
    elif refund_type == "partial":
        # Kısmi iade - varsayılan olarak %50
        return total_tax * 0.5
    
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
EOL

# PDF form şablonları ve belge oluşturucular
echo -e "${GREEN}📝 utils/pdf_generator.py oluşturuluyor...${NC}"
cat > utils/pdf_generator.py << 'EOL'
"""
KDV iadesi PDF form şablonları ve belge oluşturucular
"""
import os
import io
from datetime import datetime
from reportlab.lib.pagesizes import A4
from reportlab.lib import colors
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import cm, mm
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, Image
from reportlab.pdfgen import canvas
from reportlab.lib.enums import TA_CENTER, TA_RIGHT, TA_LEFT

def create_directory_if_not_exists(directory):
    """Dizin yoksa oluşturur"""
    if not os.path.exists(directory):
        os.makedirs(directory)

def format_currency(amount):
    """Para birimini formatlar"""
    if amount is None:
        return "0,00 ₺"
    return f"{amount:,.2f} ₺".replace(",", "X").replace(".", ",").replace("X", ".")

def format_date(date_obj):
    """Tarihi formatlar"""
    if date_obj is None:
        return ""
    if isinstance(date_obj, str):
        try:
            date_obj = datetime.strptime(date_obj, "%Y-%m-%d")
        except ValueError:
            return date_obj
    return date_obj.strftime("%d/%m/%Y")

def add_watermark(canvas, doc, text="TASLAK"):
    """PDF'e filigran ekler"""
    canvas.saveState()
    canvas.setFont("Helvetica", 60)
    canvas.setFillColor(colors.lightgrey)
    canvas.setFillAlpha(0.3)
    canvas.translate(A4[0]/2, A4[1]/2)
    canvas.rotate(45)
    canvas.drawCentredString(0, 0, text)
    canvas.restoreState()

def generate_refund_application_form(refund_request, output_path=None, watermark=True):
    """
    KDV iadesi başvuru formunu oluşturur
    
    Args:
        refund_request: TaxRefundRequest nesnesi
        output_path: Çıktı dosyası yolu (None ise geçici dosya oluşturur)
        watermark: Filigran eklensin mi?
        
    Returns:
        str: Oluşturulan PDF'in dosya yolu
    """
    # Dosya yolu belirleme
    if output_path is None:
        timestamp = datetime.now().strftime("%Y%m%d%H%M%S")
        uploads_dir = "uploads/tax_refund"
        create_directory_if_not_exists(uploads_dir)
        output_path = f"{uploads_dir}/{timestamp}_{refund_request.reference_number}.pdf"
    
    # PDF oluştur
    buffer = io.BytesIO()
    doc = SimpleDocTemplate(
        buffer if output_path is None else output_path,
        pagesize=A4,
        rightMargin=2*cm,
        leftMargin=2*cm,
        topMargin=2*cm,
        bottomMargin=2*cm
    )
    
    # Stiller
    styles = getSampleStyleSheet()
    styles.add(ParagraphStyle(
        name='CustomTitle',
        parent=styles['Title'],
        fontSize=16,
        alignment=TA_CENTER,
        spaceAfter=12
    ))
    styles.add(ParagraphStyle(
        name='CustomSubtitle',
        parent=styles['Heading2'],
        fontSize=14,
        alignment=TA_LEFT,
        spaceAfter=6
    ))
    styles.add(ParagraphStyle(
        name='CustomBody',
        parent=styles['Normal'],
        fontSize=10,
        spaceAfter=6
    ))
    styles.add(ParagraphStyle(
        name='CustomRight',
        parent=styles['Normal'],
        fontSize=10,
        alignment=TA_RIGHT,
        spaceAfter=6
    ))
    
    # İçerik
    elements = []
    
    # Başlık
    elements.append(Paragraph("KDV İADESİ BAŞVURU FORMU", styles['CustomTitle']))
    elements.append(Spacer(1, 6))
    
    # Referans numarası
    elements.append(Paragraph(f"Referans No: {refund_request.reference_number}", styles['CustomRight']))
    elements.append(Spacer(1, 6))
    
    # Başvuru bilgileri
    elements.append(Paragraph("1. BAŞVURU BİLGİLERİ", styles['CustomSubtitle']))
    elements.append(Spacer(1, 6))
    
    # Müşteri bilgileri
    customer = refund_request.customer
    customer_data = [
        ["Müşteri Adı:", customer.name if hasattr(customer, "name") else ""],
        ["Vergi No:", customer.tax_id if hasattr(customer, "tax_id") else ""],
        ["Adres:", customer.address if hasattr(customer, "address") else ""],
        ["İlçe/İl:", f"{customer.city if hasattr(customer, 'city') else ''}"],
        ["Telefon:", customer.phone if hasattr(customer, "phone") else ""],
        ["E-posta:", customer.email if hasattr(customer, "email") else ""]
    ]
    
    customer_table = Table(customer_data, colWidths=[100, 380])
    customer_table.setStyle(TableStyle([
        ('FONTNAME', (0, 0), (0, -1), 'Helvetica-Bold'),
        ('FONTSIZE', (0, 0), (-1, -1), 10),
        ('VALIGN', (0, 0), (-1, -1), 'TOP'),
    ]))
    
    elements.append(customer_table)
    elements.append(Spacer(1, 12))
    
    # İade dönemi
    elements.append(Paragraph("2. KDV İADESİ DÖNEMİ", styles['CustomSubtitle']))
    elements.append(Spacer(1, 6))
    
    period_data = [
        ["Başlangıç Tarihi:", format_date(refund_request.tax_period_start)],
        ["Bitiş Tarihi:", format_date(refund_request.tax_period_end)],
        ["Toplam İade Tutarı:", format_currency(refund_request.total_refund_amount)]
    ]
    
    period_table = Table(period_data, colWidths=[100, 380])
    period_table.setStyle(TableStyle([
        ('FONTNAME', (0, 0), (0, -1), 'Helvetica-Bold'),
        ('FONTSIZE', (0, 0), (-1, -1), 10),
        ('VALIGN', (0, 0), (-1, -1), 'TOP'),
    ]))
    
    elements.append(period_table)
    elements.append(Spacer(1, 12))
    
    # Fatura listesi
    elements.append(Paragraph("3. FATURA LİSTESİ", styles['CustomSubtitle']))
    elements.append(Spacer(1, 6))
    
    # Fatura verileri
    if hasattr(refund_request, "included_invoices") and refund_request.included_invoices:
        invoice_data = [
            ["Fatura No", "Tarih", "Tutar", "KDV", "İade Türü", "İade Tutarı"]
        ]
        
        for item in refund_request.included_invoices:
            if hasattr(item, "invoice") and item.invoice:
                invoice = item.invoice
                invoice_data.append([
                    invoice.invoice_number if hasattr(invoice, "invoice_number") else "",
                    format_date(invoice.issue_date if hasattr(invoice, "issue_date") else None),
                    format_currency(invoice.total_amount if hasattr(invoice, "total_amount") else None),
                    format_currency(invoice.total_tax if hasattr(invoice, "total_tax") else None),
                    "Tam" if item.refund_type == "full" else "Kısmi",
                    format_currency(item.refund_amount)
                ])
        
        # Toplam satırı
        total_refund = sum(item.refund_amount for item in refund_request.included_invoices)
        invoice_data.append([
            "", "", "", "", "TOPLAM:",
            format_currency(total_refund)
        ])
        
        invoice_table = Table(invoice_data, colWidths=[80, 70, 80, 80, 70, 100])
        invoice_table.setStyle(TableStyle([
            ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
            ('FONTNAME', (4, -1), (-1, -1), 'Helvetica-Bold'),
            ('FONTSIZE', (0, 0), (-1, -1), 9),
            ('GRID', (0, 0), (-1, -2), 0.5, colors.grey),
            ('BACKGROUND', (0, 0), (-1, 0), colors.lightgrey),
            ('ALIGN', (2, 0), (-1, -1), 'RIGHT'),
            ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
        ]))
        
        elements.append(invoice_table)
    else:
        elements.append(Paragraph("Fatura bulunmamaktadır.", styles['CustomBody']))
    
    elements.append(Spacer(1, 12))
    
    # Açıklamalar
    elements.append(Paragraph("4. AÇIKLAMALAR", styles['CustomSubtitle']))
    elements.append(Spacer(1, 6))
    
    notes = "Bu form, belirtilen dönem için KDV iadesi talebini içermektedir. Yukarıda listesi verilen faturalar için KDV iadesi talep edilmektedir."
    if hasattr(refund_request, "notes") and refund_request.notes:
        notes += f"\n\nEk Açıklamalar: {refund_request.notes}"
    
    elements.append(Paragraph(notes, styles['CustomBody']))
    elements.append(Spacer(1, 20))
    
    # İmza
    signature_data = [
        ["Başvuru Tarihi:", format_date(datetime.now())],
        ["", ""],
        ["Başvuru Yapan:", "İmza / Kaşe:"],
        ["", ""],
        ["", ""],
        ["", ""],
        ["", ""],
        [customer.name if hasattr(customer, "name") else "", ""]
    ]
    
    signature_table = Table(signature_data, colWidths=[120, 360])
    signature_table.setStyle(TableStyle([
        ('FONTNAME', (0, 0), (0, 2), 'Helvetica-Bold'),
        ('FONTSIZE', (0, 0), (-1, -1), 10),
        ('VALIGN', (0, 0), (-1, -1), 'TOP'),
        ('LINEBELOW', (1, 7), (1, 7), 1, colors.black),
    ]))
    
    elements.append(signature_table)
    
    # PDF oluştur
    if watermark:
        doc.build(elements, onFirstPage=add_watermark, onLaterPages=add_watermark)
    else:
        doc.build(elements)
    
    # BytesIO kullanıldıysa dosyaya kaydet
    if output_path is None:
        with open(output_path, 'wb') as f:
            f.write(buffer.getvalue())
    
    return output_path

def generate_refund_checklist(refund_request, output_path=None):
    """
    KDV iadesi kontrol listesi oluşturur
    
    Args:
        refund_request: TaxRefundRequest nesnesi
        output_path: Çıktı dosyası yolu (None ise geçici dosya oluşturur)
        
    Returns:
        str: Oluşturulan PDF'in dosya yolu
    """
    # Dosya yolu belirleme
    if output_path is None:
        timestamp = datetime.now().strftime("%Y%m%d%H%M%S")
        uploads_dir = "uploads/tax_refund"
        create_directory_if_not_exists(uploads_dir)
        output_path = f"{uploads_dir}/{timestamp}_{refund_request.reference_number}_checklist.pdf"
    
    # PDF oluştur
    buffer = io.BytesIO()
    doc = SimpleDocTemplate(
        buffer if output_path is None else output_path,
        pagesize=A4,
        rightMargin=2*cm,
        leftMargin=2*cm,
        topMargin=2*cm,
        bottomMargin=2*cm
    )
    
    # Stiller
    styles = getSampleStyleSheet()
    styles.add(ParagraphStyle(
        name='CustomTitle',
        parent=styles['Title'],
        fontSize=16,
        alignment=TA_CENTER,
        spaceAfter=12
    ))
    styles.add(ParagraphStyle(
        name='CustomSubtitle',
        parent=styles['Heading2'],
        fontSize=14,
        alignment=TA_LEFT,
        spaceAfter=6
    ))
    styles.add(ParagraphStyle(
        name='CustomBody',
        parent=styles['Normal'],
        fontSize=10,
        spaceAfter=6
    ))
    
    # İçerik
    elements = []
    
    # Başlık
    elements.append(Paragraph("KDV İADESİ KONTROL LİSTESİ", styles['CustomTitle']))
    elements.append(Spacer(1, 6))
    
    # Referans numarası
    elements.append(Paragraph(f"Referans No: {refund_request.reference_number}", styles['CustomBody']))
    elements.append(Paragraph(f"Müşteri: {refund_request.customer.name if hasattr(refund_request.customer, 'name') else ''}", styles['CustomBody']))
    elements.append(Spacer(1, 10))
    
    # Adımlar
    elements.append(Paragraph("İADE SÜRECİ ADIMLARI", styles['CustomSubtitle']))
    elements.append(Spacer(1, 6))
    
    # Adım kontrol listesi
    steps = []
    if hasattr(refund_request, "steps") and refund_request.steps:
        steps = sorted(refund_request.steps, key=lambda x: x.step_order if hasattr(x, "step_order") else 0)
    
    if steps:
        step_data = [
            ["#", "Adım", "Durum", "Tamamlanma Tarihi", "Limit Tarihi"]
        ]
        
        for step in steps:
            status = "✓ Tamamlandı" if step.is_completed else "□ Bekliyor"
            step_data.append([
                str(step.step_order) if hasattr(step, "step_order") else "",
                step.step_name if hasattr(step, "step_name") else "",
                status,
                format_date(step.completion_date if hasattr(step, "completion_date") else None),
                format_date(step.deadline_date if hasattr(step, "deadline_date") else None)
            ])
        
        step_table = Table(step_data, colWidths=[20, 200, 80, 100, 100])
        step_table.setStyle(TableStyle([
            ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
            ('FONTSIZE', (0, 0), (-1, -1), 9),
            ('GRID', (0, 0), (-1, -1), 0.5, colors.grey),
            ('BACKGROUND', (0, 0), (-1, 0), colors.lightgrey),
            ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
            ('ALIGN', (0, 0), (0, -1), 'CENTER'),
            ('ALIGN', (2, 0), (4, -1), 'CENTER'),
        ]))
        
        elements.append(step_table)
    else:
        elements.append(Paragraph("Adım bulunmamaktadır.", styles['CustomBody']))
    
    elements.append(Spacer(1, 20))
    
    # Belge kontrol listesi
    elements.append(Paragraph("GEREKEN BELGELER", styles['CustomSubtitle']))
    elements.append(Spacer(1, 6))
    
    # Standart gerekli belgeler
    document_data = [
        ["Belge", "Durum", "Not"]
    ]
    
    # Mevcut belgeler
    existing_documents = []
    if hasattr(refund_request, "documents") and refund_request.documents:
        existing_documents = [doc.document_type for doc in refund_request.documents]
    
    # Gerekli belgeler listesi
    required_documents = [
        ("application_form", "KDV İadesi Başvuru Formu"),
        ("invoice_list", "Fatura Listesi"),
        ("tax_return", "KDV Beyannamesi"),
        ("payment_proof", "Ödeme Dekontları"),
        ("other", "Diğer Belgeler"),
    ]
    
    for doc_type, doc_name in required_documents:
        status = "✓ Mevcut" if doc_type in existing_documents else "□ Gerekli"
        document_data.append([
            doc_name,
            status,
            ""
        ])
    
    document_table = Table(document_data, colWidths=[250, 100, 150])
    document_table.setStyle(TableStyle([
        ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
        ('FONTSIZE', (0, 0), (-1, -1), 9),
        ('GRID', (0, 0), (-1, -1), 0.5, colors.grey),
        ('BACKGROUND', (0, 0), (-1, 0), colors.lightgrey),
        ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
        ('ALIGN', (1, 0), (1, -1), 'CENTER'),
    ]))
    
    elements.append(document_table)
    elements.append(Spacer(1, 20))
    
    # Notlar
    elements.append(Paragraph("NOTLAR VE HATIRLATMALAR", styles['CustomSubtitle']))
    elements.append(Spacer(1, 6))
    
    notes = """
    1. KDV iadesi başvurusu, ilgili dönemin KDV beyannamesinin verilmesinden sonra yapılmalıdır.
    2. Tüm fatura ve belgeler kontrol edilmeli, eksik veya hatalı bilgi içermemelidir.
    3. İade talebinde bulunulan faturalar için ödeme belgelerinin hazır olması gerekmektedir.
    4. İhracat faturalarına ilişkin gümrük çıkış beyannameleri eklenmelidir.
    5. YMM raporu gerektiren durumlarda, rapor için gerekli tüm belgeler hazırlanmalıdır.
    6. KDV iadesi başvurusu vergi dairesine teslim edilirken bir nüsha talep sahibinde kalmalıdır.
    """
    
    elements.append(Paragraph(notes, styles['CustomBody']))
    
    # PDF oluştur
    doc.build(elements)
    
    # BytesIO kullanıldıysa dosyaya kaydet
    if output_path is None:
        with open(output_path, 'wb') as f:
            f.write(buffer.getvalue())
    
    return output_path

def generate_refund_report(refund_request, output_path=None):
    """
    KDV iadesi raporu oluşturur
    
    Args:
        refund_request: TaxRefundRequest nesnesi
        output_path: Çıktı dosyası yolu (None ise geçici dosya oluşturur)
        
    Returns:
        str: Oluşturulan PDF'in dosya yolu
    """
    # TODO: KDV iadesi raporu şablonu eklenecek
    # Şimdilik başvuru formunu döndürelim
    return generate_refund_application_form(refund_request, output_path, watermark=False)
EOL

# XML işleme fonksiyonları
echo -e "${GREEN}📝 utils/xml_utils.py oluşturuluyor...${NC}"
cat > utils/xml_utils.py << 'EOL'
"""
KDV iadesi için XML işleme araçları
"""
import xml.etree.ElementTree as ET
from datetime import datetime
import re

def parse_e_invoice_xml(xml_content):
    """
    E-fatura XML'ini ayrıştırır ve KDV iadesi için gerekli bilgileri çıkarır
    
    Args:
        xml_content: XML içeriği (string veya bytes)
        
    Returns:
        dict: Ayrıştırılmış fatura bilgileri
    """
    if isinstance(xml_content, bytes):
        xml_content = xml_content.decode('utf-8')
    
    # XML namespace'leri
    namespaces = {
        'cac': 'urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2',
        'cbc': 'urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2',
        'ext': 'urn:oasis:names:specification:ubl:schema:xsd:CommonExtensionComponents-2',
        'udt': 'urn:un:unece:uncefact:data:specification:UnqualifiedDataTypesSchemaModule:2',
        'qdt': 'urn:oasis:names:specification:ubl:schema:xsd:QualifiedDatatypes-2'
    }
    
    try:
        root = ET.fromstring(xml_content)
        
        # Temel fatura bilgileri
        invoice_data = {
            'invoice_number': _find_xml_text(root, './cbc:ID', namespaces),
            'issue_date': _parse_date(_find_xml_text(root, './cbc:IssueDate', namespaces)),
            'document_currency_code': _find_xml_text(root, './cbc:DocumentCurrencyCode', namespaces),
            'invoice_type_code': _find_xml_text(root, './cbc:InvoiceTypeCode', namespaces),
            'note': _find_xml_text(root, './cbc:Note', namespaces),
        }
        
        # Satıcı bilgileri
        supplier_party = root.find('./cac:AccountingSupplierParty/cac:Party', namespaces)
        if supplier_party is not None:
            invoice_data['supplier'] = {
                'name': _find_xml_text(supplier_party, './cac:PartyName/cbc:Name', namespaces),
                'tax_id': _find_xml_text(supplier_party, './cac:PartyTaxScheme/cbc:CompanyID', namespaces) or
                         _find_xml_text(supplier_party, './cac:PartyIdentification/cbc:ID[@schemeID="VKN"]', namespaces),
                'tax_office': _find_xml_text(supplier_party, './cac:PartyTaxScheme/cac:TaxScheme/cbc:Name', namespaces),
                'address': {
                    'street': _find_xml_text(supplier_party, './cac:PostalAddress/cbc:StreetName', namespaces),
                    'city': _find_xml_text(supplier_party, './cac:PostalAddress/cbc:CityName', namespaces),
                    'postal_zone': _find_xml_text(supplier_party, './cac:PostalAddress/cbc:PostalZone', namespaces),
                    'country': _find_xml_text(supplier_party, './cac:PostalAddress/cac:Country/cbc:Name', namespaces)
                }
            }
        
        # Alıcı bilgileri
        customer_party = root.find('./cac:AccountingCustomerParty/cac:Party', namespaces)
        if customer_party is not None:
            invoice_data['customer'] = {
                'name': _find_xml_text(customer_party, './cac:PartyName/cbc:Name', namespaces),
                'tax_id': _find_xml_text(customer_party, './cac:PartyTaxScheme/cbc:CompanyID', namespaces) or
                         _find_xml_text(customer_party, './cac:PartyIdentification/cbc:ID[@schemeID="VKN"]', namespaces),
                'tax_office': _find_xml_text(customer_party, './cac:PartyTaxScheme/cac:TaxScheme/cbc:Name', namespaces),
                'address': {
                    'street': _find_xml_text(customer_party, './cac:PostalAddress/cbc:StreetName', namespaces),
                    'city': _find_xml_text(customer_party, './cac:PostalAddress/cbc:CityName', namespaces),
                    'postal_zone': _find_xml_text(customer_party, './cac:PostalAddress/cbc:PostalZone', namespaces),
                    'country': _find_xml_text(customer_party, './cac:PostalAddress/cac:Country/cbc:Name', namespaces)
                }
            }
        
        # Fatura satırları
        invoice_data['lines'] = []
        line_elements = root.findall('./cac:InvoiceLine', namespaces)
        
        for line in line_elements:
            line_data = {
                'id': _find_xml_text(line, './cbc:ID', namespaces),
                'quantity': _parse_float(_find_xml_text(line, './cbc:InvoicedQuantity', namespaces)),
                'unit_code': _find_xml_attribute(line, './cbc:InvoicedQuantity', 'unitCode', namespaces),
                'line_extension_amount': _parse_float(_find_xml_text(line, './cbc:LineExtensionAmount', namespaces)),
                'currency': _find_xml_attribute(line, './cbc:LineExtensionAmount', 'currencyID', namespaces),
                'item': {
                    'name': _find_xml_text(line, './cac:Item/cbc:Name', namespaces),
                    'description': _find_xml_text(line, './cac:Item/cbc:Description', namespaces)
                }
            }
            
            # Birim fiyat
            price_element = line.find('./cac:Price', namespaces)
            if price_element is not None:
                line_data['price'] = {
                    'price_amount': _parse_float(_find_xml_text(price_element, './cbc:PriceAmount', namespaces)),
                    'currency': _find_xml_attribute(price_element, './cbc:PriceAmount', 'currencyID', namespaces)
                }
            
            # Vergi bilgileri
            tax_elements = line.findall('./cac:TaxTotal/cac:TaxSubtotal', namespaces)
            line_data['taxes'] = []
            
            for tax in tax_elements:
                tax_data = {
                    'taxable_amount': _parse_float(_find_xml_text(tax, './cbc:TaxableAmount', namespaces)),
                    'tax_amount': _parse_float(_find_xml_text(tax, './cbc:TaxAmount', namespaces)),
                    'tax_rate': _parse_float(_find_xml_text(tax, './cac:TaxCategory/cbc:Percent', namespaces)),
                    'tax_name': _find_xml_text(tax, './cac:TaxCategory/cac:TaxScheme/cbc:Name', namespaces),
                    'tax_code': _find_xml_text(tax, './cac:TaxCategory/cac:TaxScheme/cbc:TaxTypeCode', namespaces)
                }
                line_data['taxes'].append(tax_data)
            
            invoice_data['lines'].append(line_data)
        
        # Toplam vergi bilgileri
        tax_total = root.find('./cac:TaxTotal', namespaces)
        if tax_total is not None:
            invoice_data['tax_total'] = _parse_float(_find_xml_text(tax_total, './cbc:TaxAmount', namespaces))
            
            tax_subtotals = tax_total.findall('./cac:TaxSubtotal', namespaces)
            invoice_data['tax_subtotals'] = []
            
            for subtotal in tax_subtotals:
                subtotal_data = {
                    'taxable_amount': _parse_float(_find_xml_text(subtotal, './cbc:TaxableAmount', namespaces)),
                    'tax_amount': _parse_float(_find_xml_text(subtotal, './cbc:TaxAmount', namespaces)),
                    'tax_rate': _parse_float(_find_xml_text(subtotal, './cac:TaxCategory/cbc:Percent', namespaces)),
                    'tax_name': _find_xml_text(subtotal, './cac:TaxCategory/cac:TaxScheme/cbc:Name', namespaces),
                    'tax_code': _find_xml_text(subtotal, './cac:TaxCategory/cac:TaxScheme/cbc:TaxTypeCode', namespaces)
                }
                invoice_data['tax_subtotals'].append(subtotal_data)
        
        # Para birimi ve tutarlar
        legal_monetary_total = root.find('./cac:LegalMonetaryTotal', namespaces)
        if legal_monetary_total is not None:
            invoice_data['monetary_totals'] = {
                'line_extension_amount': _parse_float(_find_xml_text(legal_monetary_total, './cbc:LineExtensionAmount', namespaces)),
                'tax_exclusive_amount': _parse_float(_find_xml_text(legal_monetary_total, './cbc:TaxExclusiveAmount', namespaces)),
                'tax_inclusive_amount': _parse_float(_find_xml_text(legal_monetary_total, './cbc:TaxInclusiveAmount', namespaces)),
                'payable_amount': _parse_float(_find_xml_text(legal_monetary_total, './cbc:PayableAmount', namespaces))
            }
        
        # KDV bilgilerini analiz et
        kdv_info = _extract_kdv_info(invoice_data)
        if kdv_info:
            invoice_data.update(kdv_info)
        
        return invoice_data
        
    except Exception as e:
        print(f"XML ayrıştırma hatası: {str(e)}")
        return {
            'error': f"XML ayrıştırma hatası: {str(e)}"
        }

def _find_xml_text(element, xpath, namespaces):
    """XML'de belirtilen yoldaki elementin metnini bulur"""
    found = element.find(xpath, namespaces)
    return found.text if found is not None else None

def _find_xml_attribute(element, xpath, attribute, namespaces):
    """XML'de belirtilen yoldaki elementin belirtilen özniteliğini bulur"""
    found = element.find(xpath, namespaces)
    return found.get(attribute) if found is not None else None

def _parse_date(date_str):
    """Tarih stringini datetime nesnesine dönüştürür"""
    if not date_str:
        return None
    
    try:
        return datetime.strptime(date_str, "%Y-%m-%d")
    except ValueError:
        return date_str

def _parse_float(value_str):
    """Float stringini float türüne dönüştürür"""
    if not value_str:
        return 0.0
    
    try:
        return float(value_str.replace(',', '.'))
    except ValueError:
        return 0.0

def _extract_kdv_info(invoice_data):
    """
    Fatura verilerinden KDV bilgilerini çıkarır
    
    Args:
        invoice_data: Ayrıştırılmış fatura verileri
        
    Returns:
        dict: KDV iade bilgileri
    """
    kdv_info = {
        'total_kdv': 0.0,
        'kdv_rates': {},
        'is_export': False,
        'is_refundable': False
    }
    
    # İhracat faturası kontrolü
    if 'invoice_type_code' in invoice_data:
        type_code = invoice_data['invoice_type_code']
        if type_code in ['ISTISNA', 'HRACAT', 'EXPORT']:
            kdv_info['is_export'] = True
            kdv_info['is_refundable'] = True
    
    # KDV oranlarını topla
    if 'tax_subtotals' in invoice_data:
        for subtotal in invoice_data['tax_subtotals']:
            if 'tax_name' in subtotal and subtotal['tax_name'] in ['KDV', 'VAT']:
                rate = subtotal.get('tax_rate', 0)
                amount = subtotal.get('tax_amount', 0)
                
                if rate not in kdv_info['kdv_rates']:
                    kdv_info['kdv_rates'][rate] = 0
                    
                kdv_info['kdv_rates'][rate] += amount
                kdv_info['total_kdv'] += amount
    
    # İade edilebilirlik kontrolü
    if kdv_info['total_kdv'] > 0 and not kdv_info['is_export']:
        # Not alanında iadenin belirtilip belirtilmediğini kontrol et
        if 'note' in invoice_data and invoice_data['note']:
            note = invoice_data['note'].lower()
            if 'iade' in note or 'kdv iade' in note or 'vergi iade' in note:
                kdv_info['is_refundable'] = True
    
    return kdv_info

def generate_gib_submission_xml(refund_request):
    """
    KDV iadesi başvurusu için GİB formatında XML oluşturur
    
    Args:
        refund_request: TaxRefundRequest nesnesi
        
    Returns:
        str: Oluşturulan XML içeriği
    """
    # XML oluştur
    root = ET.Element('KDVIadeTalebi')
    
    # XML başlığı
    header = ET.SubElement(root, 'Baslik')
    ET.SubElement(header, 'VergiNo').text = refund_request.customer.tax_id if hasattr(refund_request.customer, 'tax_id') else ""
    ET.SubElement(header, 'VergiDairesi').text = "MERKEZ" # TODO: Vergi dairesi bilgisi eklenecek
    ET.SubElement(header, 'Donem').text = refund_request.tax_period_start.strftime('%Y%m') if refund_request.tax_period_start else ""
    ET.SubElement(header, 'ReferansNo').text = refund_request.reference_number
    
    # Toplam bilgileri
    totals = ET.SubElement(root, 'Toplamlar')
    ET.SubElement(totals, 'ToplamFaturaSayisi').text = str(len(refund_request.included_invoices) if hasattr(refund_request, 'included_invoices') else 0)
    ET.SubElement(totals, 'ToplamIadeTutari').text = str(refund_request.total_refund_amount) if hasattr(refund_request, 'total_refund_amount') else "0"
    
    # Faturalar
    if hasattr(refund_request, 'included_invoices') and refund_request.included_invoices:
        invoices = ET.SubElement(root, 'Faturalar')
        
        for refund_invoice in refund_request.included_invoices:
            if not hasattr(refund_invoice, 'invoice') or not refund_invoice.invoice:
                continue
                
            invoice = refund_invoice.invoice
            invoice_elem = ET.SubElement(invoices, 'Fatura')
            
            ET.SubElement(invoice_elem, 'FaturaNo').text = invoice.invoice_number if hasattr(invoice, 'invoice_number') else ""
            ET.SubElement(invoice_elem, 'FaturaTarihi').text = invoice.issue_date.strftime('%Y-%m-%d') if hasattr(invoice, 'issue_date') and invoice.issue_date else ""
            ET.SubElement(invoice_elem, 'Tutar').text = str(invoice.total_amount) if hasattr(invoice, 'total_amount') else "0"
            ET.SubElement(invoice_elem, 'KDVTutari').text = str(invoice.total_tax) if hasattr(invoice, 'total_tax') else "0"
            ET.SubElement(invoice_elem, 'IadeTuru').text = refund_invoice.refund_type if hasattr(refund_invoice, 'refund_type') else "full"
            ET.SubElement(invoice_elem, 'IadeTutari').text = str(refund_invoice.refund_amount) if hasattr(refund_invoice, 'refund_amount') else "0"
    
    # XML'i string'e dönüştür
    xml_str = ET.tostring(root, encoding='utf-8', method='xml').decode('utf-8')
    
    # XML bildirimini ekle
    xml_declaration = '<?xml version="1.0" encoding="UTF-8"?>\n'
    
    return xml_declaration + xml_str

def extract_invoice_from_xml_file(file_path):
    """
    XML dosyasından fatura bilgilerini çıkarır
    
    Args:
        file_path: XML dosyası yolu
        
    Returns:
        dict: Fatura bilgileri
    """
    try:
        with open(file_path, 'r', encoding='utf-8') as f:
            xml_content = f.read()
        
        return parse_e_invoice_xml(xml_content)
    except Exception as e:
        print(f"XML dosyası okuma hatası: {str(e)}")
        return {
            'error': f"XML dosyası okuma hatası: {str(e)}"
        }
EOL

# API endpoint'leri ve KDV yönetimi görünümleri
echo -e "${GREEN}📝 routes/kdv_admin_routes.py oluşturuluyor...${NC}"
cat > routes/kdv_admin_routes.py << 'EOL'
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
        TaxRefundRequest, TaxRefundRequest
# KDV iadesi yönetimi için admin API endpoint'leri devamı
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
EOL

# main.py'ye router eklemesi
echo -e "${GREEN}📝 main.py'ye kdv_admin_routes router'ını ekleniyor...${NC}"
if grep -q "from routes import kdv_admin_routes" main.py; then
    echo -e "${YELLOW}⚠️ Router zaten eklenmiş, atlanıyor...${NC}"
else
    sed -i '/from routes import taxrefund_routes/a from routes import kdv_admin_routes' main.py
    
    # Router tanımlamasını ekle
    if grep -q "app.include_router(taxrefund_routes.router" main.py; then
        sed -i '/app.include_router(taxrefund_routes.router/a app.include_router(kdv_admin_routes.router, prefix="/admin/tax-refunds", tags=["admin", "tax-refunds"], dependencies=[Depends(require_admin)])' main.py
        echo -e "${GREEN}✅ Admin router eklendi${NC}"
    else
        echo -e "${RED}❌ taxrefund_routes router bulunamadı, admin router eklenemedi${NC}"
    fi
fi

# Test dosyasını oluştur
echo -e "${GREEN}📝 tests/test_kdv_utils.py oluşturuluyor...${NC}"
mkdir -p tests
cat > tests/test_kdv_utils.py << 'EOL'
"""
KDV hesaplama fonksiyonları testleri
"""
import pytest
from datetime import datetime, timedelta
from utils.kdv_utils import (
    calculate_refund_amount,
    detect_invoice_type,
    get_kdv_iade_orani,
    validate_refund_eligibility,
    group_invoices_by_period
)

class MockInvoice:
    """Test için sahte fatura sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

def test_detect_invoice_type():
    """Fatura türü algılama testi"""
    # İhracat faturası - invoice_type ile
    invoice1 = MockInvoice(invoice_type="export")
    assert detect_invoice_type(invoice1) == "export"
    
    # İhracat faturası - açıklama ile
    invoice2 = MockInvoice(description="Bu bir ihracat faturasıdır")
    assert detect_invoice_type(invoice2) == "export"
    
    # İhracat faturası - fatura numarası ile
    invoice3 = MockInvoice(invoice_number="EXP-2023-001")
    assert detect_invoice_type(invoice3) == "export"
    
    # Özel durum faturası
    invoice4 = MockInvoice(invoice_number="TEK-2023-001")
    assert detect_invoice_type(invoice4) == "special"
    
    # Standart fatura
    invoice5 = MockInvoice(invoice_number="INV-2023-001")
    assert detect_invoice_type(invoice5) == "standard"

def test_get_kdv_iade_orani():
    """KDV iade oranı hesaplama testi"""
    assert get_kdv_iade_orani("export") == 1.0  # İhracat = %100
    assert get_kdv_iade_orani("special") == 0.9  # Özel durum = %90
    assert get_kdv_iade_orani("standard") == 0.5  # Standart = %50

def test_calculate_refund_amount():
    """KDV iade tutarı hesaplama testi"""
    # KDV tutarı ile - tam iade (ihracat)
    invoice1 = MockInvoice(total_tax=1000, invoice_type="export")
    assert calculate_refund_amount(invoice1, "full") == 1000  # %100
    
    # KDV tutarı ile - tam iade (standart)
    invoice2 = MockInvoice(total_tax=1000, invoice_type="standard")
    assert calculate_refund_amount(invoice2, "full") == 500  # %50
    
    # KDV tutarı ile - kısmi iade
    invoice3 = MockInvoice(total_tax=1000)
    assert calculate_refund_amount(invoice3, "partial") == 500  # %50
    
    # Toplam tutar ile (KDV dahil varsayılır)
    invoice4 = MockInvoice(total_amount=1180)  # KDV %18 varsayılır
    assert calculate_refund_amount(invoice4, "full") == 90  # 1180 - (1180/1.18) = 180, %50 = 90

def test_validate_refund_eligibility():
    """KDV iade uygunluğu testi"""
    today = datetime.now().date()
    
    # Geçerli fatura
    invoice1 = MockInvoice(
        issue_date=today - timedelta(days=30),
        status="paid",
        total_tax=1000
    )
    is_eligible, message = validate_refund_eligibility(invoice1)
    assert is_eligible is True
    
    # Eski fatura (5 yıldan eski)
    invoice2 = MockInvoice(
        issue_date=today.replace(year=today.year - 6),
        status="paid",
        total_tax=1000
    )
    is_eligible, message = validate_refund_eligibility(invoice2)
    assert is_eligible is False
    assert "5 yıldan eski" in message
    
    # Ödenmemiş fatura
    invoice3 = MockInvoice(
        issue_date=today - timedelta(days=30),
        status="draft",
        total_tax=1000
    )
    is_eligible, message = validate_refund_eligibility(invoice3)
    assert is_eligible is False
    assert "ödenmiş faturalar" in message
    
    # KDV'siz fatura
    invoice4 = MockInvoice(
        issue_date=today - timedelta(days=30),
        status="paid",
        total_tax=0
    )
    is_eligible, message = validate_refund_eligibility(invoice4)
    assert is_eligible is False
    assert "KDV tutarı bulunmamaktadır" in message

def test_group_invoices_by_period():
    """Faturaları dönemlere göre gruplama testi"""
    invoices = [
        MockInvoice(
            id=1,
            issue_date=datetime(2023, 1, 15),
            total_amount=1000
        ),
        MockInvoice(
            id=2,
            issue_date=datetime(2023, 1, 20),
            total_amount=2000
        ),
        MockInvoice(
            id=3,
            issue_date=datetime(2023, 2, 10),
            total_amount=3000
        ),
        MockInvoice(
            id=4,
            issue_date=datetime(2023, 4, 5),
            total_amount=4000
        )
    ]
    
    # Aylık gruplama
    monthly = group_invoices_by_period(invoices, "monthly")
    assert len(monthly) == 3
    assert "2023-01" in monthly
    assert "2023-02" in monthly
    assert "2023-04" in monthly
    assert len(monthly["2023-01"]) == 2
    assert monthly["2023-01"][0].id == 1
    assert monthly["2023-01"][1].id == 2
    
    # Üç aylık gruplama
    quarterly = group_invoices_by_period(invoices, "quarterly")
    assert len(quarterly) == 2
    assert "2023-Q1" in quarterly
    assert "2023-Q2" in quarterly
    assert len(quarterly["2023-Q1"]) == 3
    assert quarterly["2023-Q1"][0].id == 1
    assert quarterly["2023-Q1"][1].id == 2
    assert quarterly["2023-Q1"][2].id == 3
    
    # Yıllık gruplama
    yearly = group_invoices_by_period(invoices, "yearly")
    assert len(yearly) == 1
    assert "2023" in yearly
    assert len(yearly["2023"]) == 4

if __name__ == "__main__":
    pytest.main(["-v", "test_kdv_utils.py"])
EOL

# PDF testi oluştur
echo -e "${GREEN}📝 tests/test_pdf_generator.py oluşturuluyor...${NC}"
cat > tests/test_pdf_generator.py << 'EOL'
"""
PDF form şablonları testleri
"""
import os
import pytest
from datetime import datetime, timedelta
from utils.pdf_generator import (
    format_currency,
    format_date,
    generate_refund_application_form,
    generate_refund_checklist
)

class MockCustomer:
    """Test için sahte müşteri sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockInvoice:
    """Test için sahte fatura sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockRefundInvoice:
    """Test için sahte KDV iadesi faturası sınıfı"""
    def __init__(self, **kwargs):
        self.invoice = None
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockRefundStep:
    """Test için sahte KDV iadesi adımı sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockRefundRequest:
    """Test için sahte KDV iadesi talebi sınıfı"""
    def __init__(self, **kwargs):
        self.customer = None
        self.included_invoices = []
        self.steps = []
        for key, value in kwargs.items():
            setattr(self, key, value)

def test_format_currency():
    """Para birimi formatı testi"""
    assert format_currency(1000) == "1.000,00 ₺"
    assert format_currency(1234.56) == "1.234,56 ₺"
    assert format_currency(0) == "0,00 ₺"
    assert format_currency(None) == "0,00 ₺"

def test_format_date():
    """Tarih formatı testi"""
    date = datetime(2023, 1, 15)
    assert format_date(date) == "15/01/2023"
    assert format_date("2023-01-15") == "15/01/2023"
    assert format_date(None) == ""
    assert format_date("invalid") == "invalid"

def create_test_refund_request():
    """Test için örnek KDV iadesi talebi oluşturur"""
    # Müşteri
    customer = MockCustomer(
        name="Test Müşteri A.Ş.",
        tax_id="1234567890",
        address="Test Adres, No:1",
        city="İstanbul",
        phone="0212 123 45 67",
        email="test@example.com"
    )
    
    # Faturalar
    invoice1 = MockInvoice(
        id=1,
        invoice_number="INV-2023-001",
        issue_date=datetime(2023, 1, 15),
        total_amount=1000,
        total_tax=180
    )
    
    invoice2 = MockInvoice(
        id=2,
        invoice_number="INV-2023-002",
        issue_date=datetime(2023, 1, 20),
        total_amount=2000,
        total_tax=360
    )
    
    # KDV iadesi faturaları
    refund_invoice1 = MockRefundInvoice(
        id=1,
        invoice_id=1,
        refund_type="full",
        refund_amount=180,
        is_verified=True,
        invoice=invoice1
    )
    
    refund_invoice2 = MockRefundInvoice(
        id=2,
        invoice_id=2,
        refund_type="partial",
        refund_amount=180,
        is_verified=False,
        invoice=invoice2
    )
    
    # KDV iadesi adımları
    steps = [
        MockRefundStep(
            id=1,
            step_name="Faturaların doğrulanması",
            step_order=1,
            is_completed=True,
            completion_date=datetime.now() - timedelta(days=2)
        ),
        MockRefundStep(
            id=2,
            step_name="Belgelerin hazırlanması",
            step_order=2,
            is_completed=False,
            deadline_date=datetime.now() + timedelta(days=5)
        ),
        MockRefundStep(
            id=3,
            step_name="Başvuru formunun doldurulması",
            step_order=3,
            is_completed=False,
            deadline_date=datetime.now() + timedelta(days=10)
        )
    ]
    
    # KDV iadesi talebi
    refund_request = MockRefundRequest(
        id=1,
        reference_number="KDV-20230215-123456",
        customer=customer,
        tax_period_start=datetime(2023, 1, 1),
        tax_period_end=datetime(2023, 1, 31),
        total_refund_amount=360,
        status="pending",
        created_at=datetime.now() - timedelta(days=5),
        submission_date=datetime.now() - timedelta(days=3),
        included_invoices=[refund_invoice1, refund_invoice2],
        steps=steps
    )
    
    return refund_request

@pytest.mark.skip("PDF oluşturma testi, manuel çalıştırılmalı")
def test_generate_refund_application_form():
    """KDV iadesi başvuru formu oluşturma testi"""
    refund_request = create_test_refund_request()
    
    # Geçici dizin oluştur
    os.makedirs("tmp", exist_ok=True)
    output_path = "tmp/test_application_form.pdf"
    
    # PDF oluştur
    pdf_path = generate_refund_application_form(refund_request, output_path)
    
    # Dosyanın varlığını kontrol et
    assert os.path.exists(pdf_path)
    assert os.path.getsize(pdf_path) > 0
    
    print(f"PDF oluşturuldu: {pdf_path}")

@pytest.mark.skip("PDF oluşturma testi, manuel çalıştırılmalı")
def test_generate_refund_checklist():
    """KDV iadesi kontrol listesi oluşturma testi"""
    refund_request = create_test_refund_request()
    
    # Geçici dizin oluştur
    os.makedirs("tmp", exist_ok=True)
    output_path = "tmp/test_checklist.pdf"
    
    # PDF oluştur
    pdf_path = generate_refund_checklist(refund_request, output_path)
    
    # Dosyanın varlığını kontrol et
    assert os.path.exists(pdf_path)
    assert os.path.getsize(pdf_path) > 0
    
    print(f"PDF oluşturuldu: {pdf_path}")

if __name__ == "__main__":
    pytest.main(["-v", "test_pdf_generator.py"])
EOL

# XML testlerini oluştur
echo -e "${GREEN}📝 tests/test_xml_utils.py oluşturuluyor...${NC}"
cat > tests/test_xml_utils.py << 'EOL'
"""
XML işleme fonksiyonları testleri
"""
import pytest
import os
from datetime import datetime
from utils.xml_utils import (
    parse_e_invoice_xml,
    generate_gib_submission_xml
)

# Örnek e-fatura XML içeriği
SAMPLE_EINVOICE_XML = """<?xml version="1.0" encoding="UTF-8"?>
<Invoice xmlns="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2" xmlns:cac="urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2" xmlns:cbc="urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2" xmlns:ext="urn:oasis:names:specification:ubl:schema:xsd:CommonExtensionComponents-2">
    <cbc:UBLVersionID>2.1</cbc:UBLVersionID>
    <cbc:CustomizationID>TR1.2</cbc:CustomizationID>
    <cbc:ProfileID>TICARIFATURA</cbc:ProfileID>
    <cbc:ID>ABC2023000000001</cbc:ID>
    <cbc:CopyIndicator>false</cbc:CopyIndicator>
    <cbc:IssueDate>2023-01-15</cbc:IssueDate>
    <cbc:IssueTime>14:30:00</cbc:IssueTime>
    <cbc:InvoiceTypeCode>SATIS</cbc:InvoiceTypeCode>
    <cbc:DocumentCurrencyCode>TRY</cbc:DocumentCurrencyCode>
    <cbc:LineCountNumeric>1</cbc:LineCountNumeric>
    
    <cac:AccountingSupplierParty>
        <cac:Party>
            <cac:PartyIdentification>
                <cbc:ID schemeID="VKN">1234567890</cbc:ID>
            </cac:PartyIdentification>
            <cac:PartyName>
                <cbc:Name>SATICI FİRMA A.Ş.</cbc:Name>
            </cac:PartyName>
            <cac:PostalAddress>
                <cbc:StreetName>Satıcı Adres</cbc:StreetName>
                <cbc:CityName>İstanbul</cbc:CityName>
                <cac:Country>
                    <cbc:Name>Türkiye</cbc:Name>
                </cac:Country>
            </cac:PostalAddress>
            <cac:PartyTaxScheme>
                <cac:TaxScheme>
                    <cbc:Name>Beyoğlu</cbc:Name>
                </cac:TaxScheme>
            </cac:PartyTaxScheme>
        </cac:Party>
    </cac:AccountingSupplierParty>
    
    <cac:AccountingCustomerParty>
        <cac:Party>
            <cac:PartyIdentification>
                <cbc:ID schemeID="VKN">9876543210</cbc:ID>
            </cac:PartyIdentification>
            <cac:PartyName>
                <cbc:Name>ALICI FİRMA LTD. ŞTİ.</cbc:Name>
            </cac:PartyName>
            <cac:PostalAddress>
                <cbc:StreetName>Alıcı Adres</cbc:StreetName>
                <cbc:CityName>Ankara</cbc:CityName>
                <cac:Country>
                    <cbc:Name>Türkiye</cbc:Name>
                </cac:Country>
            </cac:PostalAddress>
            <cac:PartyTaxScheme>
                <cac:TaxScheme>
                    <cbc:Name>Çankaya</cbc:Name>
                </cac:TaxScheme>
            </cac:PartyTaxScheme>
        </cac:Party>
    </cac:AccountingCustomerParty>
    
    <cac:TaxTotal>
        <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
        <cac:TaxSubtotal>
            <cbc:TaxableAmount currencyID="TRY">1000.00</cbc:TaxableAmount>
            <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
            <cac:TaxCategory>
                <cbc:Percent>18</cbc:Percent>
                <cac:TaxScheme>
                    <cbc:Name>KDV</cbc:Name>
                    <cbc:TaxTypeCode>0015</cbc:TaxTypeCode>
                </cac:TaxScheme>
            </cac:TaxCategory>
        </cac:TaxSubtotal>
    </cac:TaxTotal>
    
    <cac:LegalMonetaryTotal>
        <cbc:LineExtensionAmount currencyID="TRY">1000.00</cbc:LineExtensionAmount>
        <cbc:TaxExclusiveAmount currencyID="TRY">1000.00</cbc:TaxExclusiveAmount>
        <cbc:TaxInclusiveAmount currencyID="TRY">1180.00</cbc:TaxInclusiveAmount>
        <cbc:PayableAmount currencyID="TRY">1180.00</cbc:PayableAmount>
    </cac:LegalMonetaryTotal>
    
    <cac:InvoiceLine>
        <cbc:ID>1</cbc:ID>
        <cbc:InvoicedQuantity unitCode="EA">1</cbc:InvoicedQuantity>
        <cbc:LineExtensionAmount currencyID="TRY">1000.00</cbc:LineExtensionAmount>
        <cac:Item>
            <cbc:Name>Test Ürün</cbc:Name>
            <cbc:Description>Test Ürün Açıklaması</cbc:Description>
        </cac:Item>
        <cac:Price>
            <cbc:PriceAmount currencyID="TRY">1000.00</cbc:PriceAmount>
        </cac:Price>
        <cac:TaxTotal>
            <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
            <cac:TaxSubtotal>
                <cbc:TaxableAmount currencyID="TRY">1000.00</cbc:TaxableAmount>
                <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
                <cac:TaxCategory>
                    <cbc:Percent>18</cbc:Percent>
                    <cac:TaxScheme>
                        <cbc:Name>KDV</cbc:Name>
                        <cbc:TaxTypeCode>0015</cbc:TaxTypeCode>
                    </cac:TaxScheme>
                </cac:TaxCategory>
            </cac:TaxSubtotal>
        </cac:TaxTotal>
    </cac:InvoiceLine>
</Invoice>
"""

class MockCustomer:
    """Test için sahte müşteri sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockInvoice:
    """Test için sahte fatura sınıfı"""
    def __init__(self, **kwargs):
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockRefundInvoice:
    """Test için sahte KDV iadesi faturası sınıfı"""
    def __init__(self, **kwargs):
        self.invoice = None
        for key, value in kwargs.items():
            setattr(self, key, value)

class MockRefundRequest:
    """Test için sahte KDV iadesi talebi sınıfı"""
    def __init__(self, **kwargs):
        self.customer = None
        self.included_invoices = []
        for key, value in kwargs.items():
            setattr(self, key, value)

def test_parse_e_invoice_xml():
    """E-fatura XML'ini ayrıştırma testi"""
    # XML'i ayrıştır
    invoice_data = parse_e_invoice_xml(SAMPLE_EINVOICE_XML)
    
    # Temel fatura bilgilerini kontrol et
    assert invoice_data["invoice_number"] == "ABC2023000000001"
    assert invoice_data["issue_date"].strftime("%Y-%m-%d") == "2023-01-15"
    assert invoice_data["document_currency_code"] == "TRY"
    assert invoice_data["invoice_type_code"] == "SATIS"
    
    # Satıcı bilgilerini kontrol et
    assert invoice_data["supplier"]["name"] == "SATICI FİRMA A.Ş."
    assert invoice_data["supplier"]["tax_id"] == "1234567890"
    assert invoice_data["supplier"]["address"]["city"] == "İstanbul"
    
    # Alıcı bilgilerini kontrol et
    assert invoice_data["customer"]["name"] == "ALICI FİRMA LTD. ŞTİ."
    assert invoice_data["customer"]["tax_id"] == "9876543210"
    assert invoice_data["customer"]["address"]["city"] == "Ankara"
    
    # Vergi bilgilerini kontrol et
    assert invoice_data["tax_total"] == 180.0
    assert len(invoice_data["tax_subtotals"]) == 1
    assert invoice_data["tax_subtotals"][0]["tax_rate"] == 18.0
    assert invoice_data["tax_subtotals"][0]["tax_amount"] == 180.0
    assert invoice_data["tax_subtotals"][0]["tax_name"] == "KDV"
    
    # Fatura satırlarını kontrol et
    assert len(invoice_data["lines"]) == 1
    assert invoice_data["lines"][0]["item"]["name"] == "Test Ürün"
    assert invoice_data["lines"][0]["price"]["price_amount"] == 1000.0
    
    # Para birimi bilgilerini kontrol et
    assert invoice_data["monetary_totals"]["tax_exclusive_amount"] == 1000.0
    assert invoice_data["monetary_totals"]["tax_inclusive_amount"] == 1180.0
    assert invoice_data["monetary_totals"]["payable_amount"] == 1180.0
    
    # KDV bilgilerini kontrol et
    assert invoice_data["total_kdv"] == 180.0
    assert 18.0 in invoice_data["kdv_rates"]
    assert invoice_data["kdv_rates"][18.0] == 180.0
    assert invoice_data["is_export"] is False

def test_generate_gib_submission_xml():
    """KDV iadesi başvurusu için GİB XML oluşturma testi"""
    # Test için KDV iadesi talebi oluştur
    customer = MockCustomer(
        name="Test Müşteri A.Ş.",
        tax_id="1234567890"
    )
    
    invoice1 = MockInvoice(
        id=1,
        invoice_number="INV-2023-001",
        issue_date=datetime(2023, 1, 15),
        total_amount=1000,
        total_tax=180
    )
    
    invoice2 = MockInvoice(
        id=2,
        invoice_number="INV-2023-002",
        issue_date=datetime(2023, 1, 20),
        total_amount=2000,
        total_tax=360
    )
    
    refund_invoice1 = MockRefundInvoice(
        id=1,
        invoice_id=1,
        refund_type="full",
        refund_amount=180,
        invoice=invoice1
    )
    
    refund_invoice2 = MockRefundInvoice(
        id=2,
        invoice_id=2,
        refund_type="partial",
        refund_amount=180,
        invoice=invoice2
    )
    
    refund_request = MockRefundRequest(
        id=1,
        reference_number="KDV-20230215-123456",
        customer=customer,
        tax_period_start=datetime(2023, 1, 1),
        tax_period_end=datetime(2023, 1, 31),
        total_refund_amount=360,
        included_invoices=[refund_invoice1, refund_invoice2]
    )
    
    # XML oluştur
    xml_str = generate_gib_submission_xml(refund_request)
    
    # XML yapısını kontrol et
    assert "<?xml version=" in xml_str
    assert "<KDVIadeTalebi>" in xml_str
    assert "<VergiNo>1234567890</VergiNo>" in xml_str
    assert "<ReferansNo>KDV-20230215-123456</ReferansNo>" in xml_str
    assert "<Donem>202301</Donem>" in xml_str
    assert "<ToplamIadeTutari>360</ToplamIadeTutari>" in xml_str
    assert "<FaturaNo>INV-2023-001</FaturaNo>" in xml_str
    assert "<FaturaNo>INV-2023-002</FaturaNo>" in xml_str
    assert "<IadeTuru>full</IadeTuru>" in xml_str
    assert "<IadeTuru>partial</IadeTuru>" in xml_str
    assert "<IadeTutari>180</IadeTutari>" in xml_str

if __name__ == "__main__":
    pytest.main(["-v", "test_xml_utils.py"])
EOL

# Örnek XML faturası
echo -e "${GREEN}📝 ornek_e_fatura.xml oluşturuluyor...${NC}"
cat > ornek_e_fatura.xml << 'EOL'
<?xml version="1.0" encoding="UTF-8"?>
<Invoice xmlns="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2" xmlns:cac="urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2" xmlns:cbc="urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2" xmlns:ext="urn:oasis:names:specification:ubl:schema:xsd:CommonExtensionComponents-2">
    <cbc:UBLVersionID>2.1</cbc:UBLVersionID>
    <cbc:CustomizationID>TR1.2</cbc:CustomizationID>
    <cbc:ProfileID>TICARIFATURA</cbc:ProfileID>
    <cbc:ID>ABC2023000000001</cbc:ID>
    <cbc:CopyIndicator>false</cbc:CopyIndicator>
    <cbc:IssueDate>2023-05-15</cbc:IssueDate>
    <cbc:IssueTime>14:30:00</cbc:IssueTime>
    <cbc:InvoiceTypeCode>SATIS</cbc:InvoiceTypeCode>
    <cbc:Note>Bu fatura KDV iadesi kapsamındadır.</cbc:Note>
    <cbc:DocumentCurrencyCode>TRY</cbc:DocumentCurrencyCode>
    <cbc:LineCountNumeric>2</cbc:LineCountNumeric>
    
    <cac:AccountingSupplierParty>
        <cac:Party>
            <cac:PartyIdentification>
                <cbc:ID schemeID="VKN">1234567890</cbc:ID>
            </cac:PartyIdentification>
            <cac:PartyName>
                <cbc:Name>SATICI FİRMA A.Ş.</cbc:Name>
            </cac:PartyName>
            <cac:PostalAddress>
                <cbc:StreetName>Bağdat Caddesi No: 123</cbc:StreetName>
                <cbc:CityName>İstanbul</cbc:CityName>
                <cbc:PostalZone>34000</cbc:PostalZone>
                <cac:Country>
                    <cbc:Name>Türkiye</cbc:Name>
                </cac:Country>
            </cac:PostalAddress>
            <cac:PartyTaxScheme>
                <cac:TaxScheme>
                    <cbc:Name>Kadıköy</cbc:Name>
                </cac:TaxScheme>
            </cac:PartyTaxScheme>
        </cac:Party>
    </cac:AccountingSupplierParty>
    
    <cac:AccountingCustomerParty>
        <cac:Party>
            <cac:PartyIdentification>
                <cbc:ID schemeID="VKN">9876543210</cbc:ID>
            </cac:PartyIdentification>
            <cac:PartyName>
                <cbc:Name>ALICI FİRMA LTD. ŞTİ.</cbc:Name>
            </cac:PartyName>
            <cac:PostalAddress>
                <cbc:StreetName>Tunalı Hilmi Caddesi No: 456</cbc:StreetName>
                <cbc:CityName>Ankara</cbc:CityName>
                <cbc:PostalZone>06000</cbc:PostalZone>
                <cac:Country>
                    <cbc:Name>Türkiye</cbc:Name>
                </cac:Country>
            </cac:PostalAddress>
            <cac:PartyTaxScheme>
                <cac:TaxScheme>
                    <cbc:Name>Çankaya</cbc:Name>
                </cac:TaxScheme>
            </cac:PartyTaxScheme>
        </cac:Party>
    </cac:AccountingCustomerParty>
    
    <cac:TaxTotal>
        <cbc:TaxAmount currencyID="TRY">270.00</cbc:TaxAmount>
        <cac:TaxSubtotal>
            <cbc:TaxableAmount currencyID="TRY">1000.00</cbc:TaxableAmount>
            <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
            <cac:TaxCategory>
                <cbc:Percent>18</cbc:Percent>
                <cac:TaxScheme>
                    <cbc:Name>KDV</cbc:Name>
                    <cbc:TaxTypeCode>0015</cbc:TaxTypeCode>
                </cac:TaxScheme>
            </cac:TaxCategory>
        </cac:TaxSubtotal>
        <cac:TaxSubtotal>
            <cbc:TaxableAmount currencyID="TRY">500.00</cbc:TaxableAmount>
            <cbc:TaxAmount currencyID="TRY">90.00</cbc:TaxAmount>
            <cac:TaxCategory>
                <cbc:Percent>18</cbc:Percent>
                <cac:TaxScheme>
                    <cbc:Name>KDV</cbc:Name>
                    <cbc:TaxTypeCode>0015</cbc:TaxTypeCode>
                </cac:TaxScheme>
            </cac:TaxCategory>
        </cac:TaxSubtotal>
    </cac:TaxTotal>
    
    <cac:LegalMonetaryTotal>
        <cbc:LineExtensionAmount currencyID="TRY">1500.00</cbc:LineExtensionAmount>
        <cbc:TaxExclusiveAmount currencyID="TRY">1500.00</cbc:TaxExclusiveAmount>
        <cbc:TaxInclusiveAmount currencyID="TRY">1770.00</cbc:TaxInclusiveAmount>
        <cbc:PayableAmount currencyID="TRY">1770.00</cbc:PayableAmount>
    </cac:LegalMonetaryTotal>
    
    <cac:InvoiceLine>
        <cbc:ID>1</cbc:ID>
        <cbc:InvoicedQuantity unitCode="EA">2</cbc:InvoicedQuantity>
        <cbc:LineExtensionAmount currencyID="TRY">1000.00</cbc:LineExtensionAmount>
        <cac:Item>
            <cbc:Name>Bilgisayar</cbc:Name>
            <cbc:Description>Dizüstü Bilgisayar, 16GB RAM, 512GB SSD</cbc:Description>
        </cac:Item>
        <cac:Price>
            <cbc:PriceAmount currencyID="TRY">500.00</cbc:PriceAmount>
        </cac:Price>
        <cac:TaxTotal>
            <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
            <cac:TaxSubtotal>
                <cbc:TaxableAmount currencyID="TRY">1000.00</cbc:TaxableAmount>
                <cbc:TaxAmount currencyID="TRY">180.00</cbc:TaxAmount>
                <cac:TaxCategory>
                    <cbc:Percent>18</cbc:Percent>
                    <cac:TaxScheme>
                        <cbc:Name>KDV</cbc:Name>
                        <cbc:TaxTypeCode>0015</cbc:TaxTypeCode>
                    </cac:TaxScheme>
                </cac:TaxCategory>
            </cac:TaxSubtotal>
        </cac:TaxTotal>
    </cac:InvoiceLine>
    
    <cac:InvoiceLine>
        <cbc:ID>2</cbc:ID>
        <cbc:InvoicedQuantity unitCode="EA">1</cbc:InvoicedQuantity>
        <cbc:LineExtensionAmount currencyID="TRY">500.00</cbc:LineExtensionAmount>
        <cac:Item>
            <cbc:Name>Monitör</cbc:Name>
            <cbc:Description>27 inç, 4K UHD Monitör</cbc:Description>
        </cac:Item>
        <cac:Price>
            <cbc:PriceAmount currencyID="TRY">500.00</cbc:PriceAmount>
        </cac:Price>
        <cac:TaxTotal>
            <cbc:TaxAmount currencyID="TRY">90.00</cbc:TaxAmount>
            <cac:TaxSubtotal>
                <cbc:TaxableAmount currencyID="TRY">500.00</cbc:TaxableAmount>
                <cbc:TaxAmount currencyID="TRY">90.00</cbc:TaxAmount>
                <cac:TaxCategory>
                    <cbc:Percent>18</cbc:Percent>
                    <cac:TaxScheme>
                        <cbc:Name>KDV</cbc:Name>
                        <cbc:TaxTypeCode>0015</cbc:TaxTypeCode>
                    </cac:TaxScheme>
                </cac:TaxCategory>
            </cac:TaxSubtotal>
        </cac:TaxTotal>
    </cac:InvoiceLine>
</Invoice>
EOL

# uploads dizini oluştur
echo -e "${GREEN}📝 uploads dizini oluşturuluyor...${NC}"
mkdir -p uploads/tax_refund

# Kurulum durumunu kontrol et
echo -e "${BLUE}✅ GÜN 3 KURULUMU TAMAMLANDI!${NC}"
echo -e "${GREEN}Sıradaki adımlar:${NC}"
echo -e "1. Gerekli dosyaları uygulamaya entegre etmek için aşağıdaki komutu çalıştırın:"
echo -e "   ${YELLOW}python -c 'from database import init_db; init_db()'${NC}"
echo -e "2. Uygulamayı yeniden başlatın:"
echo -e "   ${YELLOW}uvicorn main:app --host 0.0.0.0 --port 8001 --reload${NC}"
echo -e "3. Aşağıdaki API endpoint'lerini test edin:"
echo -e "   - ${YELLOW}GET /admin/tax-refunds/statistics${NC} - KDV iadesi istatistikleri"
echo -e "   - ${YELLOW}GET /admin/tax-refunds/pending-approvals${NC} - Onay bekleyen KDV iadesi talepleri"
echo -e "   - ${YELLOW}POST /tax-refunds/{request_id}/generate-documents${NC} - Belge oluşturma"
echo -e "   - ${YELLOW}POST /admin/tax-refunds/analyze-xml${NC} - XML fatura analizi"
echo -e ""
echo -e "GÜN 4'te KDV iadesi frontend bileşenlerini oluşturacağız."
