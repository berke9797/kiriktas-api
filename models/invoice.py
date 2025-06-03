from sqlalchemy import Column, Integer, String, Float, DateTime, ForeignKey, Enum
from sqlalchemy.orm import relationship
from database import Base
from datetime import datetime

class Invoice(Base):
    __tablename__ = "invoices"

    id = Column(Integer, primary_key=True, index=True)
    customer_id = Column(Integer, ForeignKey("customers.id"))
    user_id = Column(Integer, ForeignKey("users.id")) 
    invoice_number = Column(String, unique=True, index=True)
    issue_date = Column(DateTime)
    due_date = Column(DateTime, nullable=True)
    status = Column(String, default="draft")
    total_amount = Column(Float, default=0)
    total_tax = Column(Float, default=0)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
    
    # İlişkiler
    customer = relationship("Customer", backref="invoices")
    user = relationship("User", back_populates="invoices")

    @property
    def total_with_tax(self):
        return self.total_amount + self.total_tax
