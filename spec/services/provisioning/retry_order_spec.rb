# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::RetryOrder do
  describe ".call" do
    it "re-queues a failed order and resets failed tasks" do
      order = create(:service_order)
      order.update!(state: :queued)
      order.update!(state: :provisioning)
      order.update!(state: :failed)

      failed_task = create(:provisioning_task,
        service_order: order,
        kind: "push_config",
        state: :failed,
        attempt_count: 3,
        last_error: "Device unreachable"
      )

      result = described_class.call(service_order: order)

      expect(result.success).to be true
      expect(order.reload.state).to eq("queued")
      expect(failed_task.reload.state).to eq("pending")
      expect(failed_task.attempt_count).to eq(0)
      expect(failed_task.last_error).to be_nil
    end

    it "returns failure when order is not failed" do
      order = create(:service_order)
      order.update!(state: :queued)

      result = described_class.call(service_order: order)

      expect(result.success).to be false
      expect(result.message).to include("Only failed orders")
      expect(order.reload.state).to eq("queued")
    end
  end
end
