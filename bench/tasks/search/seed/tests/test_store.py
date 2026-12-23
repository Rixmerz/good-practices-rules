import sqlite3

from shop import store


def test_add_product():
    conn = sqlite3.connect(":memory:")
    store.create_schema(conn)
    assert store.add_product(conn, "Lamp", 10, 4) == 1
