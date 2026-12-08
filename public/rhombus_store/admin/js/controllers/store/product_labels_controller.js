// Product labels page (shipments/product_labels).
//   zero: sets every label count on the page to 0.
//   printSingle: prints one row's labels: zeroes the other rows of its form,
//                keeps this row's count and submits the form.
import { Controller } from "@hotwired/stimulus"

const COUNT = "input[type='numeric'], input[name='print_items[][quantity]']"

export default class extends Controller {
  zero(event) {
    event.preventDefault()
    this.element.querySelectorAll(COUNT).forEach((input) => { input.value = "0" })
  }

  printSingle(event) {
    event.preventDefault()
    const row = event.target.closest("tr")
    const form = event.target.closest("form")
    if (!row || !form) return

    const own = row.querySelector(COUNT)
    const keep = own?.value
    form.querySelectorAll(COUNT).forEach((input) => { input.value = "0" })
    if (own) own.value = keep
    form.requestSubmit()
  }
}
