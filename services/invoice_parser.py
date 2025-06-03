import xml.etree.ElementTree as ET

def parse_invoice_xml(xml_content: bytes) -> dict:
    root = ET.fromstring(xml_content)

    ns = {
        "cbc": "urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2",
        "cac": "urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2"
    }

    invoice_data = {
        "fatura_no": root.findtext(".//cbc:ID", namespaces=ns),
        "tarih": root.findtext(".//cbc:IssueDate", namespaces=ns),
        "satici_unvan": root.findtext(".//cac:AccountingSupplierParty//cbc:Name", namespaces=ns),
        "alici_unvan": root.findtext(".//cac:AccountingCustomerParty//cbc:Name", namespaces=ns),
        "toplam_tutar": root.findtext(".//cac:LegalMonetaryTotal//cbc:PayableAmount", namespaces=ns),
        "parabirimi": root.find(".//cac:LegalMonetaryTotal//cbc:PayableAmount", namespaces=ns).attrib.get("currencyID", "TRY"),
        "satirlar": []
    }

    line_items = root.findall(".//cac:InvoiceLine", namespaces=ns)

    for item in line_items:
        description = item.findtext(".//cbc:Name", namespaces=ns)
        quantity = item.findtext(".//cbc:InvoicedQuantity", namespaces=ns)
        price = item.findtext(".//cbc:PriceAmount", namespaces=ns)
        tax_percent = item.findtext(".//cbc:Percent", namespaces=ns)
        tax_amount = item.findtext(".//cbc:TaxAmount", namespaces=ns)

        invoice_data["satirlar"].append({
            "aciklama": description,
            "miktar": float(quantity or 0),
            "birim_fiyat": float(price or 0),
            "kdv_orani": float(tax_percent or 0),
            "kdv_tutari": float(tax_amount or 0),
        })

    return invoice_data

