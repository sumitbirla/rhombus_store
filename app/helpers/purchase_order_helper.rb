module PurchaseOrderHelper

  def po_status(po, css = '')
    css_class = css + ' '

    if po.status == 'new'
      css_class += 'text-bg-warning'
    elsif ['late', 'canceled'].include?(po.status)
      css_class += 'text-bg-danger'
    elsif po.status == 'received'
      css_class += 'text-bg-success'
    elsif po.status == 'released'
      css_class += 'text-bg-success'
    elsif po.status == 'closed'
      css_class += 'text-bg-info'
    else
      css_class += 'text-bg-primary'
    end

    "<span class='badge #{css_class}'>#{po.status}</span>".html_safe
  end

  def poi_status(poi, css = '')
    css_class = css + ' '

    if poi.status == 'received'
      css_class += 'text-bg-success'
    elsif poi.status == 'closed'
      css_class += 'text-bg-info'
    elsif poi.status == 'canceled'
      css_class += 'text-bg-danger'
    else
      css_class += 'text-bg-warning'
    end

    "<span class='badge #{css_class}'>#{poi.status}</span>".html_safe
  end


end