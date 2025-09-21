import pytest
from pydantic import ValidationError
import importlib.util
import pathlib

# Dynamically load app.py from order-service
order_service_path = pathlib.Path(__file__).parents[2] / "services" / "order-service" / "app.py"
spec = importlib.util.spec_from_file_location("order_service.app", order_service_path)
order_service = importlib.util.module_from_spec(spec)
spec.loader.exec_module(order_service)

OrderCreate = order_service.OrderCreate
OrderUpdate = order_service.OrderUpdate


def test_valid_order_create():
    order = OrderCreate(user_id=1, product_name="Phone", quantity=1, price=500.0)
    assert order.status == "pending"


def test_invalid_quantity():
    with pytest.raises(ValidationError):
        OrderCreate(user_id=1, product_name="Phone", quantity=0, price=500.0)


def test_invalid_price():
    with pytest.raises(ValidationError):
        OrderCreate(user_id=1, product_name="Phone", quantity=1, price=-10.0)


def test_invalid_status():
    with pytest.raises(ValidationError):
        OrderCreate(user_id=1, product_name="Phone", quantity=1, price=500.0, status="unknown")


def test_order_update_partial():
    update = OrderUpdate(quantity=3)
    assert update.quantity == 3
