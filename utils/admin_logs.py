def get_logs():
    logs = {"codes": [], "tokens": []}
    for name, path in {"codes": "db/verification_codes.db", "tokens": "db/reset_tokens.db"}.items():
        try:
            import sqlite3
            conn = sqlite3.connect(path)
            c = conn.cursor()
            c.execute("SELECT * FROM " + name)
            logs[name] = c.fetchall()
            conn.close()
        except:
            pass
    return logs
