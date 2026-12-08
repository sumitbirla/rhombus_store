// EasyPost batch status page: polls the batch status JSON every few seconds
// and updates each shipment's row (<tr id="<shipment id>">) until no shipment
// is queued or processing; then the spinner becomes a check mark and the
// "Return to shipments" button appears.
//
//   <div data-controller="store--batch-status" data-store--batch-status-url-value="...json">
//     <i data-store--batch-status-target="icon" class="fa fa-cog fa-spin"></i>
//     ... <a data-store--batch-status-target="done" hidden>
import { Controller } from "@hotwired/stimulus"

const STATUS_CLASSES = ["text-bg-success", "text-bg-warning", "text-bg-danger", "text-bg-info", "text-bg-secondary"]

export default class extends Controller {
  static targets = ["icon", "done"]
  static values = { url: String, interval: { type: Number, default: 5000 } }

  connect() {
    this.timer = setInterval(() => this.poll(), this.intervalValue)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  async poll() {
    let shipments
    try {
      const response = await fetch(this.urlValue, { headers: { Accept: "application/json" } })
      if (!response.ok) return
      shipments = await response.json()
    } catch (error) {
      console.error(error)
      return
    }

    let active = 0
    for (const shipment of shipments) {
      const row = document.getElementById(String(shipment.id))
      if (!row) continue

      const badge = row.querySelector(".status .badge, .status span")
      if (badge) {
        badge.textContent = shipment.status
        badge.classList.remove(...STATUS_CLASSES)
        badge.classList.add("badge", shipment.status === "shipped" ? "text-bg-success"
                                   : shipment.status === "pending" ? "text-bg-warning" : "text-bg-danger")
      }
      const batchStatus = row.querySelector(".batch-status")
      if (batchStatus) batchStatus.textContent = shipment.batch_status ?? ""
      const message = row.querySelector(".batch-message")
      if (message) message.textContent = shipment.batch_status_message ?? ""

      if (shipment.batch_status === "queued" || shipment.batch_status === "processing") active++
    }

    if (active === 0) {
      clearInterval(this.timer)
      if (this.hasIconTarget) {
        this.iconTarget.classList.remove("fa-cog", "fa-spin")
        this.iconTarget.classList.add("fa-check")
      }
      this.doneTargets.forEach((el) => { el.hidden = false })
    }
  }
}
