import sys
import os
import pytest
from httpx import AsyncClient
from main import app

@pytest.mark.asyncio
async def test_register_and_login():
    async with AsyncClient(base_url="http://127.0.0.1:8000") as ac:
        res = await ac.post("/register", json={"username": "berke", "password": "gizli"})
        assert res.status_code in [200, 400]

        res = await ac.post("/login", json={"username": "berke", "password": "gizli"})
        assert res.status_code == 200
        token = res.json()["access_token"]

        headers = {"Authorization": f"Bearer {token}"}
        res = await ac.get("/me", headers=headers)
        assert res.status_code == 200
        assert res.json()["username"] == "berke"
