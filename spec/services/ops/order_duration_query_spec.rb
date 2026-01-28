# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ops::OrderDurationQuery do
  describe "#summary" do
    it "calculates average order duration from task timestamps" do
      order = create(:service_order)
      start_time = 10.minutes.ago
      end_time = 8.minutes.ago

      create(:provisioning_task,
        service_order: order,
        kind: "validate_order",
        started_at: start_time,
        finished_at: start_time + 30.seconds
      )

      create(:provisioning_task,
        service_order: order,
        kind: "push_config",
        started_at: end_time - 10.seconds,
        finished_at: end_time
      )

      summary = described_class.new.summary

      expect(summary[:total_orders]).to eq(1)
      expect(summary[:average_duration_ms]).to be > 0
    end
  end
end
