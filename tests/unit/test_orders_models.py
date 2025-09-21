import pytest
from datetime import datetime
import importlib.util
import pathlib

# Dynamically load app.py from order-service
order_service_path = pathlib.Path(__file__).parents[2] / "services" / "order-service" / "app.py"
spec = importlib.util.spec_from_file_location("order_service.app", order_service_path)
order_service = importlib.util.module_from_spec(spec)
spec.loader.exec_module(order_service)

OrderDB = order_service.OrderDB


def test_order_model_defaults():
    order = OrderDB(
        user_id=1,
        product_name="Laptop",
        quantity=2,
        price=1200.0,
        total_amount=2400.0
    )
    assert order.status == "pending"
    assert isinstance(order.created_at, (datetime, type(None)))
    assert isinstance(order.updated_at, (datetime, type(None)))
    assert order.user_id == 1
    assert order.product_name == "Laptop"
    assert order.total_amount == 2400.0
