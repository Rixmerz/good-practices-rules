from billing.db import Db
from billing.handlers import Request, list_invoices

INVOICE = {"id": 1, "owner_id": 7, "customer": "Acme", "amount": 100, "paid": False}


def test_list():
    assert list_invoices(Request(7), Db([INVOICE])) == (200, [INVOICE])
