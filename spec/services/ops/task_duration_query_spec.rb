# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ops::TaskDurationQuery do
  describe "#results" do
    it "returns average durations by task kind" do
      order = create(:service_order)

      create(:provisioning_task, service_order: order, kind: "validate_order", duration_ms: 1000)
      create(:provisioning_task, service_order: order, kind: "validate_order", duration_ms: 2000)
      create(:provisioning_task, service_order: order, kind: "push_config", duration_ms: 500)

      results = described_class.new.results

      validate_row = results.find { |row| row[:kind] == "validate_order" }
      push_row = results.find { |row| row[:kind] == "push_config" }

      expect(validate_row[:avg_duration_ms]).to eq(1500.0)
      expect(validate_row[:sample_count]).to eq(2)
      expect(push_row[:avg_duration_ms]).to eq(500.0)
      expect(push_row[:sample_count]).to eq(1)
    end
  end
end
