# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::Tasks::GenerateConfig do
  let(:customer) { create(:customer, name: "Test Customer") }
  let(:device) { create(:device, model: "Router X100", serial: "ABC123") }
  let(:service_order) do
    create(:service_order,
      customer: customer,
      device: device,
      plan: "basic_100mbps",
      segment: "residential",
      vlan_id: 150,
      pppoe_username: "pppoe_1_1",
      pppoe_password: "secretpass123",
      network_profile: { "bandwidth_mbps" => 100 }
    )
  end
  let(:task) { create(:provisioning_task, service_order: service_order, kind: "generate_config") }

  subject(:strategy) { described_class.new(task) }

  describe "#execute" do
    context "with network allocation completed" do
      it "generates config text" do
        strategy.execute

        service_order.reload
        expect(service_order.config_text).to be_present
      end

      it "includes VLAN configuration" do
        strategy.execute

        expect(service_order.reload.config_text).to include("vlan 150")
      end

      it "includes PPPoE configuration" do
        strategy.execute

        config = service_order.reload.config_text
        expect(config).to include("pppoe_1_1")
        expect(config).to include("secretpass123")
      end

      it "includes customer information" do
        strategy.execute

        expect(service_order.reload.config_text).to include("Test Customer")
      end

      it "includes device information" do
        strategy.execute

        config = service_order.reload.config_text
        expect(config).to include("Router X100")
        expect(config).to include("ABC123")
      end

      it "returns generation result" do
        result = strategy.execute

        expect(result[:generated]).to be true
        expect(result[:config_size]).to be > 0
        expect(result[:generated_at]).to be_present
      end
    end

    context "without VLAN allocation" do
      before { service_order.update!(vlan_id: nil) }

      it "raises ValidationError with field metadata" do
        expect { strategy.execute }.to raise_error(Provisioning::Errors::ValidationError) do |error|
          expect(error.message).to include("missing VLAN")
          expect(error.field).to eq(:vlan_id)
        end
      end
    end

    context "without PPPoE username" do
      before { service_order.update!(pppoe_username: nil) }

      it "raises ValidationError with field metadata" do
        expect { strategy.execute }.to raise_error(Provisioning::Errors::ValidationError) do |error|
          expect(error.message).to include("missing PPPoE username")
          expect(error.field).to eq(:pppoe_username)
        end
      end
    end
  end
end
