class AddLocationToConsolidatedSpots < ActiveRecord::Migration[8.0]
  def change
    add_column :consolidated_spots, :location, :st_point, srid: 4326, geographic: false
  end
end
