module AutoShipHelper

  def auto_ship_status(asi)

    css = "text-bg-danger"

    if asi.status == 'active'
      css = 'text-bg-success'
    end

    "<span class='badge #{css}'>#{asi.status}</span>".html_safe
  end

end