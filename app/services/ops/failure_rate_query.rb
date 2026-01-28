# frozen_string_literal: true

module Ops
  # Query object to calculate failure rates by device model and segment.
  class FailureRateQuery
    DEFAULT_HOURS = 24

    attr_reader :hours

    def initialize(hours: DEFAULT_HOURS)
      @hours = hours
    end

    def call
      orders = ServiceOrder.arel_table
      tasks = ProvisioningTask.arel_table
      devices = Device.arel_table
      terminal_states = [
        ProvisioningTask.states[:failed],
        ProvisioningTask.states[:succeeded]
      ]

      since_time = hours.hours.ago

      ProvisioningTask
        .joins(service_order: :device)
        .where(tasks[:updated_at].gteq(since_time))
        .where(tasks[:state].in(terminal_states))
        .group(devices[:model], orders[:segment])
        .select(
          devices[:model].as("device_model"),
          orders[:segment],
          Arel.star.count.as("total_count"),
          Arel.sql(failed_count_sql).as("failed_count"),
          Arel.sql(success_count_sql).as("success_count")
        )
        .order(failed_count: :desc)
    end

    def results
      call.map do |record|
        total = record.total_count.to_i
        failed = record.failed_count.to_i
        succeeded = record.success_count.to_i

        failure_rate = total.positive? ? (failed.to_f / total * 100).round(1) : 0.0
        success_rate = total.positive? ? (succeeded.to_f / total * 100).round(1) : 0.0

        {
          device_model: record.device_model,
          segment: record.segment,
          total_count: total,
          failed_count: failed,
          success_count: succeeded,
          failure_rate: failure_rate,
          success_rate: success_rate
        }
      end
    end

    def summary
      all_results = results
      {
        total_groups: all_results.size,
        total_tasks: all_results.sum { |r| r[:total_count] },
        total_failures: all_results.sum { |r| r[:failed_count] },
        overall_failure_rate: calculate_overall_failure_rate(all_results)
      }
    end

    private

    def failed_count_sql
      "SUM(CASE WHEN provisioning_tasks.state = #{ProvisioningTask.states[:failed]} THEN 1 ELSE 0 END)"
    end

    def success_count_sql
      "SUM(CASE WHEN provisioning_tasks.state = #{ProvisioningTask.states[:succeeded]} THEN 1 ELSE 0 END)"
    end

    def calculate_overall_failure_rate(all_results)
      total = all_results.sum { |r| r[:total_count] }
      failed = all_results.sum { |r| r[:failed_count] }
      total.positive? ? (failed.to_f / total * 100).round(1) : 0.0
    end
  end
end
