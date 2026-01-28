class CreateServiceOrders < ActiveRecord::Migration[8.1]
  def change
    create_table :service_orders do |t|
      t.references :customer, null: false, foreign_key: true
      t.references :device, null: false, foreign_key: true
      t.string :plan, null: false
      t.string :segment, null: false
      t.integer :state, null: false, default: 0
      t.uuid :idempotency_key, null: false

      t.timestamps
    end

    add_index :service_orders, :idempotency_key, unique: true
    add_index :service_orders, :state
  end
end
