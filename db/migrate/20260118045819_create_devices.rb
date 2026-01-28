class CreateDevices < ActiveRecord::Migration[8.1]
  def change
    create_table :devices do |t|
      t.references :customer, null: true, foreign_key: true
      t.string :serial, null: false
      t.string :model, null: false
      t.string :mac
      t.integer :status, null: false, default: 0

      t.timestamps
    end

    add_index :devices, :serial, unique: true
    add_index :devices, :status
  end
end
