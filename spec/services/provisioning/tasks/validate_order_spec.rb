# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::Tasks::ValidateOrder do
  let(:customer) { create(:customer, name: "Test Customer") }
  let(:device) { create(:device, mac: "AA:BB:CC:DD:EE:FF") }
  let(:service_order) do
    create(:service_order,
      customer: customer,
      device: device,
      plan: "basic_100mbps",
      segment: "residential"
    )
  end
  let(:task) { create(:provisioning_task, service_order: service_order, kind: "validate_order") }

  subject(:strategy) { described_class.new(task) }

  describe "#execute" do
    context "with valid order" do
      it "returns success result" do
        result = strategy.execute

        expect(result[:validated]).to be true
        expect(result[:validated_at]).to be_present
      end
    end

    context "with missing customer" do
      before do
        allow(service_order).to receive(:customer).and_return(nil)
      end

      it "raises ValidationError with field metadata" do
        expect { strategy.execute }.to raise_error(Provisioning::Errors::ValidationError) do |error|
          expect(error.message).to eq("Customer is missing")
          expect(error.field).to eq(:customer)
        end
      end
    end

    context "with blank customer name" do
      before { customer.update_column(:name, "") }

      it "raises ValidationError with field metadata" do
        expect { strategy.execute }.to raise_error(Provisioning::Errors::ValidationError) do |error|
          expect(error.message).to eq("Customer name is blank")
          expect(error.field).to eq(:customer_name)
        end
      end
    end

    context "with missing device MAC" do
      before { device.update_column(:mac, nil) }

      it "raises ValidationError with field metadata" do
        expect { strategy.execute }.to raise_error(Provisioning::Errors::ValidationError) do |error|
          expect(error.message).to eq("Device MAC address is blank")
          expect(error.field).to eq(:device_mac)
        end
      end
    end

    context "with blank plan" do
      before { service_order.plan = "" }

      it "raises ValidationError with field metadata" do
        expect { strategy.execute }.to raise_error(Provisioning::Errors::ValidationError) do |error|
          expect(error.message).to eq("Plan is blank")
          expect(error.field).to eq(:plan)
        end
      end
    end
  end
end
