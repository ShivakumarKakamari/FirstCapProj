import { test, before, after } from 'node:test'
import assert from 'node:assert/strict'
import { spawn } from 'node:child_process'

const PRODUCT = '11111111-1111-1111-1111-111111111101'
const CUSTOMER = '22222222-2222-2222-2222-222222222201'
let server, url

// Start the real server on a free port, with an in-memory database (never db.sqlite)
before(async () => {
  server = spawn(process.execPath, ['node_modules/@sap/cds/bin/serve.js', 'all', '--in-memory', '--port', '0'], {
    env: { ...process.env, cds_requires_db_credentials_url: ':memory:' }
  })
  url = await new Promise((resolve, reject) => {
    let log = ''
    const timer = setTimeout(() => reject(new Error('Server did not start:\n' + log)), 30_000)
    const onData = (chunk) => {
      log += chunk
      const found = log.match(/http:\/\/localhost:\d+/)
      if (found) { clearTimeout(timer); resolve(found[0] + '/sales') }
    }
    server.stdout.on('data', onData)
    server.stderr.on('data', onData)
    server.on('exit', (code) => { clearTimeout(timer); reject(new Error(`Server exited (${code}):\n${log}`)) })
  })
})

after(() => { server?.kill() })

async function request(method, path, body) {
  const res = await fetch(url + path, {
    method,
    headers: { 'Content-Type': 'application/json' },
    body: body && JSON.stringify(body)
  })
  const text = await res.text()
  assert.ok(res.ok, `${method} ${path} -> ${res.status}: ${text}`)
  return JSON.parse(text)
}

test('seed data is served', async () => {
  const { value } = await request('GET', '/Products')
  assert.ok(value.length > 0)
})

test('saving an order calculates item and order totals', async () => {
  const draft = await request('POST', '/SalesOrders', {
    customer_ID: CUSTOMER,
    currency_code: 'USD',
    items: [
      { product_ID: PRODUCT, quantity: 2, unitPrice: 1499.99 },
      { product_ID: PRODUCT, quantity: 1, unitPrice: 79.5 }
    ]
  })
  await request('POST', `/SalesOrders(ID=${draft.ID},IsActiveEntity=false)/SalesService.draftActivate`, {})

  const order = await request('GET', `/SalesOrders(ID=${draft.ID},IsActiveEntity=true)?$expand=items`)
  assert.equal(Number(order.totalAmount), 3079.48)
  assert.deepEqual(order.items.map((i) => Number(i.totalPrice)).sort((a, b) => a - b), [79.5, 2999.98])
})
