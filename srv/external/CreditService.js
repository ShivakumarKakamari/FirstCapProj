// Local stand-in for the real credit system. Only used while no real URL is configured.
export default (srv) => {
  srv.on('checkCredit', (req) => {
    const { amount, creditLimit } = req.data
    return { approved: Number(amount) <= Number(creditLimit), limit: creditLimit }
  })
}
