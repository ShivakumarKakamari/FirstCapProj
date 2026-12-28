import { test } from 'node:test'
import assert from 'node:assert/strict'
import { setTimeout as sleep } from 'node:timers/promises'
import { startServer, PRODUCT, MOUSE } from './helpers.js'

const { ok, active, action, saveOrder } = startServer()
const status = async (ID) => (await ok('alice', 'GET', active(ID))).status_code
const stockOf = async (ID) => (await ok('alice', 'GET', `/sales/Products(${ID})`)).stock

test('submit, approve, ship: reduces stock, creates an invoice, records history', async () => {
  const { ID } = await saveOrder('bob', { items: [{ product_ID: MOUSE, quantity: 2 }] })
  assert.equal((await action('alice', ID, 'approve')).status, 409) // not submitted yet
  assert.ok((await action('bob', ID, 'submit')).status < 400)
  assert.equal((await action('bob', ID, 'approve')).status, 403)   // reps cannot approve
  const before = await stockOf(MOUSE)
  assert.ok((await action('alice', ID, 'approve')).status < 400)
  assert.equal(await stockOf(MOUSE), before - 2)

  // The invoice arrives through the queue, shortly after the commit
  let invoices = []
  for (let i = 0; i < 50 && !invoices.length; i++) {
    await sleep(100)
    invoices = (await ok('alice', 'GET', `/sales/Invoices?$filter=salesOrder_ID eq ${ID}`)).value
  }
  assert.equal(invoices.length, 1)
  assert.equal(Number(invoices[0].grossAmount), 187.62) // 159 + 18 % tax

  assert.ok((await action('alice', ID, 'ship')).status < 400)
  const order = await ok('alice', 'GET', `${active(ID)}?$expand=history,changes`)
  assert.equal(order.status_code, 'D')
  assert.ok(order.history.length >= 4)
  assert.ok(order.changes.length > 0)
})

test('hold and resume returns to the previous status', async () => {
  const { ID } = await saveOrder('alice', { items: [{ product_ID: MOUSE, quantity: 1 }] })
  await action('alice', ID, 'submit')
  await action('alice', ID, 'hold')
  assert.equal(await status(ID), 'H')
  assert.ok((await action('alice', ID, 'resume')).status < 400)
  assert.equal(await status(ID), 'S')
})

test('submit is refused without items or above the credit limit', async () => {
  const empty = await saveOrder('alice', { items: [] })
  assert.equal((await action('alice', empty.ID, 'submit')).status, 400)
  const big = await saveOrder('alice', { items: [{ product_ID: PRODUCT, quantity: 7 }] })
  const res = await action('alice', big.ID, 'submit')
  assert.equal(res.status, 409)
  assert.match(res.body.error.message, /credit limit/)
  assert.equal(await status(big.ID), 'O')
})

test('approve is refused and rolled back when stock is too low', async () => {
  const { ID } = await saveOrder('alice', {
    items: [{ product_ID: MOUSE, quantity: 1 }, { product_ID: PRODUCT, quantity: 51, unitPrice: 1 }]
  })
  assert.ok((await action('alice', ID, 'submit')).status < 400)
  const before = await stockOf(MOUSE)
  assert.equal((await action('alice', ID, 'approve')).status, 409)
  assert.equal(await stockOf(MOUSE), before)
  assert.equal(await status(ID), 'S')
})

test('reject stores the reason; copy creates a new open order', async () => {
  const { ID } = await saveOrder('alice', { items: [{ product_ID: MOUSE, quantity: 1 }] })
  await action('alice', ID, 'submit')
  assert.equal((await action('alice', ID, 'rejectOrder')).status, 400) // reason is mandatory
  assert.ok((await action('alice', ID, 'rejectOrder', { reason: 'Too late' })).status < 400)
  assert.equal((await ok('alice', 'GET', active(ID))).rejectReason, 'Too late')
  const copy = await action('alice', ID, 'copyOrder')
  assert.ok(copy.status < 400, JSON.stringify(copy.body))
  const order = await ok('alice', 'GET', `${active(copy.body.ID)}?$expand=items`)
  assert.equal(order.status_code, 'O')
  assert.equal(order.items.length, 1)
  assert.equal(Number(order.totalAmount), 79.5)
})

test('orders are protected once processed', async () => {
  const { ID } = await saveOrder('alice', { items: [{ product_ID: MOUSE, quantity: 1 }] })
  await action('alice', ID, 'submit')
  assert.equal((await action('alice', ID, 'draftEdit', { PreserveChanges: true })).status, 409)
})
