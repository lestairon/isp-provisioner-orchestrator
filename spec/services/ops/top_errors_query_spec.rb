# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ops::TopErrorsQuery do
  describe "#results" do
    let!(:customer) { create(:customer) }
    let!(:device) { create(:device, customer: customer) }
    let!(:order) { create(:service_order, customer: customer, device: device) }

    context "with failed tasks containing errors" do
      it "groups errors by message and counts occurrences" do
        # Create 3 tasks with the same error
        3.times do
          create(:provisioning_task,
                 service_order: order,
                 state: :failed,
                 kind: "push_config",
                 last_error: "Connection timeout to device")
        end

        # Create 2 tasks with a different error
        2.times do |i|
          create(:provisioning_task,
                 service_order: order,
                 state: :failed,
                 kind: "verify_connectivity",
                 last_error: "Device unreachable")
        end

        results = described_class.new(days: 7).results

        expect(results.size).to eq(2)

        # Results ordered by occurrence count DESC
        expect(results.first[:error_message]).to include("Connection timeout")
        expect(results.first[:occurrence_count]).to eq(3)

        expect(results.second[:error_message]).to include("Device unreachable")
        expect(results.second[:occurrence_count]).to eq(2)
      end

      it "normalizes errors by first line" do
        # Same first line, different stack traces
        create(:provisioning_task,
               service_order: order,
               state: :failed,
               last_error: "RuntimeError: Something went wrong\n  at line 42\n  at line 10")

        create(:provisioning_task,
               service_order: order,
               state: :failed,
               kind: "push_config",
               last_error: "RuntimeError: Something went wrong\n  at line 99\n  at line 5")

        results = described_class.new(days: 7).results

        expect(results.size).to eq(1)
        expect(results.first[:occurrence_count]).to eq(2)
        expect(results.first[:error_message]).to include("RuntimeError")
      end

      it "includes sample task kinds that produced the error" do
        create(:provisioning_task,
               service_order: order,
               state: :failed,
               kind: "push_config",
               last_error: "Network error")

        create(:provisioning_task,
               service_order: order,
               state: :failed,
               kind: "verify_connectivity",
               last_error: "Network error")

        results = described_class.new(days: 7).results

        expect(results.first[:sample_kinds]).to contain_exactly("push_config", "verify_connectivity")
      end

      it "filters by time window" do
        # Recent error
        create(:provisioning_task,
               service_order: order,
               state: :failed,
               last_error: "Recent error")

        # Old error (outside 7 day window)
        old_task = create(:provisioning_task,
                          service_order: order,
                          state: :failed,
                          kind: "push_config",
                          last_error: "Old error")
        old_task.update_column(:updated_at, 10.days.ago)

        results = described_class.new(days: 7).results

        expect(results.size).to eq(1)
        expect(results.first[:error_message]).to include("Recent error")
      end

      it "respects the limit parameter" do
        5.times do |i|
          create(:provisioning_task,
                 service_order: order,
                 state: :failed,
                 kind: "push_config",
                 last_error: "Error #{i}")
        end

        results = described_class.new(days: 7, limit: 3).results

        expect(results.size).to eq(3)
      end
    end

    context "with no errors" do
      it "returns empty results when no failed tasks" do
        create(:provisioning_task, service_order: order, state: :succeeded)

        results = described_class.new(days: 7).results

        expect(results).to be_empty
      end

      it "returns empty results when failed tasks have no error message" do
        create(:provisioning_task,
               service_order: order,
               state: :failed,
               last_error: nil)

        results = described_class.new(days: 7).results

        expect(results).to be_empty
      end
    end
  end

  describe "#total_unique_errors" do
    it "counts distinct error messages" do
      customer = create(:customer)
      device = create(:device, customer: customer)
      order = create(:service_order, customer: customer, device: device)

      # 3 occurrences of error A
      3.times do
        create(:provisioning_task,
               service_order: order,
               state: :failed,
               kind: "push_config",
               last_error: "Error A")
      end

      # 2 occurrences of error B
      2.times do |i|
        create(:provisioning_task,
               service_order: order,
               state: :failed,
               kind: "verify_connectivity",
               last_error: "Error B")
      end

      total = described_class.new(days: 7).total_unique_errors

      expect(total).to eq(2)
    end
  end
end
