import pytest
import importlib.util
import sys
import os

# Load user-service app dynamically
user_app_path = os.path.abspath("services/user-service/app.py")
spec = importlib.util.spec_from_file_location("user_app_module", user_app_path)
user_app_module = importlib.util.module_from_spec(spec)
sys.modules["user_app_module"] = user_app_module
spec.loader.exec_module(user_app_module)

app = user_app_module.app

from fastapi.testclient import TestClient

client = TestClient(app)

@pytest.fixture(scope="module", autouse=True)
def setup_database():
    # Create tables for tests
    user_app_module.Base.metadata.create_all(bind=user_app_module.engine)
    yield
    user_app_module.Base.metadata.drop_all(bind=user_app_module.engine)


def test_create_user():
    response = client.post("/users", json={
        "email": "test@example.com",
        "username": "testuser",
        "full_name": "Test User"
    })
    assert response.status_code == 201
    data = response.json()
    assert data["email"] == "test@example.com"
    assert data["username"] == "testuser"


def test_get_users():
    response = client.get("/users")
    assert response.status_code == 200
    users = response.json()
    assert isinstance(users, list)
