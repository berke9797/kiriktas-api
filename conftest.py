import pytest

# asyncio marker kaydı
def pytest_configure(config):
    config.addinivalue_line("markers", "asyncio: mark test as an asyncio coroutine")

# API base URL fixture
@pytest.fixture
def api_base_url():
    return "http://localhost:8001"
