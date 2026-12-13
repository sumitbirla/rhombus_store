# One page linking to the eCommerce screens that are set up once and rarely
# changed, so the sidebar menu keeps only the day-to-day ones.
class Admin::Store::SettingsController < Admin::BaseController
  # [group, icon, [[label, route helper (or [helper, params]), permission resource, description]]].
  # The sidebar also reads this, to highlight its Settings link on these pages.
  GROUPS = [
    ["Shipping", "fa-truck-fast", [
      ["Shipping options", :admin_store_shipping_options_path, "ShippingOption", "Shipping choices, with base cost and order amount limits"],
      ["Shipping rates", :admin_store_product_shipping_rates_path, "ProductShippingRate", "Per-product rates by destination and ship method"],
    ]],
    ["Catalog", "fa-tags", [
      ["Brands", :admin_store_brands_path, "Brand", "Brand names, logos and websites"],
      ["Catalogs", :admin_store_catalogs_path, "Catalog", "Catalog codes, names and URLs"],
      ["UPC codes", [:admin_store_upc_index_path, { allocated: 1 }], "Upc", "Barcode numbers and the products they are allocated to"],
    ]],
    ["Documents", "fa-file-lines", [
      ["Label sheets", :admin_store_label_sheets_path, "LabelSheet", "Label sheet sizes and print resolution"],
      ["Invoice images", :admin_store_invoice_images_path, "InvoiceImage", "Images for invoices, per domain"],
    ]],
  ].freeze

  # Controller names of the screens above, plus this page.
  CONTROLLERS = %w[shipping_options product_shipping_rates brands catalogs upc label_sheets invoice_images settings].freeze

  # The groups and items the user may open.
  def self.visible_groups(user)
    GROUPS.filter_map do |title, icon, items|
      allowed = items.select { |_, _, resource, _| user.has_permission?(resource, "index") }
      [title, icon, allowed] if allowed.any?
    end
  end

  def index
    @groups = self.class.visible_groups(current_user)
  end
end
