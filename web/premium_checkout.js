/* Staging only. Browser checkout notifications never grant access. */
window.wellnessPaytmCheckout = function (data) {
  const checkout = JSON.parse(data);
  if (checkout.environment !== 'staging' || !/^[A-Za-z0-9]+$/.test(checkout.mid)) {
    throw new Error('Invalid staging merchant');
  }
  const start = () => {
    window.Paytm.CheckoutJS.init({
      root: '', flow: 'SUBSCRIPTION',
      data: {orderId: checkout.order_id, token: checkout.txn_token,
             tokenType: 'TXN_TOKEN', amount: checkout.amount},
      merchant: {redirect: false},
      handler: {
        notifyMerchant: function () {},
        transactionStatus: function () { window.Paytm.CheckoutJS.close(); }
      }
    }).then(() => window.Paytm.CheckoutJS.invoke()).catch(() => {
      window.alert('Paytm staging could not open. Return to Aayu and verify payment before retrying.');
    });
  };
  if (window.Paytm && window.Paytm.CheckoutJS) return start();
  const script = document.createElement('script');
  script.src = 'https://securestage.paytmpayments.com/merchantpgpui/checkoutjs/merchants/' + checkout.mid + '.js';
  script.onload = () => window.Paytm.CheckoutJS.onLoad(start);
  script.onerror = () => window.alert('Paytm staging is unavailable. No access was upgraded.');
  document.head.appendChild(script);
};
