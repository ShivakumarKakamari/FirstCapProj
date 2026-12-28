import cds from '@sap/cds'
import { round } from './lib/pricing.js'

const LOG = cds.log('invoice')
const TAX_RATE = 0.18

export class InvoiceService extends cds.ApplicationService {
  init() {
    const { Invoices } = this.entities
    const { salesOrders } = cds.entities('ssk.sales')

    this.on('createInvoice', async (req) => {
      const { orderID } = req.data
      // The queue may deliver a message twice, so check first
      if (await SELECT.one.from(Invoices).where({ salesOrder_ID: orderID })) return

      const order = await SELECT.one.from(salesOrders, orderID)
      const due = new Date(Date.now() + 30 * 864e5).toISOString().slice(0, 10)
      await INSERT.into(Invoices).entries({
        invoiceNo: order.orderNo.replace('SO-', 'INV-'),
        salesOrder_ID: orderID,
        netAmount: order.totalAmount,
        taxAmount: round(order.totalAmount * TAX_RATE),
        currency_code: order.currency_code,
        dueDate: due
      })
      LOG.info('Invoice created for', order.orderNo)
    })

    this.on('markOverdue', async () => {
      const today = new Date().toISOString().slice(0, 10)
      const count = await UPDATE(Invoices).with({ status: 'overdue' }).where({ status: 'open', dueDate: { '<': today } })
      if (count) LOG.info(count, 'invoices are overdue')
    })

    // Background job: runs once a day through the persistent queue
    cds.once('served', () => cds.queued(this).schedule('markOverdue').every('1d'))

    return super.init()
  }
}
