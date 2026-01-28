# frozen_string_literal: true

FactoryBot.define do
  factory :service_order do
    customer
    device
    plan { "basic_100mbps" }
    segment { "residential" }
    state { :draft }
    idempotency_key { SecureRandom.uuid }
  end
end
