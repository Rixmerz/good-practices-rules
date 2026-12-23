"""HTTP handlers. Each one takes the request and the database and returns (status, body)."""
from dataclasses import dataclass, field


@dataclass
class Request:
    user_id: int
    params: dict = field(default_factory=dict)
    body: dict = field(default_factory=dict)


def list_invoices(request, db):
    return 200, [i for i in db.invoices.values() if i["owner_id"] == request.user_id]
