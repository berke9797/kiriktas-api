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
