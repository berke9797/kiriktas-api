from sqlalchemy import Column, Integer, String, Float, ForeignKey, DateTime, Enum, Boolean, Table
from sqlalchemy.orm import relationship
from database import Base
from datetime import datetime
import enum
import uuid

class RefundStatus(str, enum.Enum):
    DRAFT = "draft"
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"
    COMPLETED = "completed"

class RefundType(str, enum.Enum):
    FULL = "full"
    PARTIAL = "partial"

class DocumentType(str, enum.Enum):
    TAX_RETURN = "tax_return"
    APPLICATION_FORM = "application_form"
    INVOICE_LIST = "invoice_list"
    PAYMENT_PROOF = "payment_proof"
    OTHER = "other"

class TaxRefundRequest(Base):
    __tablename__ = "tax_refund_requests"

    id = Column(Integer, primary_key=True, index=True)
    customer_id = Column(Integer, ForeignKey("customers.id"), nullable=False)
    reference_number = Column(String, unique=True, index=True, nullable=False)
    tax_period_start = Column(DateTime, nullable=False)
    tax_period_end = Column(DateTime, nullable=False)
    total_refund_amount = Column(Float, nullable=False)
    status = Column(String, default=RefundStatus.DRAFT)
    submission_date = Column(DateTime, nullable=True)
    approval_date = Column(DateTime, nullable=True)
    rejection_reason = Column(String, nullable=True)
    completion_date = Column(DateTime, nullable=True)
    notes = Column(String, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    # İlişkiler
    customer = relationship("Customer", back_populates="tax_refund_requests")
    included_invoices = relationship("TaxRefundInvoice", back_populates="refund_request", cascade="all, delete-orphan")
    documents = relationship("TaxRefundDocument", back_populates="refund_request", cascade="all, delete-orphan")
    steps = relationship("TaxRefundStep", back_populates="refund_request", cascade="all, delete-orphan")

    @staticmethod
    def generate_reference_number(customer_id):
        """Benzersiz bir referans numarası oluşturur"""
        today = datetime.utcnow().strftime("%Y%m%d")
        unique_id = uuid.uuid4().hex[:6].upper()
        return f"KDV-{today}-{customer_id}-{unique_id}"

class TaxRefundInvoice(Base):
    __tablename__ = "tax_refund_invoices"

    id = Column(Integer, primary_key=True, index=True)
    refund_request_id = Column(Integer, ForeignKey("tax_refund_requests.id", ondelete="CASCADE"), nullable=False)
    invoice_id = Column(Integer, ForeignKey("invoices.id"), nullable=False)
    refund_type = Column(String, default=RefundType.FULL)
    refund_amount = Column(Float, nullable=False)
    is_verified = Column(Boolean, default=False)
    verification_date = Column(DateTime, nullable=True)
    notes = Column(String, nullable=True)
    
    # İlişkiler
    refund_request = relationship("TaxRefundRequest", back_populates="included_invoices")
    invoice = relationship("Invoice")

class TaxRefundDocument(Base):
    __tablename__ = "tax_refund_documents"

    id = Column(Integer, primary_key=True, index=True)
    refund_request_id = Column(Integer, ForeignKey("tax_refund_requests.id", ondelete="CASCADE"), nullable=False)
    document_type = Column(String, nullable=False)
    document_id = Column(Integer, ForeignKey("documents.id"), nullable=False)
    upload_date = Column(DateTime, default=datetime.utcnow)
    is_required = Column(Boolean, default=True)
    
    # İlişkiler
    refund_request = relationship("TaxRefundRequest", back_populates="documents")
    document = relationship("Document")

class TaxRefundStep(Base):
    __tablename__ = "tax_refund_steps"

    id = Column(Integer, primary_key=True, index=True)
    refund_request_id = Column(Integer, ForeignKey("tax_refund_requests.id", ondelete="CASCADE"), nullable=False)
    step_name = Column(String, nullable=False)
    step_order = Column(Integer, nullable=False)
    is_completed = Column(Boolean, default=False)
    completion_date = Column(DateTime, nullable=True)
    deadline_date = Column(DateTime, nullable=True)
    assigned_user_id = Column(Integer, ForeignKey("users.id"), nullable=True)
    notes = Column(String, nullable=True)
    
    # İlişkiler
    refund_request = relationship("TaxRefundRequest", back_populates="steps")
    assigned_user = relationship("User")
