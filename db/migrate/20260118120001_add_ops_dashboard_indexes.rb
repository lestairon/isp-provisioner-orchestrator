# frozen_string_literal: true

# This migration adds indexes to support the /ops dashboard queries.
#
# Index justifications:
#
# 1. provisioning_tasks.updated_at
#    - Used by "Stuck orders" query to find tasks where last update is older than X minutes
#    - Enables efficient range scans on updated_at for time-based filtering
#
# 2. devices.model
#    - Used by "Failure rate by device model and segment" query
#    - Enables efficient GROUP BY on device model
#
# 3. provisioning_events.created_at
#    - Used by "Top error messages" query to filter events in the last 7 days
#    - Enables efficient range scans on created_at for time-based filtering
#
# Already existing indexes (verified in schema):
# - service_orders.state (index_service_orders_on_state)
# - provisioning_tasks(service_order_id, state) (index_provisioning_tasks_on_service_order_id_and_state)
#
class AddOpsDashboardIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # Index for stuck orders query - filtering by updated_at
    add_index :provisioning_tasks, :updated_at,
              name: "index_provisioning_tasks_on_updated_at",
              algorithm: :concurrently,
              if_not_exists: true

    # Index for failure rate by device model query
    add_index :devices, :model,
              name: "index_devices_on_model",
              algorithm: :concurrently,
              if_not_exists: true

    # Index for top error messages query - filtering by created_at
    add_index :provisioning_events, :created_at,
              name: "index_provisioning_events_on_created_at",
              algorithm: :concurrently,
              if_not_exists: true
  end
end
