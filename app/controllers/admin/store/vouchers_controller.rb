class Admin::Store::VouchersController < Admin::BaseController
  # Only unused codes can be deleted: a used one is tied to an order's credit.
  def destroy
    voucher = authorize Voucher.find(params[:id])
    if voucher.amount_used > 0
      flash[:error] = "Code #{voucher.code} has been used and can't be deleted."
    else
      voucher.destroy
      flash[:notice] = "Code #{voucher.code} deleted."
    end
    redirect_to admin_store_voucher_group_path(voucher.voucher_group_id)
  end

  # Marks a code as handed out, so it isn't given to someone else.
  def issue
    voucher = authorize Voucher.find(params[:id]), :update?
    voucher.update_attribute(:issued, true)
    redirect_to admin_store_voucher_group_path(voucher.voucher_group_id), notice: "Code #{voucher.code} marked as issued."
  end
end
