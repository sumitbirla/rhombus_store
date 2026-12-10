// "Update" links that recompute totals in a form before it is saved.
//
// order (orders/edit): subtotal from the visible item rows' .unit-price x .qty,
// then tax and total from the order's shipping, discount, credit, tax rate.
//   <form data-controller="store--totals"> ... <a data-action="store--totals#order">
//
// invoice (shipments/edit): sums .item-qty x its unit_price attribute into
// #shipment_invoice_amount.
import { Controller } from "@hotwired/stimulus"

const number = (value) => {
  const n = parseFloat(value)
  return isNaN(n) ? 0 : n
}

const field = (id) => document.getElementById(id)

export default class extends Controller {
  order(event) {
    event.preventDefault()

    let subtotal = 0
    this.element.querySelectorAll(".unit-price").forEach((price) => {
      const row = price.closest("tr")
      if (!row || row.hidden) return
      const unit = parseFloat(price.value)
      const qty = parseFloat(row.querySelector(".qty")?.value)
      if (!isNaN(unit) && !isNaN(qty)) subtotal += unit * qty
    })

    const shipping = number(field("order_shipping_cost")?.value)
    const discount = number(field("order_discount_amount")?.value)
    const credit = number(field("order_credit_applied")?.value)
    const fbDiscount = number(field("order_fb_discount")?.value)
    const taxRate = number(field("order_tax_rate")?.value)
    const tax = (subtotal - discount - credit) * taxRate / 100
    const total = subtotal + shipping + tax - discount - credit - fbDiscount

    if (field("order_subtotal")) field("order_subtotal").value = subtotal.toFixed(2)
    if (field("order_tax_amount")) field("order_tax_amount").value = tax.toFixed(2)
    if (field("order_total")) field("order_total").value = total.toFixed(2)
  }

  invoice(event) {
    event.preventDefault()

    let total = 0
    this.element.querySelectorAll(".item-qty").forEach((qty) => {
      if (qty.closest("tr")?.hidden) return
      const unit = parseFloat(qty.getAttribute("unit_price"))
      const count = parseFloat(qty.value)
      if (!isNaN(unit) && !isNaN(count)) total += unit * count
    })

    const amount = field("shipment_invoice_amount")
    if (amount) amount.value = total.toFixed(2)
  }
}
