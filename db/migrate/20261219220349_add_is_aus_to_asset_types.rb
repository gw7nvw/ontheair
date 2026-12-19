class AddIsAusToAssetTypes < ActiveRecord::Migration[8.0]
  def change
    add_column :asset_types, :is_aus, :boolean
  end
end
