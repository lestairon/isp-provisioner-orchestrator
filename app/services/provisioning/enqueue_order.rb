# frozen_string_literal: true

module Provisioning
  class EnqueueOrder
    Result = Struct.new(:success, :message, keyword_init: true)

    def self.call(service_order:)
      new(service_order:).call
    end

    def initialize(service_order:)
      @service_order = service_order
    end

    def call
      return already_processed_result unless can_enqueue?

      first_task = nil
      order_queued_event = nil

      ActiveRecord::Base.transaction do
        transition_to_queued
        order_queued_event = create_order_queued_event
        first_task = create_tasks_with_events
      end

      broadcast_updates(order_queued_event)

      enqueue_first_task(first_task) if first_task

      Result.new(success: true, message: "Order queued for provisioning with #{TaskPlan.call.size} tasks.")
    end

    private

    attr_reader :service_order

    def can_enqueue?
      service_order.draft?
    end

    def already_processed_result
      Result.new(
        success: false,
        message: "Order is already #{service_order.state}. Cannot re-queue."
      )
    end

    def transition_to_queued
      service_order.update!(state: :queued)
    end

    def create_order_queued_event
      service_order.provisioning_events.create!(
        event_type: "order_queued",
        message: "Service order queued for provisioning."
      ).tap { |event| @order_queued_event = event }
    end

    def broadcast_updates(order_queued_event)
      service_order.reload

      Broadcaster.broadcast_all(service_order, event: order_queued_event)
    end

    def create_tasks_with_events
      first_task = nil

      TaskPlan.call.each_with_index do |kind, index|
        task = create_task(kind, index)
        create_task_event(task)
        first_task ||= task
      end

      first_task
    end

    def create_task(kind, index)
      idempotency_key = generate_task_idempotency_key(kind, index)

      service_order.provisioning_tasks.create!(
        kind: kind,
        state: :pending,
        attempt_count: 0,
        idempotency_key: idempotency_key
      )
    end

    def create_task_event(task)
      service_order.provisioning_events.create!(
        event_type: "task_created",
        message: "Task '#{task.kind.humanize}' created.",
        metadata: { task_id: task.id, kind: task.kind }
      )
    end

    def generate_task_idempotency_key(kind, index)
      "#{service_order.idempotency_key}:task:#{index}:#{kind}"
    end

    def enqueue_first_task(task)
      Provisioning::RunTaskJob.perform_later(task.id)
    end
  end
end
