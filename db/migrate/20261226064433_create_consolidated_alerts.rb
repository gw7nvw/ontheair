class CreateConsolidatedAlerts < ActiveRecord::Migration[5.0]
  def change
    create_table :consolidated_alerts do |t|
      t.string   "code", default: [], array: true
      t.string   "name", default: [], array: true
      t.string   "act_type", default: [], array: true
      t.string   "act_callsign"
      t.datetime "act_time"
      t.string   "frequency"
      t.string   "mode"
      t.string   "comments"
      t.integer  "duration"
      t.string   "dxcc"
      t.string   "continent"
      t.boolean  "is_qrp"
      t.string   "post_id"
      t.st_point  "location",   srid: 4326, spatial: true

      t.timestamps

    end
  end
end
