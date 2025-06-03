# Kiriktas API routes paketi
from fastapi import APIRouter

# Boş router'lar tanımla (ImportError durumunda kullanılacak)
empty_router = APIRouter()

# Modülleri içe aktar
try:
    from routes.auth_routes import router as auth_router
except ImportError:
    auth_router = empty_router

try:
    from routes.user_routes import router as user_router
except ImportError:
    user_router = empty_router

try:
    from routes.admin_routes import router as admin_router
except ImportError:
    admin_router = empty_router

# Opsiyonel routerlar - bulunamazsa None olacak
invoice_router = None
taxrefund_router = None
document_router = None
test_router = None

# Opsiyonel modülleri içe aktarma denemeleri
try:
    from routes.invoice_routes import router as invoice_router
except ImportError:
    pass

try:
    from routes.taxrefund_routes import router as taxrefund_router
except ImportError:
    pass

try:
    from routes.document_routes import router as document_router
except ImportError:
    pass

try:
    from routes.test_routes import router as test_router
except ImportError:
    pass

# Dışa aktarılacak modüller
__all__ = [
    "auth_router",
    "user_router",
    "admin_router",
    "invoice_router",
    "taxrefund_router",
    "document_router",
    "test_router"
]
