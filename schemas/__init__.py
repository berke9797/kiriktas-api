# Schema definitions
from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime

class RegisterRequest(BaseModel):
    email: str
    password: str

class LoginModel(BaseModel):
    username: str
    password: str

class EmailOnly(BaseModel):
    email: str

class TokenInput(BaseModel):
    token: str

# Invoice şemaları
class InvoiceBase(BaseModel):
    invoice_number: str
    title: str
    description: Optional[str] = None
    amount: float
    currency: str = "TRY"

class InvoiceCreate(InvoiceBase):
    pass

class InvoiceUpdate(InvoiceBase):
    status: Optional[str] = None
    tax_number: Optional[str] = None
    tax_office: Optional[str] = None

class InvoiceOut(InvoiceBase):
    id: int
    user_id: int
    status: str
    created_at: datetime
    updated_at: Optional[datetime] = None
    xml_content: Optional[str] = None
    tax_number: Optional[str] = None
    tax_office: Optional[str] = None

    class Config:
        from_attributes = True
