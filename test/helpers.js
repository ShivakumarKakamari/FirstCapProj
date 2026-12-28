import { before, after } from 'node:test'
import assert from 'node:assert/strict'
import { spawn } from 'node:child_process'

export const PRODUCT = '11111111-1111-1111-1111-111111111101' // 1499.99, 50 in stock
export const MOUSE = '11111111-1111-1111-1111-111111111102'   // 79.50, 200 in stock
export const CUSTOMER = '22222222-2222-2222-2222-222222222201' // credit limit 10000

// Start the real server on a free port, with an in-memory database (never db.sqlite)
export function startServer() {
  let server, url, output = ''
  before(async () => {
    server = spawn(process.execPath,
      ['node_modules/@sap/cds/bin/serve.js', 'all', '--in-memory', '--with-mocks', '--port', '0'],
      { env: { ...process.env, CDS_PLUGIN_UI5_ACTIVE: 'false', cds_requires_db_credentials_url: ':memory:' } })
    url = await new Promise((resolve, reject) => {
      let log = ''
      const timer = setTimeout(() => reject(new Error('Server did not start:\n' + log)), 30_000)
      const onData = (chunk) => {
        log += chunk
        const found = log.match(/server listening on \{ url: '(http:\/\/localhost:\d+)/)
        if (found) { clearTimeout(timer); resolve(found[1]) }
      }
      server.stdout.on('data', onData)
      server.stderr.on('data', onData)
      server.stdout.on('data', (chunk) => { output += chunk })
      server.on('exit', (code) => { clearTimeout(timer); reject(new Error(`Server exited (${code}):\n${log}`)) })
    })
  })
  after(() => { server?.kill() })

  // Returns { status, body }. The mock users' passwords equal their names.
  const call = async (user, method, path, body, headers) => {
    const res = await fetch(url + path, {
      method,
      headers: {
        'Content-Type': 'application/json',
        ...(user && { Authorization: 'Basic ' + Buffer.from(`${user}:${user}`).toString('base64') }),
        ...(method !== 'GET' && { 'If-Match': '*' }),
        ...headers
      },
      body: body && JSON.stringify(body)
    })
    const text = await res.text()
    return { status: res.status, body: /^[[{]/.test(text) ? JSON.parse(text) : text }
  }

  // Same, but fails the test on an error response
  const ok = async (...args) => {
    const { status, body } = await call(...args)
    assert.ok(status < 400, `${args.slice(0, 3).join(' ')} -> ${status}: ${JSON.stringify(body)}`)
    return body
  }

  const active = (ID) => `/sales/SalesOrders(ID=${ID},IsActiveEntity=true)`
  const draft = (ID) => `/sales/SalesOrders(ID=${ID},IsActiveEntity=false)`
  const action = (user, ID, name, data = {}) => call(user, 'POST', `${active(ID)}/SalesService.${name}`, data)
  const saveOrder = async (user, data) => {
    const { ID } = await ok(user, 'POST', '/sales/SalesOrders', {
      customer_ID: CUSTOMER, currency_code: 'USD', orderDate: '2026-12-01T09:00:00Z', ...data
    })
    const res = await call(user, 'POST', `${draft(ID)}/SalesService.draftActivate`, {}, { Prefer: 'return=representation' })
    return { ID, ...res }
  }
  return { call, ok, active, draft, action, saveOrder, url: () => url, output: () => output }
}
