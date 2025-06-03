from fastapi import FastAPI
from starlette.middleware.base import BaseHTTPMiddleware

class SecureHeadersMiddleware(BaseHTTPMiddleware):
    async def dispatch(self, request, call_next):
        response = await call_next(request)
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Strict-Transport-Security"] = "max-age=63072000; includeSubDomains; preload"
        return response

def apply_security(app: FastAPI):
    app.add_middleware(SecureHeadersMiddleware)
