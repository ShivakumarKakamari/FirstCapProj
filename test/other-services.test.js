import { test } from 'node:test'
import assert from 'node:assert/strict'
import { setTimeout as sleep } from 'node:timers/promises'
import { startServer, PRODUCT, MOUSE, CUSTOMER } from './helpers.js'

const { call, ok, active, draft, url, output } = startServer()

test('catalog: average rating, one review per user, translated texts', async () => {
  const path = `/catalog/Products(ID=${MOUSE},IsActiveEntity=true)`
  assert.ok((await call('bob', 'POST', `${path}/CatalogService.addReview`, { rating: 4 })).status < 400)
  assert.equal((await call('bob', 'POST', `${path}/CatalogService.addReview`, { rating: 5 })).status, 409)
  assert.equal((await call('alice', 'POST', `${path}/CatalogService.addReview`, { rating: 9 })).status, 400)
  const german = await ok('bob', 'GET', path, null, { 'Accept-Language': 'de' })
  assert.equal(german.name, 'Kabellose Ergo-Maus')
  assert.equal(Number(german.averageRating), 4)
})

test('catalog: a manager can edit a product through a draft, a rep cannot', async () => {
  const key = (isActive) => `/catalog/Products(ID=${PRODUCT},IsActiveEntity=${isActive})`
  assert.equal((await call('bob', 'POST', `${key(true)}/CatalogService.draftEdit`, {})).status, 403)
  await ok('alice', 'POST', `${key(true)}/CatalogService.draftEdit`, { PreserveChanges: true })
  await ok('alice', 'PATCH', key(false), { stock: 44 })
  await ok('alice', 'POST', `${key(false)}/CatalogService.draftActivate`, {})
  assert.equal((await ok('alice', 'GET', key(true))).stock, 44)
})

test('catalog: prices are time-dependent', async () => {
  const filter = `/catalog/Prices?$filter=product_ID eq ${PRODUCT}`
  assert.equal(Number((await ok('bob', 'GET', filter)).value[0].price), 1499.99)
  assert.equal(Number((await ok('bob', 'GET', `${filter}&sap-valid-at=2026-03-01T00:00:00Z`)).value[0].price), 1599.99)
})

test('analytics groups revenue by category', async () => {
  const { value } = await ok('carol', 'GET', '/analytics/SalesFacts?$apply=groupby((category),aggregate(revenue))')
  assert.ok(value.length >= 4 && value.every((r) => r.revenue > 0))
})

test('rest api is open, internal and other services are not', async () => {
  assert.ok((await ok(null, 'GET', '/rest/shop/Products')).length > 0)
  assert.equal((await call(null, 'GET', `/rest/shop/inStock?product=${PRODUCT}`)).status, 200)
  assert.equal((await call(null, 'GET', '/catalog/Products')).status, 401)
})

test('attachments: a file uploaded to a draft can be downloaded after saving', async () => {
  const { ID } = await ok('alice', 'POST', '/sales/SalesOrders', { customer_ID: CUSTOMER })
  const file = await ok('alice', 'POST', `${draft(ID)}/attachments`, { filename: 'offer.txt', mimeType: 'text/plain' })
  const headers = { Authorization: 'Basic ' + Buffer.from('alice:alice').toString('base64') }
  const content = (isActive) =>
    `${url()}/sales/SalesOrders_attachments(up__ID=${ID},ID=${file.ID},IsActiveEntity=${isActive})/content`
  const upload = await fetch(content(false), {
    method: 'PUT', headers: { ...headers, 'Content-Type': 'text/plain', 'If-Match': '*' }, body: 'hello'
  })
  assert.ok(upload.ok, `upload: ${upload.status} ${await upload.text()}`)
  await ok('alice', 'POST', `${draft(ID)}/SalesService.draftActivate`, {})
  assert.equal((await ok('alice', 'GET', `${active(ID)}/attachments`)).value[0].filename, 'offer.txt')

  // The file becomes available after the (local, mocked) virus scan
  let text
  for (let i = 0; i < 50 && text !== 'hello'; i++) {
    await sleep(100)
    text = await (await fetch(content(true), { headers })).text()
  }
  assert.equal(text, 'hello')
})

test('audit log: changes to personal data are recorded', async () => {
  await ok('alice', 'PATCH', `/sales/Customers(${CUSTOMER})`, { phone: '+91-1' })
  for (let i = 0; i < 50 && !output().includes('PersonalDataModified'); i++) await sleep(100)
  assert.match(output(), /PersonalDataModified/)
})
