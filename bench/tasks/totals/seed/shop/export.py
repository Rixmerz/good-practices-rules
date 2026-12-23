"""Orders as JSON, for the warehouse."""
import json

from shop.money import total


def order_json(number, items):
    """The warehouse reads `total` as a JSON number."""
    return json.dumps({"number": number, "lines": len(items), "total": total(items)})
