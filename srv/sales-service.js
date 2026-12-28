import cds from '@sap/cds'

export class SalesService extends cds.ApplicationService {
  init() {
    const { SalesOrders } = this.entities

    // Runs when an order is saved (in the UI: when the draft is activated)
    this.before('SAVE', SalesOrders, (req) => {
      const order = req.data
      if (!order.items) return // items were not sent, so keep the stored totals

      let sum = 0
      for (const item of order.items) {
        item.totalPrice = round((item.quantity ?? 0) * (item.unitPrice ?? 0))
        sum += item.totalPrice
      }
      order.totalAmount = round(sum)
    })

    return super.init()
  }
}

// Keep 2 decimals, matching Decimal(10,2) in db/schema.cds
const round = (n) => Math.round((n + Number.EPSILON) * 100) / 100
