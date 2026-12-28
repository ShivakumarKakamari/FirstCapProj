// Keep 2 decimals, matching Decimal(10,2) in db/schema.cds
export const round = (n) => Math.round((n + Number.EPSILON) * 100) / 100

export const itemTotal = (item) => round((item.quantity ?? 0) * (item.unitPrice ?? 0))

export const orderTotal = (items, discount) => {
  const sum = items.reduce((total, item) => total + itemTotal(item), 0)
  return round(sum * (1 - (discount ?? 0) / 100))
}
