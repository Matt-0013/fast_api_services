import pytest
import importlib.util
import sys
import os

# Load order-service app dynamically
order_app_path = os.path.abspath("services/order-service/app.py")
spec = importlib.util.spec_from_file_location("order_app_module", order_app_path)
order_app_module = importlib.util.module_from_spec(spec)
sys.modules["order_app_module"] = order_app_module
spec.loader.exec_module(order_app_module)

app = order_app_module.app

from fastapi.testclient import TestClient

client = TestClient(app)


def test_health_check():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_create_order(monkeypatch):
    # Mock user validation if needed
    response = client.post("/orders", json={
        "user_id": 1,
        "product_name": "Keyboard",
        "quantity": 2,
        "price": 50.0
    })
    assert response.status_code == 201
    data = response.json()
    assert data["total_amount"] == 100.0
    assert data["status"] == "pending"
    assert "id" in data


def test_get_orders():
    response = client.get("/orders")
    assert response.status_code == 200
    assert isinstance(response.json(), list)


def test_invalid_pagination():
    response = client.get("/orders?skip=-1&limit=50")
    assert response.status_code == 400
