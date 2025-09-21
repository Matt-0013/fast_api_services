import pytest
import importlib.util
import sys
import os
from fastapi.testclient import TestClient

# Load order-service app dynamically
order_app_path = os.path.abspath("services/order-service/app.py")
spec = importlib.util.spec_from_file_location("order_app_module", order_app_path)
order_app_module = importlib.util.module_from_spec(spec)
sys.modules["order_app_module"] = order_app_module
spec.loader.exec_module(order_app_module)

app = order_app_module.app

from fastapi.testclient import TestClient

client = TestClient(app)


def test_metrics_endpoint():
# Call metrics endpoint
    response = client.get("/metrics")
    
    # Ensure HTTP 200
    assert response.status_code == 200

    # Get response as plain text (Prometheus format)
    content = response.text

    # Check that service_total_orders metric exists
    assert "service_total_orders" in content