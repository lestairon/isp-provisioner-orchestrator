# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::Tasks::PushConfig do
  let(:device) { create(:device) }
  let(:service_order) do
    create(:service_order,
      device: device,
      config_text: "configure terminal\nend"
    )
  end
  let(:task) { create(:provisioning_task, service_order: service_order, kind: "push_config") }

  subject(:strategy) { described_class.new(task) }

  describe "#execute" do
    context "with config generated and device reachable" do
      it "pushes config successfully" do
        result = strategy.execute

        expect(result[:pushed]).to be true
        expect(result[:config_hash]).to be_present
        expect(result[:pushed_at]).to be_present
      end
    end

    context "without config generated" do
      before { service_order.update!(config_text: nil) }

      it "raises ValidationError with field metadata" do
        expect { strategy.execute }.to raise_error(Provisioning::Errors::ValidationError) do |error|
          expect(error.message).to eq("Config not generated")
          expect(error.field).to eq(:config_text)
        end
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
