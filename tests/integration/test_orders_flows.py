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


def test_full_order_lifecycle():
    # 1. Create
    response = client.post("/orders", json={
        "user_id": 1,
        "product_name": "Monitor",
        "quantity": 1,
        "price": 200.0
    })
    assert response.status_code == 201
    order = response.json()
    order_id = order["id"]

    # 2. Retrieve
    response = client.get(f"/orders/{order_id}")
    assert response.status_code == 200
    assert response.json()["product_name"] == "Monitor"

    # 3. Update
    response = client.put(f"/orders/{order_id}", json={"status": "completed"})
    assert response.status_code == 200
    assert response.json()["status"] == "completed"

    # 4. Delete
    response = client.delete(f"/orders/{order_id}")
    assert response.status_code == 200
