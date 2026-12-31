type CheckEvent = {
  operation: string;
  order: { orderId?: string; mode?: string };
};

class InvalidOrder extends Error {
  override name = 'InvalidOrder';
}

class RetryableInventoryError extends Error {
  override name = 'RetryableInventoryError';
}

export const handler = async ({ operation, order }: CheckEvent) => {
  if (operation === 'inventory') {
    if (!order.orderId || order.mode === 'invalid') {
      throw new InvalidOrder('El pedido no es válido');
    }
    if (order.mode === 'retry') {
      throw new RetryableInventoryError('Inventario no disponible en la demo');
    }
    return { check: 'inventory', available: true };
  }
  if (operation === 'shipping') {
    return { check: 'shipping', method: 'standard' };
  }
  throw new Error('Operación desconocida');
};
