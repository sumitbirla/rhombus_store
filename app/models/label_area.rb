# == Schema Information
#
# Table name: store_label_areas
#
#  id             :integer          not null, primary key
#  height         :decimal(6, 3)    not null
#  left           :decimal(6, 3)    not null
#  name           :string(255)      not null
#  top            :decimal(6, 3)    not null
#  width          :decimal(6, 3)    not null
#  created_at     :datetime
#  updated_at     :datetime
#  label_sheet_id :integer
#
# Indexes
#
#  index_label_areas_on_label_sheet_id  (label_sheet_id)
#

class LabelArea < ActiveRecord::Base
  self.table_name = "store_label_areas"
  belongs_to :label_sheet, optional: true

  validates_presence_of :label_sheet_id, :name, :top, :left, :width, :height
  validates_numericality_of :top, :left, greater_than_or_equal_to: 0, allow_nil: true
  validates_numericality_of :width, :height, greater_than: 0, allow_nil: true
  validate :fits_on_sheet

  private

  def fits_on_sheet
    return if label_sheet.nil? || [left, top, width, height].any?(&:nil?)
    errors.add(:width, "runs past the sheet's #{format('%g', label_sheet.width)}\" width") if left + width > label_sheet.width
    errors.add(:height, "runs past the sheet's #{format('%g', label_sheet.height)}\" height") if top + height > label_sheet.height
  end
end
