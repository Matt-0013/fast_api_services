from datetime import datetime
import importlib.util
import pathlib

# Dynamically load app.py from user-service
user_service_path = pathlib.Path(__file__).parents[2] / "services" / "user-service" / "app.py"
spec = importlib.util.spec_from_file_location("user_service.app", user_service_path)
user_service = importlib.util.module_from_spec(spec)
spec.loader.exec_module(user_service)

UserDB = user_service.UserDB


def test_user_model_defaults():
    user = UserDB(
        email="test@example.com",
        username="tester",
        full_name="Test User"
    )
    assert user.email == "test@example.com"
    assert user.username == "tester"
    assert user.full_name == "Test User"
    assert isinstance(user.created_at, datetime)
    assert isinstance(user.updated_at, datetime)
