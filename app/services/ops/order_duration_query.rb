# frozen_string_literal: true

module Ops
  # Aggregates end-to-end order duration based on task timestamps.
  class OrderDurationQuery
    def call
      tasks = ProvisioningTask.arel_table
      orders = ServiceOrder.arel_table

      ServiceOrder
        .joins(:provisioning_tasks)
        .where(tasks[:started_at].not_eq(nil))
        .where(tasks[:finished_at].not_eq(nil))
        .group(orders[:id])
        .select(
          orders[:id].as("order_id"),
          tasks[:started_at].minimum.as("order_started_at"),
          tasks[:finished_at].maximum.as("order_finished_at")
        )
    end

    def results
      call.map do |record|
        duration_ms = duration_ms(record.order_started_at, record.order_finished_at)
        {
          order_id: record.order_id,
          duration_ms: duration_ms
        }
      end
    end

    def summary
      durations = results.map { |row| row[:duration_ms] }.compact
      avg = durations.any? ? (durations.sum.to_f / durations.size).round(1) : 0.0

      {
        total_orders: durations.size,
        average_duration_ms: avg
      }
    end

    private

    def duration_ms(started_at, finished_at)
      return nil if started_at.nil? || finished_at.nil?

      ((finished_at - started_at) * 1000).round
    end
  end
end
