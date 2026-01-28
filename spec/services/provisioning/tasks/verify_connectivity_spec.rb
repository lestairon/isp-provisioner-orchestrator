# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::Tasks::VerifyConnectivity do
  let(:device) { create(:device) }
  let(:service_order) { create(:service_order, device: device) }
  let(:task) { create(:provisioning_task, service_order: service_order, kind: "verify_connectivity") }

  subject(:strategy) { described_class.new(task) }

  describe "#execute" do
    context "with reachable device" do
      it "verifies connectivity successfully" do
        result = strategy.execute

        expect(result[:verified]).to be true
        expect(result[:ping_ms]).to be_present
        expect(result[:verified_at]).to be_present
      end
    end

    context "with unreachable device" do
      before { device.update!(simulate_unreachable: true) }

      it "raises DeviceUnreachable with device metadata" do
        expect { strategy.execute }.to raise_error(Provisioning::Errors::DeviceUnreachable) do |error|
          expect(error.message).to include("Device unreachable")
          expect(error.device_serial).to eq(device.serial)
        end
      end
    end
  end
end
