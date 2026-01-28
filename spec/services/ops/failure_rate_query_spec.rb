# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ops::FailureRateQuery do
  describe "#results" do
    let!(:customer) { create(:customer) }

    context "with failed and succeeded tasks" do
      it "groups failures by device model and segment" do
        device1 = create(:device, customer: customer, model: "RouterX100")
        device2 = create(:device, customer: customer, model: "RouterY200")

        # Residential segment with RouterX100 - 2 failed, 3 succeeded
        order1 = create(:service_order, customer: customer, device: device1, segment: "residential")
        create(:provisioning_task, service_order: order1, state: :failed)
        create(:provisioning_task, service_order: order1, state: :failed, kind: "push_config")
        create(:provisioning_task, service_order: order1, state: :succeeded, kind: "validate_order")
        create(:provisioning_task, service_order: order1, state: :succeeded, kind: "allocate_network")
        create(:provisioning_task, service_order: order1, state: :succeeded, kind: "generate_config")

        # Business segment with RouterY200 - 1 failed, 1 succeeded
        order2 = create(:service_order, customer: customer, device: device2, segment: "business")
        create(:provisioning_task, service_order: order2, state: :failed)
        create(:provisioning_task, service_order: order2, state: :succeeded, kind: "push_config")

        results = described_class.new(hours: 24).results

        expect(results.size).to eq(2)

        # Results are ordered by failed_count DESC
        router_x_result = results.find { |r| r[:device_model] == "RouterX100" }
        router_y_result = results.find { |r| r[:device_model] == "RouterY200" }

        expect(router_x_result[:total_count]).to eq(5)
        expect(router_x_result[:failed_count]).to eq(2)
        expect(router_x_result[:success_count]).to eq(3)
        expect(router_x_result[:failure_rate]).to eq(40.0)
        expect(router_x_result[:segment]).to eq("residential")

        expect(router_y_result[:total_count]).to eq(2)
        expect(router_y_result[:failed_count]).to eq(1)
        expect(router_y_result[:success_count]).to eq(1)
        expect(router_y_result[:failure_rate]).to eq(50.0)
        expect(router_y_result[:segment]).to eq("business")
      end

      it "ignores non-terminal task states" do
        device = create(:device, customer: customer, model: "RouterX100")
        order = create(:service_order, customer: customer, device: device, segment: "residential")

        create(:provisioning_task, service_order: order, state: :pending)
        create(:provisioning_task, service_order: order, state: :running, kind: "allocate_network")
        create(:provisioning_task, service_order: order, state: :cancelled, kind: "generate_config")
        create(:provisioning_task, service_order: order, state: :failed, kind: "push_config")

        results = described_class.new(hours: 24).results

        expect(results.size).to eq(1)
        expect(results.first[:total_count]).to eq(1)
        expect(results.first[:failed_count]).to eq(1)
        expect(results.first[:success_count]).to eq(0)
      end

      it "filters by time window" do
        device = create(:device, customer: customer, model: "RouterX100")
        order = create(:service_order, customer: customer, device: device, segment: "residential")

        # Recent task
        create(:provisioning_task, service_order: order, state: :failed)

        # Old task (outside 24h window)
        old_task = create(:provisioning_task, service_order: order, state: :failed, kind: "push_config")
        old_task.update_column(:updated_at, 2.days.ago)

        results = described_class.new(hours: 24).results

        expect(results.size).to eq(1)
        expect(results.first[:total_count]).to eq(1)
      end
    end

    context "with no data" do
      it "returns empty results" do
        results = described_class.new(hours: 24).results
        expect(results).to be_empty
      end
    end
  end

  describe "#summary" do
    it "calculates overall statistics" do
      customer = create(:customer)
      device = create(:device, customer: customer, model: "RouterX100")
      order = create(:service_order, customer: customer, device: device, segment: "residential")

      create(:provisioning_task, service_order: order, state: :failed)
      create(:provisioning_task, service_order: order, state: :succeeded, kind: "push_config")
      create(:provisioning_task, service_order: order, state: :succeeded, kind: "validate_order")

      summary = described_class.new(hours: 24).summary

      expect(summary[:total_groups]).to eq(1)
      expect(summary[:total_tasks]).to eq(3)
      expect(summary[:total_failures]).to eq(1)
      expect(summary[:overall_failure_rate]).to eq(33.3)
    end
  end
end
