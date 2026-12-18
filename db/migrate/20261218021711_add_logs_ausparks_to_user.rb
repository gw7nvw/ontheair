class AddLogsAusparksToUser < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :logs_ausparks, :boolean
  end
end
