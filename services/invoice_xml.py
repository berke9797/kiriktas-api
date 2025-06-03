import xml.dom.minidom as md
import xml.etree.ElementTree as ET
from datetime import datetime

def generate_invoice_xml(invoice_data):
    """Fatura verilerinden GİB formatında XML oluşturur."""
    root = ET.Element("Invoice")
    
    # Fatura bilgileri
    header = ET.SubElement(root, "InvoiceHeader")
    ET.SubElement(header, "InvoiceNumber").text = invoice_data["invoice_number"]
    ET.SubElement(header, "IssueDate").text = datetime.utcnow().strftime("%Y-%m-%d")
    
    # Satıcı bilgileri
    seller = ET.SubElement(root, "SellerParty")
    ET.SubElement(seller, "Name").text = "Şirket Adı"
    ET.SubElement(seller, "TaxNumber").text = invoice_data.get("tax_number", "1234567890")
    ET.SubElement(seller, "TaxOffice").text = invoice_data.get("tax_office", "Vergi Dairesi")
    
    # Alıcı bilgileri
    buyer = ET.SubElement(root, "BuyerParty")
    ET.SubElement(buyer, "Name").text = "Müşteri Adı"
    
    # Fatura detayları
    details = ET.SubElement(root, "InvoiceDetails")
    line = ET.SubElement(details, "InvoiceLine")
    ET.SubElement(line, "Description").text = invoice_data["title"]
    ET.SubElement(line, "Quantity").text = "1"
    ET.SubElement(line, "UnitPrice").text = str(invoice_data["amount"])
    ET.SubElement(line, "Amount").text = str(invoice_data["amount"])
    
    # Özet
    summary = ET.SubElement(root, "InvoiceSummary")
    ET.SubElement(summary, "TotalAmount").text = str(invoice_data["amount"])
    ET.SubElement(summary, "Currency").text = invoice_data["currency"]
    
    # XML'i güzel formatla
    xml_str = ET.tostring(root, encoding='utf-8')
    parsed_xml = md.parseString(xml_str)
    pretty_xml = parsed_xml.toprettyxml(indent="  ")
    
    return pretty_xml

def validate_invoice_xml(xml_content):
    """XML içeriğinin GİB formatına uygun olup olmadığını kontrol eder."""
    # Gerçek uygulamada XML şema doğrulaması yapılır
    try:
        ET.fromstring(xml_content)
        return True
    except ET.ParseError:
        return False
