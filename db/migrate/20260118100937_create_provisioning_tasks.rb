# frozen_string_literal: true

class CreateProvisioningTasks < ActiveRecord::Migration[8.1]
  def change
    create_table :provisioning_tasks do |t|
      t.references :service_order, null: false, foreign_key: true
      t.string :kind, null: false
      t.integer :state, null: false, default: 0
      t.integer :attempt_count, null: false, default: 0
      t.text :last_error
      t.string :idempotency_key, null: false

      t.timestamps
    end

    add_index :provisioning_tasks, :idempotency_key, unique: true
    add_index :provisioning_tasks, %i[service_order_id state]
  end
end
