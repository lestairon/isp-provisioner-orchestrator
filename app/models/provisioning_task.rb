# frozen_string_literal: true

class ProvisioningTask < ApplicationRecord
  belongs_to :service_order

  KINDS = %w[validate_order allocate_network generate_config push_config verify_connectivity].freeze

  enum :state, {
    pending: 0,
    running: 1,
    succeeded: 2,
    failed: 3,
    retrying: 4,
    cancelled: 5
  }

  validates :kind, presence: true, inclusion: { in: KINDS }
  validates :state, presence: true
  validates :idempotency_key, presence: true, uniqueness: true
  validates :attempt_count, presence: true, numericality: { greater_than_or_equal_to: 0 }

  scope :ordered, -> { order(:created_at) }
end
