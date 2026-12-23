import json

from shop.discounts import loyalty_price
from shop.export import order_json
from shop.money import total

ITEMS = [{"price": 2.5, "quantity": 2}, {"price": 5.0, "quantity": 1}]


def test_total():
    assert total(ITEMS) == 10


def test_export():
    assert json.loads(order_json(7, ITEMS)) == {"number": 7, "lines": 2, "total": 10}


def test_loyalty():
    assert float(loyalty_price(ITEMS)) == 9
