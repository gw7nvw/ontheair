class AddActivatorRawCallsignToConsolidatedSpot < ActiveRecord::Migration[8.0]
  def change
    add_column :consolidated_spots, :activator_raw_callsign, :string, array: true, default: []
    add_column :posts, :raw_callsign, :string 
  end
end
