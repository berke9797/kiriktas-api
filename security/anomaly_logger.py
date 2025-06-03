from datetime import datetime
import os

def log_anomaly(ip: str, reason: str):
    timestamp = datetime.utcnow().isoformat()
    line = f"{timestamp} - {ip} - {reason}\n"
    os.makedirs("logs", exist_ok=True)
    with open("logs/anomalies.log", "a") as f:
        f.write(line)

