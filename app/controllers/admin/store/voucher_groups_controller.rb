class Admin::Store::VoucherGroupsController < Admin::BaseController

  def index
    authorize VoucherGroup.new
    @voucher_groups = VoucherGroup.order(created_at: :desc)

    respond_to do |format|
      format.html { @voucher_groups = @voucher_groups.paginate(page: params[:page], per_page: @per_page) }
      format.csv { send_data VoucherGroup.to_csv(@voucher_groups) }
    end
  end

  def new
    @voucher_group = authorize VoucherGroup.new
    render 'edit'
  end

  def create
    @voucher_group = authorize VoucherGroup.new(voucher_group_params)

    if @voucher_group.save
      redirect_to admin_store_voucher_group_path(@voucher_group), notice: "Voucher group created. Generate its codes below."
    else
      render 'edit'
    end
  end

  def show
    @voucher_group = authorize VoucherGroup.find(params[:id])
    @vouchers = @voucher_group.vouchers.order(:id)

    respond_to do |format|
      format.html
      format.csv do
        csv = CSV.generate do |rows|
          rows << %w[code value expires issued amount_used remaining]
          @vouchers.each do |v|
            rows << [v.code, @voucher_group.value, @voucher_group.expires&.iso8601, v.issued ? "yes" : "no",
                     v.amount_used, [@voucher_group.value - v.amount_used, 0].max]
          end
        end
        send_data csv, filename: "vouchers-#{@voucher_group.id}-#{@voucher_group.name.parameterize}.csv"
      end
    end
  end

  def edit
    @voucher_group = authorize VoucherGroup.find(params[:id])
  end

  def update
    @voucher_group = authorize VoucherGroup.find(params[:id])

    if @voucher_group.update(voucher_group_params)
      redirect_to admin_store_voucher_group_path(@voucher_group), notice: "Voucher group saved."
    else
      render 'edit'
    end
  end

  def destroy
    @voucher_group = authorize VoucherGroup.find(params[:id])
    @voucher_group.destroy
    redirect_to admin_store_voucher_groups_path, notice: "Voucher group deleted."
  end

  CODE_LENGTHS = [8, 12, 16, 20].freeze
  MAX_CODES = 1000

  # Generates random hex codes for a group. Codes are looked up across all
  # groups at checkout, so each one is checked against existing codes.
  def create_vouchers
    authorize Voucher, :create?
    group = VoucherGroup.find(params[:voucher_group_id])
    num = params[:num].to_i
    len = params[:len].to_i

    unless num.between?(1, MAX_CODES) && CODE_LENGTHS.include?(len)
      return redirect_to admin_store_voucher_group_path(group),
                         flash: { error: "Choose 1–#{MAX_CODES} codes and a length of #{CODE_LENGTHS.to_sentence(last_word_connector: ' or ')}." }
    end

    created = 0
    Voucher.transaction do
      while created < num
        code = SecureRandom.hex(len / 2)
        next if Voucher.exists?(code: code)
        group.vouchers.create!(code: code)
        created += 1
      end
    end

    redirect_to admin_store_voucher_group_path(group), notice: "#{helpers.pluralize(created, 'code')} generated."
  end


  private

  def voucher_group_params
    params.require(:voucher_group).permit(:name, :value, :expires)
  end

end
