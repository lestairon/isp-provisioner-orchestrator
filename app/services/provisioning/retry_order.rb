# frozen_string_literal: true

module Provisioning
  class RetryOrder
    Result = Struct.new(:success, :message, keyword_init: true)

    def self.call(service_order:)
      new(service_order:).call
    end

    def initialize(service_order:)
      @service_order = service_order
    end

    def call
      return invalid_state unless service_order.failed?

      order_retry_event = nil

      ActiveRecord::Base.transaction do
        reset_tasks!
        transition_to_queued!
        order_retry_event = create_retry_event
      end

      broadcast_updates(order_retry_event)
      enqueue_first_pending_task

      Result.new(success: true, message: "Order re-queued for provisioning retry.")
    end

    private

    attr_reader :service_order

    def invalid_state
      Result.new(success: false, message: "Only failed orders can be retried.")
    end

    def reset_tasks!
      service_order.provisioning_tasks
        .where.not(state: :succeeded)
        .find_each do |task|
          task.update!(
            state: :pending,
            attempt_count: 0,
            last_error: nil,
            result_data: {},
            started_at: nil,
            finished_at: nil,
            duration_ms: nil
          )
        end
    end

    def transition_to_queued!
      service_order.update!(state: :queued)
    end

    def create_retry_event
      service_order.provisioning_events.create!(
        event_type: "order_retry",
        message: "Order retry requested; re-queued for provisioning."
      )
    end

    def broadcast_updates(order_retry_event)
      service_order.reload
      Broadcaster.broadcast_all(service_order, event: order_retry_event)
    end

    def enqueue_first_pending_task
      first_task = service_order.provisioning_tasks
        .where(state: :pending)
        .order(:created_at)
        .first

      return if first_task.nil?

      Provisioning::RunTaskJob.perform_later(first_task.id)
    end
  end
end
