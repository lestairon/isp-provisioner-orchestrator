# frozen_string_literal: true

class Device < ApplicationRecord
  has_paper_trail

  MAC_ADDRESS_REGEX = /\A([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}\z/

  belongs_to :customer, optional: true
  has_many :service_orders, dependent: :restrict_with_error

  enum :status, {
    inventory: 0,
    assigned: 1,
    active: 2,
    retired: 3
  }

  validates :serial, presence: true, uniqueness: true
  validates :model, presence: true
  validates :status, presence: true
  validates :mac, format: { with: MAC_ADDRESS_REGEX, message: "must be MAC format (AA:BB:CC:DD:EE:FF)" },
                  allow_blank: true

  # Failure injection for testing
  # When true, Network::DeviceClient operations will fail
  def simulate_unreachable?
    simulate_unreachable
  end
end
