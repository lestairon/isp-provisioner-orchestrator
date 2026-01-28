# frozen_string_literal: true

module Provisioning
  class RunTaskJob < ApplicationJob
    queue_as :provisioning

    sidekiq_options retry: 5

    MAX_ATTEMPTS = 5

    def perform(task_id)
      task = ProvisioningTask.find_by(id: task_id)
      return if task.nil?

      with_logging_context(task) do
        execute_with_lock(task)
      end
    end

    private

    def with_logging_context(task)
      Rails.logger.tagged(
        "job_id:#{job_id}",
        "task_id:#{task.id}",
        "service_order_id:#{task.service_order_id}"
      ) do
        yield
      end
    end

    def execute_with_lock(task)
      retry_error = nil
      broadcast_data = nil

      task.with_lock do
        return if already_completed?(task)
        return if order_cancelled?(task)

        retry_error, broadcast_data = execute_task(task)
      end

      perform_broadcasts(broadcast_data) if broadcast_data

      raise retry_error if retry_error
    end

    def already_completed?(task)
      if task.succeeded?
        log_milestone(:skipped, task, reason: "already_succeeded")
        true
      else
        false
      end
    end

    def order_cancelled?(task)
      return false unless task.service_order.cancelled?

      log_milestone(:skipped, task, reason: "order_cancelled")
      true
    end

    def execute_task(task)
      @events = []
      @order_state_changed = false

      service_order = task.service_order

      transition_order_to_provisioning!(service_order)

      start_task!(task, service_order)

      begin
        result = run_task_strategy(task)

        complete_task!(task, service_order, result)

        broadcast_data = { service_order: service_order, events: @events, order_state_changed: @order_state_changed }
        [ nil, broadcast_data ]
      rescue Provisioning::Errors::BaseError => e
        error_to_reraise = handle_provisioning_error(task, service_order, e)
        broadcast_data = { service_order: service_order, events: @events, order_state_changed: @order_state_changed }
        [ error_to_reraise, broadcast_data ]
      rescue StandardError => e
        error_to_reraise = handle_unexpected_error(task, service_order, e)
        broadcast_data = { service_order: service_order, events: @events, order_state_changed: @order_state_changed }
        [ error_to_reraise, broadcast_data ]
      end
    end

    def perform_broadcasts(data)
      service_order = data[:service_order]
      events = data[:events]

      service_order.reload

      Broadcaster.broadcast_status(service_order) if data[:order_state_changed]

      Broadcaster.broadcast_tasks(service_order)

      events.each do |event|
        Broadcaster.broadcast_event(event)
      end
    end

    def transition_order_to_provisioning!(service_order)
      return unless service_order.transition_to?(:provisioning)

      service_order.update!(state: :provisioning)
      @order_state_changed = true
      log_milestone(:order_state_changed, service_order.provisioning_tasks.first,
                    from: "queued", to: "provisioning")
    end

    def start_task!(task, service_order)
      log_milestone(:task_started, task, attempt: task.attempt_count + 1)

      task.update!(
        state: :running,
        attempt_count: task.attempt_count + 1,
        started_at: Time.current,
        finished_at: nil,
        duration_ms: nil
      )

      emit_event(service_order, "task_started",
        "Task '#{task.kind.humanize}' started (attempt #{task.attempt_count}).",
        task_id: task.id,
        kind: task.kind,
        attempt: task.attempt_count
      )
    end

    def run_task_strategy(task)
      strategy = Provisioning::Tasks::Base.for(task)
      strategy.execute
    end

    def complete_task!(task, service_order, result)
      finished_at, duration_ms = finish_task_attempt(task)
      task.update!(
        state: :succeeded,
        last_error: nil,
        result_data: result,
        finished_at: finished_at,
        duration_ms: duration_ms
      )

      log_milestone(:task_succeeded, task, result_keys: result.keys)

      emit_event(service_order, "task_succeeded",
        "Task '#{task.kind.humanize}' succeeded.",
        task_id: task.id,
        kind: task.kind,
        attempt: task.attempt_count,
        result: result
      )

      if all_tasks_succeeded?(service_order)
        complete_order!(service_order)
      else
        enqueue_next_task!(service_order)
      end
    end

    def handle_provisioning_error(task, service_order, error)
      normalized_error = error.to_normalized_string
      task.update!(
        last_error: normalized_error,
        result_data: { error: normalized_error, error_metadata: error.to_event_metadata }
      )

      log_milestone(:task_failed, task,
                    error_class: error.class.name,
                    error_message: error.message,
                    attempt: task.attempt_count)

      emit_event(service_order, "task_failed",
        "Task '#{task.kind.humanize}' failed: #{error.message}",
        task_id: task.id,
        kind: task.kind,
        attempt: task.attempt_count,
        **error.to_event_metadata
      )

      handle_retry_or_fail(task, service_order, error)
    end

    def handle_unexpected_error(task, service_order, error)
      normalized_error = "#{error.class.name}: #{error.message}"
      task.update!(
        last_error: normalized_error,
        result_data: { error: normalized_error, error_class: error.class.name }
      )

      log_milestone(:task_failed, task,
                    error_class: error.class.name,
                    error_message: error.message,
                    attempt: task.attempt_count,
                    unexpected: true)

      emit_event(service_order, "task_failed",
        "Task '#{task.kind.humanize}' failed unexpectedly: #{error.message}",
        task_id: task.id,
        kind: task.kind,
        attempt: task.attempt_count,
        error_class: error.class.name,
        error_type: "unexpected_error",
        error_message: error.message
      )

      handle_retry_or_fail(task, service_order, error)
    end

    def handle_retry_or_fail(task, service_order, error)
      finished_at, duration_ms = finish_task_attempt(task)

      if task.attempt_count >= MAX_ATTEMPTS
        fail_task_permanently!(task, service_order, finished_at: finished_at, duration_ms: duration_ms)
        nil
      else
        task.update!(state: :retrying, finished_at: finished_at, duration_ms: duration_ms)
        log_milestone(:task_retrying, task, attempt: task.attempt_count, max_attempts: MAX_ATTEMPTS)
        error
      end
    end

    def fail_task_permanently!(task, service_order, finished_at:, duration_ms:)
      task.update!(state: :failed, finished_at: finished_at, duration_ms: duration_ms)

      service_order.update!(state: :failed)
      @order_state_changed = true

      log_milestone(:task_permanently_failed, task,
                    max_attempts: MAX_ATTEMPTS,
                    last_error: task.last_error)

      emit_event(service_order, "order_failed",
        "Order failed: task '#{task.kind.humanize}' exceeded max attempts (#{MAX_ATTEMPTS}).",
        task_id: task.id,
        kind: task.kind,
        max_attempts: MAX_ATTEMPTS,
        last_error: task.last_error
      )
    end

    def all_tasks_succeeded?(service_order)
      service_order.provisioning_tasks.all?(&:succeeded?)
    end

    def complete_order!(service_order)
      service_order.update!(state: :active)
      @order_state_changed = true

      log_milestone(:order_completed, service_order.provisioning_tasks.first,
                    order_id: service_order.id)

      emit_event(service_order, "order_succeeded",
        "Order provisioning completed successfully. Service is now active.",
        {}
      )
    end

    def enqueue_next_task!(service_order)
      next_task = service_order.provisioning_tasks
        .where(state: :pending)
        .order(:created_at)
        .first

      return if next_task.nil?

      log_milestone(:enqueuing_next_task, next_task, next_task_kind: next_task.kind)
      Provisioning::RunTaskJob.perform_later(next_task.id)
    end

    def emit_event(service_order, event_type, message, metadata)
      enriched_metadata = metadata.merge(job_id: job_id)
      event = service_order.provisioning_events.create!(
        event_type: event_type,
        message: message,
        metadata: enriched_metadata
      )
      @events << event
      event
    end

    def log_milestone(milestone, task, **metadata)
      log_data = {
        milestone: milestone,
        task_id: task.id,
        task_kind: task.kind,
        service_order_id: task.service_order_id,
        **metadata
      }

      case milestone
      when :task_started, :task_succeeded, :order_completed, :enqueuing_next_task
        Rails.logger.info(log_data.to_json)
      when :task_failed, :task_permanently_failed
        Rails.logger.error(log_data.to_json)
      when :task_retrying
        Rails.logger.warn(log_data.to_json)
      else
        Rails.logger.debug(log_data.to_json)
      end
    end

    def finish_task_attempt(task)
      finished_at = Time.current
      duration_ms = task.started_at ? ((finished_at - task.started_at) * 1000).round : nil
      [finished_at, duration_ms]
    end
  end
end
