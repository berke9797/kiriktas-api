# 🔒 Basit RAM tabanlı token kara listesi
token_blacklist = set()

def add_to_blacklist(token: str):
    token_blacklist.add(token)

def is_token_blacklisted(token: str) -> bool:
    return token in token_blacklist
