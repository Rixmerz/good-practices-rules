"""Sums of prices."""


def total(items):
    """The sum of price times quantity of the items."""
    return sum(item["price"] * item["quantity"] for item in items)
