class AddDomainConstraints < ActiveRecord::Migration[8.1]
  def change
    add_check_constraint :service_orders,
      "segment IN ('residential', 'business', 'enterprise')",
      name: "service_orders_segment_check"

    add_check_constraint :service_orders,
      "plan IN ('basic_100mbps', 'pro_300mbps', 'enterprise_1000mbps')",
      name: "service_orders_plan_check"

    add_check_constraint :devices,
      "mac IS NULL OR mac ~* '^([0-9A-F]{2}:){5}[0-9A-F]{2}$'",
      name: "devices_mac_format_check"
  end
end
