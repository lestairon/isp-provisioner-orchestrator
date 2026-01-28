# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::EnqueueOrder do
  describe ".call" do
    subject(:result) { described_class.call(service_order: service_order) }

    let(:service_order) { create(:service_order, state: :draft) }

    context "when order is in draft state" do
      it "returns a successful result" do
        expect(result.success).to be true
        expect(result.message).to include("queued for provisioning")
      end

      it "transitions the order to queued" do
        expect { result }.to change { service_order.reload.state }.from("draft").to("queued")
      end

      it "creates exactly 5 provisioning tasks" do
        expect { result }.to change { ProvisioningTask.count }.by(5)
      end

      it "creates tasks in the correct order" do
        result
        tasks = service_order.provisioning_tasks.ordered

        expect(tasks.map(&:kind)).to eq(%w[
          validate_order
          allocate_network
          generate_config
          push_config
          verify_connectivity
        ])
      end

      it "creates all tasks in pending state" do
        result
        expect(service_order.provisioning_tasks.all?(&:pending?)).to be true
      end

      it "creates 6 provisioning events (1 order_queued + 5 task_created)" do
        expect { result }.to change { ProvisioningEvent.count }.by(6)
      end

      it "creates an order_queued event" do
        result
        event = service_order.provisioning_events.find_by(event_type: "order_queued")

        expect(event).to be_present
        expect(event.message).to eq("Service order queued for provisioning.")
      end

      it "creates task_created events for each task" do
        result
        task_events = service_order.provisioning_events.where(event_type: "task_created")

        expect(task_events.count).to eq(5)
      end

      it "enqueues the first provisioning job" do
        expect {
          result
        }.to have_enqueued_job(Provisioning::RunTaskJob)
      end
    end

    context "idempotency" do
      it "calling twice does not duplicate tasks" do
        described_class.call(service_order: service_order)

        expect {
          described_class.call(service_order: service_order)
        }.not_to change { ProvisioningTask.count }
      end

      it "calling twice does not duplicate events" do
        described_class.call(service_order: service_order)

        expect {
          described_class.call(service_order: service_order)
        }.not_to change { ProvisioningEvent.count }
      end

      it "returns failure on second call" do
        described_class.call(service_order: service_order)
        second_result = described_class.call(service_order: service_order)

        expect(second_result.success).to be false
        expect(second_result.message).to include("already queued")
      end
    end

    context "when order is already queued" do
      let(:service_order) do
        create(:service_order).tap { |order| order.update!(state: :queued) }
      end

      it "returns a failure result" do
        expect(result.success).to be false
        expect(result.message).to include("already queued")
      end

      it "does not create any tasks" do
        expect { result }.not_to change { ProvisioningTask.count }
      end
    end

    context "when order is provisioning" do
      let(:service_order) do
        create(:service_order).tap { |order| order.update!(state: :queued) }
          .tap { |order| order.update!(state: :provisioning) }
      end

      it "returns a failure result" do
        expect(result.success).to be false
        expect(result.message).to include("already provisioning")
      end
    end

    context "when order is active" do
      let(:service_order) do
        create(:service_order).tap { |order| order.update!(state: :queued) }
          .tap { |order| order.update!(state: :provisioning) }
          .tap { |order| order.update!(state: :active) }
      end

      it "returns a failure result" do
        expect(result.success).to be false
        expect(result.message).to include("already active")
      end
    end

    context "when order is failed" do
      let(:service_order) do
        create(:service_order).tap { |order| order.update!(state: :queued) }
          .tap { |order| order.update!(state: :provisioning) }
          .tap { |order| order.update!(state: :failed) }
      end

      it "returns a failure result" do
        expect(result.success).to be false
        expect(result.message).to include("already failed")
      end
    end
  end
end
