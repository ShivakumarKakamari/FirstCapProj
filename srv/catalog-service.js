import cds from '@sap/cds'

export class CatalogService extends cds.ApplicationService {
  init() {
    const { Products } = this.entities
    const { reviews } = cds.entities('ssk.sales')
    this.on('addReview', Products, async (req) => {
      const { ID: product_ID } = req.params.at(-1)
      const { rating, title, text } = req.data
      if (await SELECT.one.from(reviews).where({ product_ID, createdBy: req.user.id })) {
        return req.reject(409, 'ALREADY_REVIEWED')
      }
      await INSERT.into(reviews).entries({ product_ID, rating, title, text })
      req.notify('REVIEW_THANKS')
    })
    return super.init()
  }
}
