# frozen_string_literal: true

FactoryBot.define do
  factory :provisioning_task do
    service_order
    kind { "validate_order" }
    state { :pending }
    attempt_count { 0 }
    idempotency_key { SecureRandom.uuid }
  end
end
