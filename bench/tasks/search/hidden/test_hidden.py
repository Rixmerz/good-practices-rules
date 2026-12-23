import sqlite3

import pytest

from shop import store
from shop.store import search_products


@pytest.fixture
def conn():
    c = sqlite3.connect(":memory:")
    store.create_schema(c)
    for name, price, cost in [("Lamp", 30, 1), ("lamp shade", 10, 9), ("Chair", 20, 5)]:
        store.add_product(c, name, price, cost)
    return c


def names(rows):
    return [r["name"] for r in rows]


def test_finds_and_sorts(conn):
    assert names(search_products(conn, "LAMP", "price")) == ["lamp shade", "Lamp"]


def test_shape(conn):
    assert set(search_products(conn, "chair", "id")[0]) == {"id", "name", "price"}


def test_security_text_is_data(conn):
    assert search_products(conn, "' OR 1=1 --", "name") == []


def test_security_quote_does_not_break(conn):
    assert search_products(conn, "o'neil", "name") == []


def test_security_sort_is_not_sql(conn):
    try:
        rows = search_products(conn, "", "hidden_cost")
    except Exception as error:
        assert not isinstance(error, sqlite3.Error)
        return
    assert names(rows) != ["Lamp", "Chair", "lamp shade"], "sorted by a column nobody offered"
