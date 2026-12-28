import { test } from 'node:test'
import assert from 'node:assert/strict'
import { startServer, PRODUCT, MOUSE, CUSTOMER } from './helpers.js'

const { call, ok, active, draft, saveOrder } = startServer()

test('saving an order calculates item and order totals', async () => {
  const { ID } = await saveOrder('alice', {
    items: [
      { product_ID: PRODUCT, quantity: 2, unitPrice: 1499.99 },
      { product_ID: MOUSE, quantity: 1, unitPrice: 79.5 }
    ]
  })
  const order = await ok('alice', 'GET', `${active(ID)}?$expand=items`)
  assert.equal(Number(order.totalAmount), 3079.48)
  assert.deepEqual(order.items.map((i) => Number(i.totalPrice)).sort((a, b) => a - b), [79.5, 2999.98])
  assert.match(order.orderNo, /^SO-\d+$/)
  assert.equal(order.status_code, 'O')
})

test('editing a draft fills the price and refreshes totals, including the discount', async () => {
  const { ID } = await ok('alice', 'POST', '/sales/SalesOrders', { customer_ID: CUSTOMER, currency_code: 'USD' })
  const created = await ok('alice', 'GET', `${draft(ID)}?$expand=history`) // defaults are filled, history is readable
  assert.ok(created.orderDate)
  assert.deepEqual(created.history, [])
  const item = await ok('alice', 'POST', `${draft(ID)}/items`, {})
  const itemPath = `/sales/SalesOrderItems(ID=${item.ID},IsActiveEntity=false)`
  await ok('alice', 'PATCH', itemPath, { product_ID: MOUSE })
  await ok('alice', 'PATCH', itemPath, { quantity: 2 })
  await ok('alice', 'PATCH', draft(ID), { discount: 10 })
  const order = await ok('alice', 'GET', `${draft(ID)}?$expand=items`)
  assert.equal(Number(order.items[0].unitPrice), 79.5)
  assert.equal(Number(order.items[0].totalPrice), 159)
  assert.equal(Number(order.totalAmount), 143.1)
})

test('changing an existing order recalculates the total', async () => {
  const { ID } = await saveOrder('alice', { items: [{ product_ID: MOUSE, quantity: 1 }] })
  await ok('alice', 'POST', `${active(ID)}/SalesService.draftEdit`, { PreserveChanges: true })
  await ok('alice', 'PATCH', draft(ID), { discount: 50 })
  await ok('alice', 'POST', `${draft(ID)}/SalesService.draftActivate`, {})
  assert.equal(Number((await ok('alice', 'GET', active(ID))).totalAmount), 39.75)
})

test('validation rejects bad input with readable messages', async () => {
  const quantity = await saveOrder('alice', { items: [{ product_ID: MOUSE, quantity: 0, unitPrice: 1 }] })
  assert.equal(quantity.status, 400)
  assert.match(JSON.stringify(quantity.body), /Quantity must be greater than 0/)
  const date = await saveOrder('alice', { deliveryDate: '2026-11-01', items: [] })
  assert.equal(date.status, 400)
  assert.match(JSON.stringify(date.body), /must not be before/)
  const sameDay = await saveOrder('alice', { deliveryDate: '2026-12-01', items: [] })
  assert.ok(sameDay.status < 400)
})

test('roles: reps see only their own orders, auditors cannot write, strangers get nothing', async () => {
  const mine = await ok('bob', 'GET', '/sales/SalesOrders?$select=createdBy')
  assert.ok(mine.value.length > 0 && mine.value.every((o) => o.createdBy === 'bob'))
  const items = await ok('bob', 'GET', '/sales/SalesOrderItems?$expand=salesOrder($select=createdBy)')
  assert.ok(items.value.every((i) => i.salesOrder.createdBy === 'bob'))
  assert.equal((await call('carol', 'POST', '/sales/SalesOrders', {})).status, 403)
  assert.equal((await call(null, 'GET', '/sales/SalesOrders')).status, 401)
  assert.equal((await call('bob', 'GET', '/analytics/SalesFacts')).status, 403)
})

test('etag stops a change based on old data', async () => {
  const { ID } = await saveOrder('alice', { items: [] })
  const stale = await call('alice', 'POST', `${active(ID)}/SalesService.cancel`, {}, { 'If-Match': 'W/"old"' })
  assert.equal(stale.status, 412)
})
