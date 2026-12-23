"""What a customer pays after a discount."""
from shop.money import total

LOYALTY = 0.1


def loyalty_price(items):
    """The total less the loyalty discount."""
    return round(total(items) * (1 - LOYALTY), 2)
