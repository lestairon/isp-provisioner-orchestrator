# frozen_string_literal: true

class CreateProvisioningEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :provisioning_events do |t|
      t.references :service_order, null: false, foreign_key: true
      t.string :event_type, null: false
      t.string :message, null: false
      t.jsonb :metadata, null: false, default: {}

      t.datetime :created_at, null: false
    end

    add_index :provisioning_events, %i[service_order_id created_at], order: { created_at: :desc }
  end
end
