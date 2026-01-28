# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::CancelOrder do
  describe ".call" do
    it "cancels a queued order and marks pending tasks as cancelled" do
      order = create(:service_order)
      order.update!(state: :queued)

      task = create(:provisioning_task,
        service_order: order,
        kind: "validate_order",
        state: :pending
      )

      result = described_class.call(service_order: order)

      expect(result.success).to be true
      expect(order.reload.state).to eq("cancelled")
      expect(task.reload.state).to eq("cancelled")
      expect(task.last_error).to eq("Cancelled by operator")
    end
  end
end
