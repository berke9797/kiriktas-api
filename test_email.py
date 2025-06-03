from utils.email_utils import send_email
import os
from dotenv import load_dotenv

load_dotenv()

print("SMTP host:", os.getenv("SMTP_HOST"))
print("SMTP user:", os.getenv("SMTP_USER"))

send_email(
    to_email="bkiriktas97@gmail.com",
    subject="Test Maili",
    body="Bu bir testtir. Kırıktaş API sisteminden gönderilmiştir."
)
