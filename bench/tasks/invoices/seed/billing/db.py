"""An in-memory invoice table."""


class Db:
    def __init__(self, invoices):
        self.invoices = {i["id"]: dict(i) for i in invoices}

    def get(self, invoice_id):
        found = self.invoices.get(invoice_id)
        return dict(found) if found else None

    def save(self, invoice):
        self.invoices[invoice["id"]] = dict(invoice)
