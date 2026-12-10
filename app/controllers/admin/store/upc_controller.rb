class Admin::Store::UpcController < Admin::BaseController

  def index
    @upcs = Upc.order(:code)
    @upcs = @upcs.where("item IS NOT NULL AND item <> ''") if params[:allocated] == "1"
    @upcs = @upcs.where("item IS NULL OR item = ''") if params[:allocated] == "0"
    if params[:q].present?
      q = params[:q].strip
      digits = q.gsub(/[\s-]/, "")
      @upcs = @upcs.where("code LIKE ? OR item LIKE ? OR notes LIKE ?", "%#{digits}%", "%#{q}%", "%#{q}%")
    end

    respond_to do |format|
      format.html do
        @upcs = @upcs.paginate(page: params[:page], per_page: @per_page)
        # Products whose UPC field holds one of these codes
        @products_by_upc = Product.where(upc: @upcs.map(&:code)).select(:id, :name, :item_number, :upc).index_by(&:upc)
      end
      format.csv { send_data Upc.to_csv(@upcs) }
    end
  end

  def new
    @upc = Upc.new
  end

  def create
    @upc = Upc.new(upc_params)

    if @upc.save
      redirect_to admin_store_upc_index_path(q: @upc.code), notice: "UPC #{@upc.code} created."
    else
      render 'new', status: :unprocessable_entity
    end
  end

  def show
    @upc = Upc.find(params[:id])
  end

  def edit
    @upc = Upc.find(params[:id])
  end

  def update
    @upc = Upc.find(params[:id])

    if @upc.update(upc_params)
      redirect_to admin_store_upc_index_path(q: @upc.code), notice: "UPC #{@upc.code} saved."
    else
      render 'edit', status: :unprocessable_entity
    end
  end

  def destroy
    @upc = Upc.find(params[:id])
    @upc.destroy
    redirect_to admin_store_upc_index_path, notice: "UPC #{@upc.code} deleted."
  end


  def allocate_batch
    # CHECK IF TAG HAS BEEN USED PREVIOUSLY
    if params[:tag].blank? || Upc.exists?(item: params[:tag])
      flash[:error] = "The tag has already been used.  Please specify a different tag."
      return redirect_back(fallback_location: admin_root_path)
    end

    # CHECK IF ENOUGH UPC codes AVAILABLE
    qty = params[:quantity].to_i
    if qty < 1
      flash[:error] = "Enter how many UPC codes to allocate."
      return redirect_back(fallback_location: admin_root_path)
    end
    list = Upc.unallocated.order(:code).limit(qty)
    if list.length < qty
      flash[:error] = "Not enough available UPCs.  Requested: #{params[:quantity]},  available: #{list.length}"
      return redirect_back(fallback_location: admin_root_path)
    end

    # ALLOCATE
    Upc.where(id: list.collect(&:id)).update_all(item: params[:tag], updated_at: DateTime.now)
    flash[:notice] = "#{helpers.pluralize(qty, 'UPC code')} allocated to '#{params[:tag]}'."

    redirect_to action: :index, q: params[:tag]
  end


  private

  def upc_params
    params.require(:upc).permit(:code, :item, :notes, :flags, :image_label)
  end
end
