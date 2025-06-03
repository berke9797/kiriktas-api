# Basit bir bellek içi kara liste implementasyonu
token_blacklist = set()

def blacklist_token(token: str) -> None:
    """Token'ı kara listeye ekler"""
    token_blacklist.add(token)

def is_token_blacklisted(token: str) -> bool:
    """Token'ın kara listede olup olmadığını kontrol eder"""
    return token in token_blacklist
