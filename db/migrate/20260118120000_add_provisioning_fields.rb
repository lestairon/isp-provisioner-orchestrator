# frozen_string_literal: true

class AddProvisioningFields < ActiveRecord::Migration[8.1]
  def change
    # ServiceOrder fields for network allocation and config
    add_column :service_orders, :pppoe_username, :string
    add_column :service_orders, :pppoe_password, :string
    add_column :service_orders, :vlan_id, :integer
    add_column :service_orders, :network_profile, :jsonb, default: {}
    add_column :service_orders, :config_text, :text

    # Device field for failure injection in tests
    add_column :devices, :simulate_unreachable, :boolean, default: false, null: false
  end
end
