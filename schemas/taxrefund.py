from pydantic import BaseModel, validator
from typing import List, Optional, Union
from datetime import datetime
from enum import Enum

# Enum sınıfları
class RefundStatus(str, Enum):
    DRAFT = "draft"
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"
    COMPLETED = "completed"

class RefundType(str, Enum):
    FULL = "full"
    PARTIAL = "partial"

class DocumentType(str, Enum):
    TAX_RETURN = "tax_return"
    APPLICATION_FORM = "application_form"
    INVOICE_LIST = "invoice_list"
    PAYMENT_PROOF = "payment_proof"
    OTHER = "other"

# Temel şemalar
class TaxRefundInvoiceBase(BaseModel):
    invoice_id: int
    refund_type: RefundType = RefundType.FULL
    notes: Optional[str] = None

class TaxRefundInvoiceCreate(TaxRefundInvoiceBase):
    pass

class TaxRefundDocumentBase(BaseModel):
    document_id: int
    document_type: DocumentType
    is_required: bool = True

class TaxRefundDocumentCreate(TaxRefundDocumentBase):
    pass

class TaxRefundStepBase(BaseModel):
    step_name: str
    step_order: int
    deadline_date: Optional[datetime] = None
    assigned_user_id: Optional[int] = None
    notes: Optional[str] = None

class TaxRefundStepCreate(TaxRefundStepBase):
    pass

# Temel KDV iadesi şeması
class TaxRefundRequestBase(BaseModel):
    customer_id: int
    tax_period_start: datetime
    tax_period_end: datetime
    notes: Optional[str] = None

class TaxRefundRequestCreate(TaxRefundRequestBase):
    invoices: List[TaxRefundInvoiceCreate]

class TaxRefundRequestUpdate(BaseModel):
    notes: Optional[str] = None
    status: Optional[RefundStatus] = None
    rejection_reason: Optional[str] = None

# Çıktı şemaları
class TaxRefundInvoiceOut(TaxRefundInvoiceBase):
    id: int
    refund_request_id: int
    refund_amount: float
    is_verified: bool
    verification_date: Optional[datetime]
    
    class Config:
        from_attributes = True

class TaxRefundDocumentOut(TaxRefundDocumentBase):
    id: int
    refund_request_id: int
    upload_date: datetime
    
    class Config:
        from_attributes = True

class TaxRefundStepOut(TaxRefundStepBase):
    id: int
    refund_request_id: int
    is_completed: bool
    completion_date: Optional[datetime]
    
    class Config:
        from_attributes = True

class TaxRefundRequestOut(TaxRefundRequestBase):
    id: int
    reference_number: str
    total_refund_amount: float
    status: RefundStatus
    submission_date: Optional[datetime]
    approval_date: Optional[datetime]
    rejection_reason: Optional[str]
    completion_date: Optional[datetime]
    created_at: datetime
    updated_at: datetime
    
    class Config:
        from_attributes = True

class TaxRefundRequestDetailOut(TaxRefundRequestOut):
    included_invoices: List[TaxRefundInvoiceOut] = []
    documents: List[TaxRefundDocumentOut] = []
    steps: List[TaxRefundStepOut] = []
    
    class Config:
        from_attributes = True
