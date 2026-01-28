# frozen_string_literal: true

class ServiceOrder < ApplicationRecord
  has_paper_trail

  SEGMENTS = %w[residential business enterprise].freeze
  PLANS = %w[basic_100mbps pro_300mbps enterprise_1000mbps].freeze

  belongs_to :customer
  belongs_to :device
  has_many :provisioning_tasks, dependent: :destroy
  has_many :provisioning_events, dependent: :destroy

  enum :state, {
    draft: 0,
    queued: 1,
    provisioning: 2,
    active: 3,
    failed: 4,
    cancelled: 5
  }

  validates :plan, presence: true
  validates :plan, inclusion: { in: PLANS }
  validates :segment, presence: true, inclusion: { in: SEGMENTS }
  validates :state, presence: true
  validates :idempotency_key, presence: true, uniqueness: true

  before_validation :generate_idempotency_key, on: :create
  validate :state_transition_allowed, if: :will_save_change_to_state?
  validate :initial_state_is_draft, on: :create

  def transition_to?(next_state)
    allowed_state_transitions[state.to_s].include?(next_state.to_s)
  end

  private

  def initial_state_is_draft
    return if state == "draft"

    errors.add(:state, "must start as draft")
  end

  def state_transition_allowed
    from_state = state_in_database || "draft"
    return if from_state == state

    next_states = allowed_state_transitions[from_state.to_s] || []
    return if next_states.include?(state)

    errors.add(:state, "cannot transition from #{from_state} to #{state}")
  end

  def allowed_state_transitions
    {
      "draft" => %w[queued cancelled],
      "queued" => %w[provisioning cancelled],
      "provisioning" => %w[active failed cancelled],
      "active" => [],
      "failed" => %w[queued],
      "cancelled" => []
    }
  end

  def generate_idempotency_key
    self.idempotency_key ||= SecureRandom.uuid
  end
end
