// Looks up a SKU typed into an item row and fills in the rest of the row
// from /admin/store/products/item_info (replaces the jQuery $.get handlers
// in the purchase order, order, inventory transaction and deal item forms).
//
//   <table data-controller="store--item-lookup"
//          data-store--item-lookup-fields-value='{"description": ".item-desc", "price": ".unit-price"}'
//          data-store--item-lookup-params-value='{"affiliate_id": 12}'
//          data-store--item-lookup-affiliate-field-value="#purchase_order_supplier_id">
//     <tr> <td><input class="item-id" data-action="change->store--item-lookup#lookup
//                                                  keydown.enter->store--item-lookup#enter"></td> ...
//
// fields: response key -> selector inside the row; form fields get the value,
// other elements the text. On a match the row's .qty field gets the focus;
// otherwise the row's .item-desc says ITEM NOT FOUND! and the SKU is selected.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    url: { type: String, default: "/admin/store/products/item_info" },
    fields: Object,
    params: Object,
    affiliateField: String
  }

  // Enter in the SKU field looks it up instead of submitting the form.
  enter(event) {
    event.preventDefault()
    event.target.blur()
  }

  async lookup(event) {
    const input = event.target
    const row = input.closest("tr") || input.parentElement
    const sku = input.value.trim()

    if (sku === "") {
      for (const selector of Object.values(this.fieldsValue)) {
        row.querySelectorAll(selector).forEach((el) => { if (!this.isField(el)) el.textContent = "" })
      }
      return
    }

    const params = new URLSearchParams({ ...this.paramsValue, sku })
    if (this.affiliateFieldValue) {
      const affiliate = document.querySelector(this.affiliateFieldValue)
      if (affiliate) params.set("affiliate_id", affiliate.value)
    }

    let data
    try {
      const response = await fetch(`${this.urlValue}?${params}`, { headers: { Accept: "application/json" } })
      data = await response.json()
    } catch (error) {
      console.error(error)
      data = { status: "error" }
    }

    for (const [key, selector] of Object.entries(this.fieldsValue)) {
      if (!(key in data)) continue
      row.querySelectorAll(selector).forEach((el) => this.set(el, data[key]))
    }

    if (data.status === "ok") {
      row.querySelector(".qty")?.focus()
    } else {
      row.querySelectorAll(".item-desc").forEach((el) => this.set(el, "ITEM NOT FOUND!"))
      input.select()
    }
  }

  isField(el) {
    return el.matches("input, select, textarea")
  }

  set(el, value) {
    const text = value == null ? "" : String(value)
    if (this.isField(el)) {
      el.value = text
    } else {
      el.textContent = text
    }
  }
}
