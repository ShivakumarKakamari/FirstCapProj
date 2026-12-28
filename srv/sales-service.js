import cds from '@sap/cds'
import { itemTotal, orderTotal } from './lib/pricing.js'

const LOG = cds.log('sales')
const now = () => new Date().toISOString().slice(0, 19) + 'Z' // DateTime has no milliseconds

export class SalesService extends cds.ApplicationService {
  async init() {
    const { SalesOrders, SalesOrderItems } = this.entities
    const { products, productPrices, salesOrders, salesOrderItems, invoices } = cds.entities('ssk.sales')

    // ---------- Defaults for a new order ----------

    this.before('NEW', SalesOrders.drafts, (req) => {
      req.data.orderDate ??= now()
      req.data.currency_code ??= 'USD'
    })

    // ---------- Totals ----------

    // Runs when an order is saved (in the UI: when the draft is activated)
    this.before('SAVE', SalesOrders, async (req) => {
      const order = req.data
      if (!order.orderNo && (req.event === 'CREATE' || 'orderNo' in order)) order.orderNo = await nextOrderNo()
      if (!order.items) return // items were not sent, so keep the stored totals

      for (const item of order.items) {
        item.unitPrice ??= await currentPrice(item.product_ID)
        item.totalPrice = itemTotal(item)
      }
      const discount = order.discount
        ?? (await SELECT.one.from(salesOrders, order.ID).columns('discount'))?.discount
      order.totalAmount = orderTotal(order.items, discount)
    })

    // While editing a draft: fill the price from the product, then refresh the totals
    this.before('PATCH', SalesOrderItems.drafts, async (req) => {
      if (req.data.product_ID && req.data.unitPrice == null) {
        req.data.unitPrice = await currentPrice(req.data.product_ID)
      }
    })
    this.after('PATCH', SalesOrderItems.drafts, async (_, req) => {
      const { ID } = req.params.at(-1)
      const item = await SELECT.one.from(SalesOrderItems.drafts, ID)
      await UPDATE(SalesOrderItems.drafts, ID).with({ totalPrice: itemTotal(item) })
      await refreshDraftTotal(item.salesOrder_ID)
    })
    this.after('PATCH', SalesOrders.drafts, async (_, req) => {
      if ('discount' in req.data) await refreshDraftTotal(req.params.at(-1).ID)
    })

    const refreshDraftTotal = async (ID) => {
      const { discount } = await SELECT.one.from(SalesOrders.drafts, ID).columns('discount')
      const items = await SELECT.from(SalesOrderItems.drafts).where({ salesOrder_ID: ID })
      await UPDATE(SalesOrders.drafts, ID).with({ totalAmount: orderTotal(items, discount) })
    }

    // productPrices is time-dependent: CAP returns only the price valid today
    const currentPrice = async (product_ID) => {
      const valid = await SELECT.one.from(productPrices).columns('price').where({ product_ID })
      if (valid) return valid.price
      return (await SELECT.one.from(products, product_ID).columns('price'))?.price
    }

    // Simple number range for a demo. Use a database sequence for heavy parallel load.
    const nextOrderNo = async () => {
      const { last } = await SELECT.one.from(salesOrders).columns('max(orderNo) as last')
      return 'SO-' + (Number(last?.slice(3) ?? 1000) + 1)
    }

    // ---------- Virtual element ----------

    this.after('READ', SalesOrders, (orders) => {
      const today = Date.parse(new Date().toISOString().slice(0, 10))
      for (const order of orders) {
        if (!order.deliveryDate) continue
        const days = Math.round((Date.parse(order.deliveryDate) - today) / 864e5)
        order.daysToDelivery = days
        order.deliveryCriticality = days < 0 ? 1 : days < 3 ? 2 : 3 // red, orange, green
      }
    })

    // ---------- Status actions: CAP changes the status, we add the rules ----------

    this.before('submit', SalesOrders, async (req) => {
      const order = await SELECT.one.from(req.subject)
        .columns('ID', 'totalAmount', 'customer_ID', 'customer.creditLimit as creditLimit')
      const items = await SELECT.from(salesOrderItems).where({ salesOrder_ID: order.ID })
      if (!items.length) return req.reject(400, 'ORDER_WITHOUT_ITEMS')

      // Remote call: mocked locally, a real system in production
      const credit = await cds.connect.to('CreditService')
      const { approved, limit } = await credit.send('checkCredit', {
        customerID: order.customer_ID, amount: order.totalAmount, creditLimit: order.creditLimit
      })
      if (!approved) req.reject(409, 'CREDIT_LIMIT_EXCEEDED', [order.totalAmount, limit])
    })

    this.before('approve', SalesOrders, async (req) => {
      const { ID } = await SELECT.one.from(req.subject).columns('ID')
      const items = await SELECT.from(salesOrderItems)
        .columns('product_ID', 'product.name as name', 'quantity').where({ salesOrder_ID: ID })
      for (const { product_ID, name, quantity } of items) {
        // Check and reduce in one statement, so two approvals cannot sell the same stock
        const changed = await UPDATE(products, product_ID)
          .with({ stock: { '-=': quantity } }).where({ stock: { '>=': quantity } })
        if (!changed) req.reject(409, 'NOT_ENOUGH_STOCK', [name])
      }
    })

    this.after('approve', SalesOrders, async (_, req) => {
      const order = await SELECT.one.from(req.subject).columns('ID', 'orderNo', 'totalAmount')
      // Queued: stored in the same transaction, sent after commit, retried on failure
      const invoicing = cds.queued(await cds.connect.to('InvoiceService'))
      await invoicing.send('createInvoice', { orderID: order.ID })
      await this.emit('OrderApproved', { orderID: order.ID, orderNo: order.orderNo, totalAmount: order.totalAmount })
    })

    this.before('rejectOrder', SalesOrders, async (req) => {
      const { ID } = await SELECT.one.from(req.subject).columns('ID')
      await UPDATE(salesOrders, ID).with({ rejectReason: req.data.reason })
    })

    // A shipped or invoiced order must stay as it is
    this.before('DELETE', SalesOrders, async (req) => {
      const order = await SELECT.one.from(req.subject).columns('ID', 'status_code')
      if (!order) return
      const invoiced = await SELECT.one.from(invoices).columns('ID').where({ salesOrder_ID: order.ID })
      if (invoiced || ['A', 'D', 'H'].includes(order.status_code)) req.reject(409, 'ORDER_NOT_DELETABLE')
    })

    // Changing an order after it was submitted would bypass the credit check
    this.before(['EDIT', 'UPDATE'], SalesOrders, async (req) => {
      const order = await SELECT.one.from(req.subject).columns('status_code')
      if (order && order.status_code !== 'O') req.reject(409, 'ORDER_NOT_EDITABLE')
    })

    // ---------- Other operations ----------

    this.on('copyOrder', SalesOrders, async (req) => {
      const source = await SELECT.one.from(req.subject).columns((o) => {
        o.ID, o.customer_ID, o.currency_code, o.priority_code, o.discount, o.note,
        o.items((i) => { i.product_ID, i.quantity, i.unitPrice })
      })
      const items = source.items.map((item) => ({ ...item, totalPrice: itemTotal(item) }))
      const ID = cds.utils.uuid()
      // Written straight to the database: @cap-js/attachments 4.0.0 fails on creates without a draft
      await INSERT.into(salesOrders).entries({
        ...source, ID, items, orderNo: await nextOrderNo(), orderDate: now(),
        totalAmount: orderTotal(items, source.discount)
      })
      return SELECT.one.from(SalesOrders, ID)
    })

    this.on('orderKpis', async () => {
      const rows = await SELECT.from(SalesOrders)
        .columns('status_code', 'count(*) as count', 'sum(totalAmount) as revenue').groupBy('status_code')
      const of = (code) => rows.find((r) => r.status_code === code)
      return { openOrders: of('O')?.count ?? 0, onHold: of('H')?.count ?? 0, shippedRevenue: of('D')?.revenue ?? 0 }
    })

    this.on('OrderApproved', (msg) => { LOG.info('Order approved:', msg.data.orderNo) })

    return super.init()
  }
}
