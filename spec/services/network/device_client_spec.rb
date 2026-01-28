# frozen_string_literal: true

require "rails_helper"

RSpec.describe Network::DeviceClient do
  let(:device) { create(:device, simulate_unreachable: false) }
  let(:config_text) { "configure terminal\ninterface vlan 100\nend" }

  describe ".push_config" do
    context "when device is reachable" do
      it "returns success result" do
        result = described_class.push_config(device: device, config_text: config_text)

        expect(result[:success]).to be true
        expect(result[:device_id]).to eq(device.id)
        expect(result[:device_serial]).to eq(device.serial)
        expect(result[:config_hash]).to be_present
        expect(result[:pushed_at]).to be_present
      end
    end

    context "when device is unreachable" do
      let(:device) { create(:device, simulate_unreachable: true) }

      it "raises DeviceUnreachableError" do
        expect {
          described_class.push_config(device: device, config_text: config_text)
        }.to raise_error(Network::DeviceClient::DeviceUnreachableError, /unreachable/)
      end
    end
  end

  describe ".verify_connectivity" do
    context "when device is reachable" do
      it "returns success result" do
        result = described_class.verify_connectivity(device: device)

        expect(result[:success]).to be true
        expect(result[:device_id]).to eq(device.id)
        expect(result[:ping_ms]).to be_between(5, 50)
        expect(result[:verified_at]).to be_present
      end
    end

    context "when device is unreachable" do
      let(:device) { create(:device, simulate_unreachable: true) }

      it "raises DeviceUnreachableError" do
        expect {
          described_class.verify_connectivity(device: device)
        }.to raise_error(Network::DeviceClient::DeviceUnreachableError, /unreachable/)
      end
    end
  end
end
