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
