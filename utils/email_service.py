
from config.mailer_config import send_email

def send_verification_email(to_email: str, token: str):
    subject = "KırıktaşAPI Hesap Doğrulama"
    html_content = f"""
    <html>
        <body>
            <p>Email adresinizi doğrulamak için tıklayın:</p>
            <a href='https://kiriktasapi.com/verify-email?token={token}'>Doğrula</a>
        </body>
    </html>
    """
    send_email(subject, to_email, html_content)

def send_password_reset_email(to_email: str, token: str):
    subject = "Şifre Sıfırlama Talebi"
    html_content = f"""
    <html>
        <body>
            <h2>Şifre sıfırlama isteği</h2>
            <p>Yeni şifre oluşturmak için tıklayın:</p>
            <a href='https://kiriktasapi.com/reset-password?token={token}'>Şifreyi Sıfırla</a>
        </body>
    </html>
    """
    send_email(subject, to_email, html_content)

