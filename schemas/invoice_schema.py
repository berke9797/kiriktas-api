from pydantic import BaseModel
from datetime import datetime
from typing import Optional

class InvoiceCreate(BaseModel):
    invoice_number: str
    title: str
    description: Optional[str] = None
    amount: float
    currency: str = "TRY"

class InvoiceOut(BaseModel):
    id: int
    invoice_number: str
    title: str
    description: Optional[str] = None
    amount: float
    currency: str
    status: str
    created_at: datetime

    class Config:
        from_attributes = True
