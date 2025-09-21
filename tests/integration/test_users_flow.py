# tests/integration/test_users_flow.py

import pytest
from httpx import AsyncClient
from httpx._transports.asgi import ASGITransport
from pathlib import Path
import importlib.util

# ------------------------------
# Resolve project root correctly (two levels up from this file)
# ------------------------------
project_root = Path(__file__).resolve().parents[2]  # <-- IMPORTANT: parents[2] (project root)
services_dir = project_root / "services"

# Try possible user-service folder names (hyphen or underscore)
candidate_paths = [
    services_dir / "user-service" / "app.py",
    services_dir / "user_service" / "app.py",
]

user_app_path = None
for p in candidate_paths:
    if p.exists():
        user_app_path = p
        break

if user_app_path is None:
    # helpful error so you can see what was looked for
    raise FileNotFoundError(
        "Could not find user-service app.py. Checked:\n  " +
        "\n  ".join(str(p) for p in candidate_paths)
    )

# Dynamically import user-service app.py
spec_app = importlib.util.spec_from_file_location("user_service_app", str(user_app_path))
if spec_app is None or spec_app.loader is None:
    raise ImportError(f"Unable to load spec for {user_app_path}")

user_app = importlib.util.module_from_spec(spec_app)
spec_app.loader.exec_module(user_app)

# Grab objects from the service module
app = getattr(user_app, "app")
Base = getattr(user_app, "Base")
engine = getattr(user_app, "engine")

# ------------------------------
# Fixture to create tables before tests (module/session scope)
# ------------------------------
@pytest.fixture(scope="module", autouse=True)
def setup_database():
    # Create tables for the user service DB
    Base.metadata.create_all(bind=engine)
    yield
    # Cleanup (optional) - drop tables to leave DB clean
    Base.metadata.drop_all(bind=engine)

# ------------------------------
# Tests (kept the same flow you provided)
# ------------------------------
@pytest.mark.asyncio
async def test_create_and_get_user():
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as ac:
        # Step 1: Create a new user
        user_payload = {
            "email": "testuser@example.com",
            "username": "testuser",
            "full_name": "Test User"
        }
        create_response = await ac.post("/users", json=user_payload)
        assert create_response.status_code == 201
        created_user = create_response.json()
        assert created_user["email"] == user_payload["email"]
        assert created_user["username"] == user_payload["username"]

        # Step 2: Fetch the created user by email (using your existing endpoint)
        # If your endpoint supports querying by email via /users?email=..., the test will use it
        get_response = await ac.get(f"/users?email={user_payload['email']}&limit=1&offset=0")
        assert get_response.status_code == 200
        users_list = get_response.json()
        assert len(users_list) == 1
        fetched_user = users_list[0]
        assert fetched_user["email"] == user_payload["email"]
        assert fetched_user["username"] == user_payload["username"]
        assert fetched_user["full_name"] == user_payload["full_name"]


@pytest.mark.asyncio
async def test_create_multiple_users_and_list():
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as ac:
        users_payload = [
            {"email": "user1@example.com", "username": "user1", "full_name": "User One"},
            {"email": "user2@example.com", "username": "user2", "full_name": "User Two"}
        ]
        for payload in users_payload:
            resp = await ac.post("/users", json=payload)
            assert resp.status_code == 201

        # List all users with limit/offset
        list_response = await ac.get("/users?limit=10&offset=0")
        assert list_response.status_code == 200
        all_users = list_response.json()
        assert len(all_users) >= 2
