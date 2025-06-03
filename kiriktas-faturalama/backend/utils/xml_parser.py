import xml.etree.ElementTree as ET

def parse_invoice(xml_bytes):
    root = ET.fromstring(xml_bytes)
    ns = {"cbc": "urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2"}
    return {
        "uuid": root.findtext(".//cbc:UUID", namespaces=ns),
        "tarih": root.findtext(".//cbc:IssueDate", namespaces=ns),
        "tip": root.findtext(".//cbc:InvoiceTypeCode", namespaces=ns),
        "senaryo": root.findtext(".//cbc:ProfileID", namespaces=ns)
    }
