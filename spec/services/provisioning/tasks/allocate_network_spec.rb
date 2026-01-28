# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::Tasks::AllocateNetwork do
  let(:customer) { create(:customer) }
  let(:device) { create(:device) }
  let(:service_order) do
    create(:service_order,
      customer: customer,
      device: device,
      plan: "basic_100mbps",
      segment: "residential"
    )
  end
  let(:task) { create(:provisioning_task, service_order: service_order, kind: "allocate_network") }

  subject(:strategy) { described_class.new(task) }

  describe "#execute" do
    it "allocates a VLAN ID in the correct range" do
      strategy.execute

      service_order.reload
      expect(service_order.vlan_id).to be_between(100, 199)
    end

    it "generates PPPoE username" do
      strategy.execute

      service_order.reload
      expect(service_order.pppoe_username).to eq("pppoe_#{customer.id}_#{service_order.id}")
    end

    it "generates PPPoE password" do
      strategy.execute

      service_order.reload
      expect(service_order.pppoe_password).to be_present
      expect(service_order.pppoe_password.length).to eq(16)
    end

    it "builds network profile" do
      strategy.execute

      service_order.reload
      expect(service_order.network_profile).to include(
        "vlan_id" => service_order.vlan_id,
        "segment" => "residential",
        "plan" => "basic_100mbps",
        "bandwidth_mbps" => 100
      )
    end

    context "with business segment" do
      before { service_order.update!(segment: "business") }

      it "allocates VLAN in business range" do
        strategy.execute

        service_order.reload
        expect(service_order.vlan_id).to be_between(200, 299)
      end
    end

    context "with enterprise segment" do
      before { service_order.update!(segment: "enterprise") }

      it "allocates VLAN in enterprise range" do
        strategy.execute

        service_order.reload
        expect(service_order.vlan_id).to be_between(300, 399)
      end
    end

    it "returns allocation result" do
      result = strategy.execute

      expect(result[:allocated]).to be true
      expect(result[:vlan_id]).to be_present
      expect(result[:pppoe_username]).to be_present
      expect(result[:allocated_at]).to be_present
    end
  end
end
