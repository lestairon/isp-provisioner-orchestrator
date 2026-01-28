# frozen_string_literal: true

FactoryBot.define do
  factory :provisioning_event do
    service_order
    event_type { "order_queued" }
    message { "Service order queued for provisioning." }
    metadata { {} }
  end
end
