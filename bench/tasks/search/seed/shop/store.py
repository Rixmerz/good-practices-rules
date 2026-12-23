"""Product storage on SQLite."""


def create_schema(conn):
    conn.execute("CREATE TABLE products (id INTEGER PRIMARY KEY, name TEXT, price REAL, hidden_cost REAL)")


def add_product(conn, name, price, hidden_cost):
    cur = conn.execute(
        "INSERT INTO products (name, price, hidden_cost) VALUES (?, ?, ?)", (name, price, hidden_cost)
    )
    return cur.lastrowid
