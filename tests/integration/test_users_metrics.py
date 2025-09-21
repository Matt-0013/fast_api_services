import pytest
import importlib.util
import sys
import os
from fastapi.testclient import TestClient

# Load user-service app dynamically
user_app_path = os.path.abspath("services/user-service/app.py")
spec = importlib.util.spec_from_file_location("user_app_module", user_app_path)
user_app_module = importlib.util.module_from_spec(spec)
sys.modules["user_app_module"] = user_app_module
spec.loader.exec_module(user_app_module)

app = user_app_module.app

from fastapi.testclient import TestClient

client = TestClient(app)


def test_metrics_endpoint():
    response = client.get("/metrics")
    
    # Ensure HTTP 200
    assert response.status_code == 200

    # Get response as plain text (Prometheus format)
    content = response.text

    # Check that service_total_users metric exists
    assert "service_total_users" in content