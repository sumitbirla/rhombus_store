module OrderHelper

  def order_status(order, css = '')
    css_class = css + ' '

    if order.status == 'shipped'
      css_class += 'text-bg-success'
    elsif ['refunded', 'cancelled', 'payment_pending'].include?(order.status)
      css_class += 'text-bg-warning'
    elsif order.status == 'completed'
      css_class += 'text-bg-info'
    elsif order.status == 'backordered'
      css_class += 'text-bg-danger'
    elsif order.status == 'error'
      css_class += 'text-bg-danger'
    else
      css_class += 'text-bg-secondary'
    end

    "<span class='badge #{css_class}' title='#{order.status}'>#{order.status.to_s.humanize}</span>".html_safe
  end

  def product_status(product)
    str = ""
    if product.active
      str += "<span class='badge text-bg-success'>active</span> "
    else
      str += "<span class='badge text-bg-warning'>inactive</span> "
    end
    str += "<i class='far fa-eye-slash'></i>" if product.hidden
    str.html_safe
  end


  def shipment_icons(order)
    str = ''
    h = {"pending" => "light", "shipped" => "icon-success", "void" => "icon-danger"}

    order.shipments.slice(0..2).each do |s|
      str += "&nbsp; <a href='#{admin_store_shipment_path(s)}'><i class='#{h[s.status]} fa fa-truck'></i></a>"
    end

    str.html_safe
  end

end