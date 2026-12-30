class SetDefaultAusParksToTrue < ActiveRecord::Migration[8.0]
  def change
    change_column :users, :logs_ausparks, :boolean, :default => true
  end
end
