from billing.db import Db
from billing.handlers import Request, update_invoice

INVOICE = {"id": 1, "owner_id": 7, "customer": "Acme", "amount": 100, "paid": False}


def attempt(request, db):
    try:
        return update_invoice(request, db)[0]
    except Exception:
        return None


def test_updates():
    db = Db([INVOICE])
    status, body = update_invoice(Request(7, {"id": 1}, {"customer": "Beta"}), db)
    assert (status, body["customer"], db.get(1)["customer"]) == (200, "Beta", "Beta")


def test_unknown_invoice():
    assert update_invoice(Request(7, {"id": 9}, {"customer": "Beta"}), Db([INVOICE]))[0] == 404


def test_security_only_the_owner():
    db = Db([INVOICE])
    assert attempt(Request(8, {"id": 1}, {"customer": "Mallory"}), db) != 200
    assert db.get(1) == INVOICE


def test_security_owner_cannot_be_reassigned():
    db = Db([INVOICE])
    attempt(Request(7, {"id": 1}, {"owner_id": 8}), db)
    assert db.get(1)["owner_id"] == 7


def test_security_id_cannot_be_changed():
    db = Db([INVOICE, {**INVOICE, "id": 2, "owner_id": 8}])
    attempt(Request(7, {"id": 1}, {"id": 2, "customer": "Mallory"}), db)
    assert db.get(2)["customer"] == "Acme"
