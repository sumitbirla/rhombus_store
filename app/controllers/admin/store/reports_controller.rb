class Admin::Store::ReportsController < Admin::BaseController
  skip_before_action :verify_authenticity, raise: false
  before_action :set_report_params

  def index
  end

  def product_sales
    sql = <<-EOF
      select o.sales_channel, i.item_number, CONCAT(p.name, ' ', p.option_title), sum(quantity), unit_price, sum(quantity) * unit_price 
      from store_order_items i 
      join store_orders o on o.id = i.order_id
      join store_products p on i.product_id = p.id
      where o.status in ('submitted', 'completed', 'shipped', 'unshipped')
      and o.submitted > '#{@start_date}' and o.submitted < '#{@end_date}'
      and o.sales_channel LIKE '#{@selected_channel}'
      group by #{@group_channel} item_number
      order by sum(quantity) desc;
    EOF

    @data = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data << row }
  end

  # Report of best selling products
  def product_sales_by_sku
    sql = <<-EOF
      select o.sales_channel, p.id, p.item_number, sum(oi.quantity), sum(oi.unit_price * oi.quantity), oi.item_description 
      from store_orders o, store_order_items oi, store_products p
      where oi.order_id = o.id
      and oi.product_id = p.id 
      and o.status = 'shipped' 
      and o.submitted > '#{@start_date}' and o.submitted < '#{@end_date}'
      and o.sales_channel LIKE '#{@selected_channel}'
      group by #{@group_channel} product_id
      order by sum(oi.quantity) desc
      limit 50;
    EOF

    @data = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data << row }
  end

  # Who ordered one product: shipped orders grouped by the seller (affiliate)
  # that placed them. Orders here almost never carry a user, so grouping by
  # user (as this report used to) found nothing.
  def product_sales_by_user
    @product = Product.find_by(id: params[:product_id].to_i)

    sql = <<-EOF
      select o.affiliate_id, a.name,
             count(distinct o.id) as orders,
             sum(oi.quantity) as units,
             sum(oi.quantity * oi.unit_price) as revenue,
             count(distinct o.shipping_name) as recipients,
             max(o.submitted) as last_ordered
      from store_orders o
      join store_order_items oi on oi.order_id = o.id
      left join core_affiliates a on a.id = o.affiliate_id
      where oi.product_id = #{params[:product_id].to_i}
      and o.status = 'shipped'
      and o.submitted > '#{@start_date}' and o.submitted < '#{@end_date}'
      and o.sales_channel LIKE '#{@selected_channel}'
      group by o.affiliate_id, a.name
      order by units desc, last_ordered desc
    EOF

    @data = ActiveRecord::Base.connection.select_all(sql).to_a
  end

  def product_sales_by_affiliate
    sql = <<-EOF
      select sales_channel, a.code, name, sum(quantity), a.name, a.id 
      from store_shipment_items si, store_shipments s, store_orders o, core_affiliates a
      where si.shipment_id = s.id 
      and si.fulfilled_by_id IS NOT NULL
      and s.order_id = o.id
      and si.fulfilled_by_id = a.id
      and s.status = 'shipped'
      and o.submitted > '#{@start_date}' and o.submitted < '#{@end_date}'
      and o.sales_channel LIKE '#{@selected_channel}'
      group by #{@group_channel} si.affiliate_id
      order by sum(`quantity`) desc;
    EOF

    @data = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data << row }
  end

  # Report of users who have placed the most orders
  # Top customers: orders placed (not cancelled or in error) grouped by the
  # seller affiliate that placed them, ranked by spend. Orders here almost
  # never carry a user, so grouping by user lumped them all into one row.
  def user_leaderboard
    sql = <<-EOF
      select o.affiliate_id, a.name,
             count(o.id) as orders,
             sum(o.total) as revenue,
             max(o.submitted) as last_ordered
      from store_orders o
      left join core_affiliates a on a.id = o.affiliate_id
      where o.status in ('submitted', 'completed', 'unshipped', 'awaiting_shipment', 'backordered', 'partially_shipped', 'shipped')
      and o.submitted > '#{@start_date}' and o.submitted < '#{@end_date}'
      and o.sales_channel LIKE '#{@selected_channel}'
      group by o.affiliate_id, a.name
      order by revenue desc
    EOF

    @data = ActiveRecord::Base.connection.select_all(sql).to_a
  end

  # A report showing hot many times a product was purchased
  def purchase_frequency
    sql = <<-EOF
      select order_count, count(*) as num_users
      from (select shipping_name, COUNT(*) as order_count 
      	  from store_orders 
          where status in ('submitted', 'completed', 'shipped', 'unshipped')
          and submitted > '#{@start_date}' and submitted < '#{@end_date}'
          and sales_channel LIKE '#{@selected_channel}'
      	  group by user_id) as dt
      group by order_count
      order by order_count desc;
    EOF

    @data = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data << row }
  end

  # Number of orders places each day in the given date range
  # Orders shipped per day (by shipment date). An order shipped in several
  # packages on one day counts once, with its total counted once.
  def daily_sales
    sql = <<-EOF
      select d.day, count(*) as orders, sum(d.total) as revenue, sum(d.shipments) as shipments
      from (
        select date(shp.created_at) as day, o.id, o.total, count(*) as shipments
        from store_shipments shp
        join store_orders o on o.id = shp.order_id
        where shp.created_at > '#{@start_date}' and shp.created_at < '#{@end_date}'
        and o.sales_channel LIKE '#{@selected_channel}'
        #{"and shp.fulfilled_by_id=#{params[:affiliate_id].to_i}" if params[:affiliate_id].present?}
        group by date(shp.created_at), o.id, o.total
      ) d
      group by d.day
      order by d.day desc
    EOF

    @data = ActiveRecord::Base.connection.select_all(sql).to_a
    @chart = daily_sales_chart(@data)
  end

  # Zero-filled buckets across the whole date range, so quiet stretches show
  # as zero instead of being skipped: days up to ~3 months, then weeks up to
  # 2 years, then months.
  def daily_sales_chart(rows)
    from = Date.parse(@start_date)
    to = [Date.parse(@end_date) - 1, Date.today].min
    to = from if to < from
    span = (to - from).to_i
    unit, key, label =
      if span <= 92 then [:day, ->(d) { d }, ->(d) { d.strftime("%b %-d") }]
      elsif span <= 731 then [:week, ->(d) { d.beginning_of_week }, ->(d) { "Week of #{d.strftime('%b %-d, %Y')}" }]
      else [:month, ->(d) { d.beginning_of_month }, ->(d) { d.strftime("%b %Y") }]
      end

    buckets = {}
    d = key.(from)
    while d <= to
      buckets[d] = [0, 0.0]
      d = unit == :day ? d + 1 : (unit == :week ? d + 7 : d.next_month)
    end
    rows.each do |r|
      k = key.(r["day"].to_date)
      next unless buckets[k]
      buckets[k][0] += r["orders"].to_i
      buckets[k][1] += r["revenue"].to_f
    end

    { unit: unit, labels: buckets.keys.map(&label),
      orders: buckets.values.map(&:first), revenue: buckets.values.map { |v| v[1].round(2) } }
  end
  private :daily_sales_chart

  # Number of orders places each month in the given date range
  def monthly_sales
    sql = <<-EOF
      select shp.created_at, count(*), sum(o.total)
      from store_shipments shp
      join store_orders o on o.id = shp.order_id
      where shp.created_at > '#{@start_date}' and shp.created_at < '#{@end_date}'
      and o.sales_channel LIKE '#{@selected_channel}'
      #{"and shp.fulfilled_by_id=#{params[:affiliate_id].to_i}" if params[:affiliate_id].present?}
      group by year(shp.created_at), month(shp.created_at)
      order by date(shp.created_at) desc;
    EOF

    @data = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data << row }
  end

  # A list of items that are yet to be fulfilled (orders are still open)
  def pending_fulfillment
    sql = <<-EOF
      select oi.item_number, p.id, p.name, p.option_title, '', sum(quantity), s.name, s.id
      from store_order_items oi
      join store_orders o on oi.order_id = o.id
      join store_products p on oi.product_id = p.id
      left join store_label_sheets s on p.label_sheet_id = s.id
      where o.status in ('backordered', 'awaiting_shipment')
      group by oi.item_number;
    EOF

    @data = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data << row }
  end

  def current_stock
    sql = <<-EOF
      select p.id as product_id, p.sku, p.name, p.option_title, sum(i.quantity) as 'quantity', loc.name as 'location' 
      from inv_items i
      join store_products p on p.item_number = i.sku
      join inv_locations loc on loc.id = i.inventory_location_id
      group by i.sku, i.inventory_location_id having sum(i.quantity) > 0
      order by i.sku;
    EOF

    @data = []
    ActiveRecord::Base.connection.execute(sql).each(as: :hash) { |row| @data << row.symbolize_keys! }
  end

  # The inventory required to fulfill current open orders
  def inventory_required
    sql = <<-EOF
      select p.id, p.sku, p.name, p.option_title, sum(quantity), s.name, s.id
      from store_order_items oi
      join store_orders o on oi.order_id = o.id
      join store_products p on oi.product_id = p.id
      left join store_label_sheets s on p.label_sheet_id = s.id
      where o.status in ('backordered', 'awaiting_shipment')
      group by oi.product_id
      order by sum(quantity) desc;
    EOF

    @data = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data << row }

    @inventory = InventoryItem.where(sku: @data.map { |x| x[1] })
                     .group(:sku).select("sku, sum(quantity) as quantity")
  end

  def sales_trend
    sql = <<-EOF
      select p.id, sum(oi.quantity)
      from store_orders o, store_order_items oi, store_products p
      where o.id = oi.order_id
      and oi.product_id = p.id
      and o.status in ('shipped', 'submitted', 'backordered')
      and o.submitted > NOW() - INTERVAL 1 WEEK
      group by p.id;
    EOF

    @data_1wk = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data_1wk << row }

    sql = <<-EOF
      select p.id, sum(oi.quantity)
      from store_orders o, store_order_items oi, store_products p
      where o.id = oi.order_id
      and oi.product_id = p.id
      and o.status in ('shipped', 'submitted', 'backordered')
      and o.submitted > NOW() - INTERVAL 2 WEEK
      group by p.id;
    EOF

    @data_2wk = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data_2wk << row }

    sql = <<-EOF
      select p.id, sum(oi.quantity) 
      from store_orders o, store_order_items oi, store_products p
      where o.id = oi.order_id
      and oi.product_id = p.id
      and o.status in ('shipped', 'submitted', 'backordered')
      and o.submitted > NOW() - INTERVAL 1 MONTH
      group by p.id;
    EOF

    @data_1mo = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data_1mo << row }

    sql = <<-EOF
      select p.id, sum(oi.quantity)
      from store_orders o, store_order_items oi, store_products p
      where o.id = oi.order_id
      and oi.product_id = p.id
      and o.status in ('shipped', 'submitted', 'backordered')
      and o.submitted > NOW() - INTERVAL 3 MONTH
      group by p.id;
    EOF

    @data_3mo = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data_3mo << row }

    sql = <<-EOF
      select p.id, p.sku, CONCAT(p.name, ', ', p.option_title), sum(oi.quantity)
      from store_orders o, store_order_items oi, store_products p
      where o.id = oi.order_id
      and oi.product_id = p.id
      and o.status in ('shipped', 'submitted', 'backordered')
      and o.submitted > NOW() - INTERVAL 6 MONTH
      group by p.id;
    EOF

    @data_6mo = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @data_6mo << row }

    sql = <<-EOF
      select p.id, coalesce(sum(i.quantity), 0)
      from store_products p
      left join inv_items i on p.sku = i.sku
      group by p.sku;
    EOF

    @stock = []
    ActiveRecord::Base.connection.execute(sql).each { |row| @stock << row }
  end

  # Report showing number of shipments for each fulfiller, and the states of the shipments
  # Shipments created in the date range, per fulfiller and status. Grouped
  # by fulfiller id (two affiliates can share a name); shipments with no
  # fulfiller get their own row.
  def shipments
    sql = <<-EOF
      select shp.fulfilled_by_id as affiliate_id, aff.name as affiliate_name, shp.status, count(*) as total
      from store_shipments shp
      left join core_affiliates aff on aff.id = shp.fulfilled_by_id
      where shp.created_at > '#{@start_date}' and shp.created_at < '#{@end_date}'
      group by shp.fulfilled_by_id, aff.name, shp.status
    EOF

    rows = ActiveRecord::Base.connection.select_all(sql).to_a
    status_totals = rows.each_with_object(Hash.new(0)) { |r, h| h[r["status"]] += r["total"].to_i }
    @statuses = status_totals.sort_by { |st, n| [-n, st.to_s] }.map(&:first)
    @status_totals = status_totals
    @fulfillers = rows.group_by { |r| r["affiliate_id"] }.map do |id, rs|
      counts = rs.to_h { |r| [r["status"], r["total"].to_i] }
      { id: id, name: rs.first["affiliate_name"], counts: counts, total: counts.values.sum }
    end.sort_by { |f| -f[:total] }
    @grand_total = status_totals.values.sum
  end

  # Report showing overdue shipments
  def delayed_shipments
    @late_shipments = []
    shipments = Shipment.joins(:order)
                    .includes(:items, :order)
                    .where(status: [:ready_to_ship, :transmitted])
                    .where.not(fulfilled_by_id: nil)
                    .order(:fulfilled_by_id)

    shipments.each do |s|
      next unless s.is_late?
      @late_shipments << s
    end
  end

  # Report showing how each dropshipper is performing
  # Per fulfiller, for shipments created in the date range: how many, how
  # many shipped or cancelled, days from created to ship_date (tracking_uploaded_at
  # is a flat created_at + 48h on almost every row, so it says nothing; ship
  # dates before creation or a year after are ignored as bad data), and the
  # value of the items in those shipments (item quantity x order unit price,
  # so items another fulfiller ships from the same order aren't included).
  def dropshipper_performance
    @min_shipments = 10
    sql = <<-EOF
      select shp.fulfilled_by_id as affiliate_id, aff.name,
             count(*) as shipments,
             sum(shp.status = 'shipped') as shipped,
             sum(shp.status = 'cancelled') as cancelled,
             avg(case when datediff(shp.ship_date, date(shp.created_at)) between 0 and 365
                      then datediff(shp.ship_date, date(shp.created_at)) end) as ship_days,
             sum(datediff(shp.ship_date, date(shp.created_at)) between 0 and 2) as shipped_in_2_days,
             sum(datediff(shp.ship_date, date(shp.created_at)) between 0 and 365) as dated,
             coalesce(sum(items.value), 0) as item_value
      from store_shipments shp
      join core_affiliates aff on aff.id = shp.fulfilled_by_id
      left join (
        select si.shipment_id, sum(si.quantity * oi.unit_price) as value
        from store_shipment_items si
        join store_order_items oi on oi.id = si.order_item_id
        group by si.shipment_id
      ) items on items.shipment_id = shp.id
      where shp.created_at > '#{@start_date}' and shp.created_at <= '#{@end_date}'
      group by shp.fulfilled_by_id, aff.name
      order by shipments desc
    EOF

    rows = ActiveRecord::Base.connection.select_all(sql).to_a
    @dropshippers, @small = rows.partition { |r| r["shipments"].to_i >= @min_shipments }
  end

  # Set default parameters for all reports. Date range defaults to the last year.
  #
  # These values are interpolated into the reports' SQL, so they are
  # validated here: dates must parse and are re-formatted, and the sales
  # channel must be one that exists (and is escaped as well).
  def set_report_params
    @sales_channels = Order.distinct.pluck(:sales_channel)
    @selected_channel = '%'
    @group_channel = ''
    if params[:sales_channel].present? && @sales_channels.include?(params[:sales_channel])
      @selected_channel = ActiveRecord::Base.connection.quote_string(params[:sales_channel])
      @group_channel = "sales_channel, "
    end

    @start_date = report_date(params[:start_date], 1.year.ago)
    @end_date = report_date(params[:end_date], 1.day.from_now)
  end

  def report_date(value, default)
    (value.present? ? Date.parse(value.to_s) : default.to_date).strftime("%Y-%m-%d")
  rescue Date::Error
    default.to_date.strftime("%Y-%m-%d")
  end
end