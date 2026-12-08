module DailyDealHelper

  def deal_status(deal)
    css = "text-bg-secondary"
    text = "pending"

    if deal.number_sold > deal.max_sales
      css = "text-bg-danger"
      text = "sold out"
    elsif deal.start_time < DateTime.now && deal.end_time > DateTime.now && deal.active
      css = "text-bg-success"
      text = "active"
    elsif deal.end_time < DateTime.now
      css = "text-bg-warning"
      text = "expired"
    end

    "<span class='badge #{css}'>#{text}</span>".html_safe
  end

end