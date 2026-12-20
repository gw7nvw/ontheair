class AddLogsSotaToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :logs_sota, :boolean, default: true
  end
end
