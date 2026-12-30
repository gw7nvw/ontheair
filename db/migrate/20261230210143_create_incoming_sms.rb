class CreateIncomingSms < ActiveRecord::Migration[8.0]
  def change
    create_table :incoming_sms do |t|
      t.string :digest, null: false
      t.datetime :created_at, null: false
    end

    add_index :incoming_sms, :digest, unique: true
    add_index :incoming_sms, :created_at
  end
end
