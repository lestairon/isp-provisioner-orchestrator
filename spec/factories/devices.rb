# frozen_string_literal: true

FactoryBot.define do
  factory :device do
    customer { nil }
    serial { Faker::Alphanumeric.unique.alphanumeric(number: 12).upcase }
    model { Faker::Device.model_name }
    mac { Faker::Internet.mac_address }
    status { :inventory }
    simulate_unreachable { false }
  end
end
