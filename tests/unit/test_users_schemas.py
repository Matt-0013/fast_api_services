import pytest
from pydantic import ValidationError
import importlib.util
import pathlib

# Dynamically load app.py from user-service
user_service_path = pathlib.Path(__file__).parents[2] / "services" / "user-service" / "app.py"
spec = importlib.util.spec_from_file_location("user_service.app", user_service_path)
user_service = importlib.util.module_from_spec(spec)
spec.loader.exec_module(user_service)

UserCreate = user_service.UserCreate


def test_valid_user_schema():
    user = UserCreate(
        email="valid@example.com",
        username="validuser",
        full_name="Valid User"
    )
    assert user.email == "valid@example.com"


def test_invalid_email_schema():
    with pytest.raises(ValidationError):
        UserCreate(
            email="invalid-email",
            username="baduser",
            full_name="Invalid User"
        )
