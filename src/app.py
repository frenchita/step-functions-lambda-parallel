class InvalidOrder(Exception):
    pass


class RetryableInventoryError(Exception):
    pass


def handler(event, context):
    operation = event["operation"]
    order = event["order"]
    if operation == "inventory":
        if not order.get("orderId") or order.get("mode") == "invalid":
            raise InvalidOrder("El pedido no es válido")
        if order.get("mode") == "retry":
            raise RetryableInventoryError("Inventario no disponible en la demo")
        return {"check": "inventory", "available": True}
    if operation == "shipping":
        return {"check": "shipping", "method": "standard"}
    raise ValueError("Operación desconocida")
