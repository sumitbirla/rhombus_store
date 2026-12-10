module Admin::Inventory::InventoryLocationsHelper

  def inventory_location_dimensions(loc)
    if loc.depth && loc.width && loc.height
      "#{loc.depth} × #{loc.width} × #{loc.height}"
    else
      tag.span("—", class: "light")
    end
  end

end