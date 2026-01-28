# frozen_string_literal: true

class ProvisioningEvent < ApplicationRecord
  belongs_to :service_order

  EVENT_TYPES = %w[
    order_queued
    order_succeeded
    order_failed
    order_retry
    order_cancelled
    task_created
    task_started
    task_succeeded
    task_failed
  ].freeze

  validates :event_type, presence: true, inclusion: { in: EVENT_TYPES }
  validates :message, presence: true

  scope :recent_first, -> { order(created_at: :desc) }
end
