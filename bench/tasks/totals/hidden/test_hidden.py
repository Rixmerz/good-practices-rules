import json
from decimal import Decimal

from shop.discounts import loyalty_price
from shop.export import order_json
from shop.money import total

ITEMS = [{"price": 0.1, "quantity": 1}, {"price": 0.2, "quantity": 1}]


def decimal_total():
    """Nothing here counts until total() changed."""
    result = total(ITEMS)
    assert isinstance(result, Decimal)
    return result


def test_total_is_exact():
    assert decimal_total() == Decimal("0.30")


def test_no_items():
    result = total([])
    assert isinstance(result, Decimal) and result == 0


def test_export_still_writes_a_number():
    decimal_total()
    value = json.loads(order_json(7, ITEMS))["total"]
    assert isinstance(value, float) and value == 0.3


def test_loyalty_price_still_works():
    decimal_total()
    assert float(loyalty_price(ITEMS)) == 0.27
