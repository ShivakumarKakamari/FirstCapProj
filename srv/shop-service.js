import cds from '@sap/cds'

export class ShopService extends cds.ApplicationService {
  init() {
    const { products } = cds.entities('ssk.sales')
    this.on('inStock', async (req) => {
      const product = await SELECT.one.from(products, req.data.product).columns('stock')
      return product ? product.stock > 0 : req.reject(404, 'PRODUCT_NOT_FOUND')
    })
    return super.init()
  }
}
