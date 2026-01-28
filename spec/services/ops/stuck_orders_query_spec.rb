# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ops::StuckOrdersQuery do
  describe "#results" do
    let!(:customer) { create(:customer) }
    let!(:device) { create(:device, customer: customer) }

    context "when there are stuck orders" do
      it "returns orders in provisioning with stale tasks" do
        # Create a stuck order: provisioning state with a task that hasn't been updated
        stuck_order = create(:service_order,
                             customer: customer,
                             device: device,
                             segment: "residential")
                        .tap { |order| order.update!(state: :queued) }
                        .tap { |order| order.update!(state: :provisioning) }

        stuck_task = create(:provisioning_task,
                            service_order: stuck_order,
                            state: :running,
                            kind: "push_config")

        # Manually set the updated_at to be older than threshold
        stuck_task.update_column(:updated_at, 15.minutes.ago)

        query = described_class.new(threshold_minutes: 10)
        results = query.results

        expect(results.size).to eq(1)
        expect(results.first[:order_id]).to eq(stuck_order.id)
        expect(results.first[:customer_name]).to eq(customer.name)
        expect(results.first[:device_serial]).to eq(device.serial)
        expect(results.first[:segment]).to eq("residential")
        expect(results.first[:current_task_state]).to eq("running")
      end

      it "detects orders with retrying tasks" do
        order = create(:service_order,
                       customer: customer,
                       device: device)
                .tap { |record| record.update!(state: :queued) }
                .tap { |record| record.update!(state: :provisioning) }

        task = create(:provisioning_task,
                      service_order: order,
                      state: :retrying)
        task.update_column(:updated_at, 20.minutes.ago)

        results = described_class.new(threshold_minutes: 10).results

        expect(results.size).to eq(1)
        expect(results.first[:current_task_state]).to eq("retrying")
      end

      it "detects orders with pending tasks" do
        order = create(:service_order,
                       customer: customer,
                       device: device)
                .tap { |record| record.update!(state: :queued) }
                .tap { |record| record.update!(state: :provisioning) }

        task = create(:provisioning_task,
                      service_order: order,
                      state: :pending)
        task.update_column(:updated_at, 15.minutes.ago)

        results = described_class.new(threshold_minutes: 10).results

        expect(results.size).to eq(1)
        expect(results.first[:current_task_state]).to eq("pending")
      end
    end

    context "when there are no stuck orders" do
      it "excludes orders not in provisioning state" do
        # Draft order with old task
        draft_order = create(:service_order,
                             customer: customer,
                             device: device,
                             state: :draft)
        task = create(:provisioning_task,
                      service_order: draft_order,
                      state: :pending)
        task.update_column(:updated_at, 20.minutes.ago)

        results = described_class.new(threshold_minutes: 10).results

        expect(results).to be_empty
      end

      it "excludes orders with recently updated tasks" do
        order = create(:service_order,
                       customer: customer,
                       device: device)
                .tap { |record| record.update!(state: :queued) }
                .tap { |record| record.update!(state: :provisioning) }

        # Task updated within threshold
        create(:provisioning_task,
               service_order: order,
               state: :running)

        results = described_class.new(threshold_minutes: 10).results

        expect(results).to be_empty
      end

      it "excludes orders with only succeeded/failed tasks" do
        order = create(:service_order,
                       customer: customer,
                       device: device)
                .tap { |record| record.update!(state: :queued) }
                .tap { |record| record.update!(state: :provisioning) }

        task = create(:provisioning_task,
                      service_order: order,
                      state: :succeeded)
        task.update_column(:updated_at, 20.minutes.ago)

        results = described_class.new(threshold_minutes: 10).results

        expect(results).to be_empty
      end
    end

    context "with custom threshold" do
      it "respects the threshold_minutes parameter" do
        order = create(:service_order,
                       customer: customer,
                       device: device)
                .tap { |record| record.update!(state: :queued) }
                .tap { |record| record.update!(state: :provisioning) }

        task = create(:provisioning_task,
                      service_order: order,
                      state: :running)
        task.update_column(:updated_at, 5.minutes.ago)

        # With 10 minute threshold, this should not be stuck
        expect(described_class.new(threshold_minutes: 10).results).to be_empty

        # With 3 minute threshold, this should be stuck
        expect(described_class.new(threshold_minutes: 3).results.size).to eq(1)
      end
    end
  end
end
