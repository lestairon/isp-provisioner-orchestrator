# frozen_string_literal: true

module Provisioning
  class CancelOrder
    Result = Struct.new(:success, :message, keyword_init: true)

    def self.call(service_order:)
      new(service_order:).call
    end

    def initialize(service_order:)
      @service_order = service_order
    end

    def call
      return invalid_state unless service_order.transition_to?(:cancelled)

      order_cancelled_event = nil

      ActiveRecord::Base.transaction do
        transition_to_cancelled!
        mark_tasks_cancelled!
        order_cancelled_event = create_cancel_event
      end

      broadcast_updates(order_cancelled_event)

      Result.new(success: true, message: "Order cancelled.")
    end

    private

    attr_reader :service_order

    def invalid_state
      Result.new(success: false, message: "Only draft, queued, or provisioning orders can be cancelled.")
    end

    def transition_to_cancelled!
      service_order.update!(state: :cancelled)
    end

    def mark_tasks_cancelled!
      now = Time.current
      service_order.provisioning_tasks
        .where.not(state: :succeeded)
        .find_each do |task|
          task.update!(
            state: :cancelled,
            last_error: "Cancelled by operator",
            result_data: { error: "Cancelled by operator" },
            finished_at: now,
            duration_ms: task.started_at ? ((now - task.started_at) * 1000).round : nil
          )
        end
    end

    def create_cancel_event
      service_order.provisioning_events.create!(
        event_type: "order_cancelled",
        message: "Order cancelled by operator."
      )
    end

    def broadcast_updates(order_cancelled_event)
      service_order.reload
      Broadcaster.broadcast_all(service_order, event: order_cancelled_event)
    end
  end
end
