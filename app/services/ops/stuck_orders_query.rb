# frozen_string_literal: true

module Ops
  # Query object to find "stuck" orders in provisioning.
  class StuckOrdersQuery
    DEFAULT_THRESHOLD_MINUTES = 10

    attr_reader :threshold_minutes

    def initialize(threshold_minutes: DEFAULT_THRESHOLD_MINUTES)
      @threshold_minutes = threshold_minutes
    end

    def call
      orders = ServiceOrder.arel_table
      tasks = ProvisioningTask.arel_table
      devices = Device.arel_table
      customers = Customer.arel_table

      threshold_time = threshold_minutes.minutes.ago

      active_states = ProvisioningTask.states.values_at(:pending, :running, :retrying)

      stuck_task_subquery = ProvisioningTask
        .where(tasks[:service_order_id].eq(orders[:id]))
        .where(tasks[:state].in(active_states))
        .where(tasks[:updated_at].lt(threshold_time))

      ServiceOrder
        .joins(:customer, :device, :provisioning_tasks)
        .where(state: :provisioning)
        .where(stuck_task_subquery.arel.exists)
        .select(
          orders[:id].as("order_id"),
          customers[:name].as("customer_name"),
          devices[:serial].as("device_serial"),
          devices[:model].as("device_model"),
          orders[:segment],
          tasks[:updated_at].maximum.as("last_task_update"),
          Arel.sql(current_task_state_sql)
        )
        .group(
          orders[:id],
          customers[:name],
          devices[:serial],
          devices[:model],
          orders[:segment]
        )
        .order(Arel.sql("last_task_update ASC"))
    end

    def results
      call.map do |record|
        {
          order_id: record.order_id,
          customer_name: record.customer_name,
          device_serial: record.device_serial,
          device_model: record.device_model,
          segment: record.segment,
          last_task_update: record.last_task_update,
          current_task_state: record.current_task_state
        }
      end
    end

    private

    # Use a correlated subquery to pick the latest task state.
    def current_task_state_sql
      <<~SQL.squish
        (
          SELECT CASE provisioning_tasks.state
            WHEN 0 THEN 'pending'
            WHEN 1 THEN 'running'
            WHEN 2 THEN 'succeeded'
            WHEN 3 THEN 'failed'
            WHEN 4 THEN 'retrying'
          END
          FROM provisioning_tasks
          WHERE provisioning_tasks.service_order_id = service_orders.id
          ORDER BY provisioning_tasks.updated_at DESC
          LIMIT 1
        ) AS current_task_state
      SQL
    end
  end
end
