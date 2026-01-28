# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::Errors do
  describe Provisioning::Errors::BaseError do
    it "stores original error and metadata" do
      original = StandardError.new("original message")
      error = described_class.new("test error", original_error: original, custom_key: "value")

      expect(error.message).to eq("test error")
      expect(error.original_error).to eq(original)
      expect(error.metadata[:custom_key]).to eq("value")
    end

    describe "#to_normalized_string" do
      it "returns class name and message" do
        error = described_class.new("Something went wrong")
        expect(error.to_normalized_string).to eq("BaseError: Something went wrong")
      end
    end

    describe "#to_event_metadata" do
      it "returns complete error metadata" do
        original = ArgumentError.new("bad arg")
        error = described_class.new("wrapped error", original_error: original, extra: "data")

        metadata = error.to_event_metadata

        expect(metadata[:error_class]).to eq("Provisioning::Errors::BaseError")
        expect(metadata[:error_type]).to eq("base_error")
        expect(metadata[:error_message]).to eq("wrapped error")
        expect(metadata[:original_error_class]).to eq("ArgumentError")
        expect(metadata[:original_error_message]).to eq("bad arg")
        expect(metadata[:extra]).to eq("data")
      end
    end
  end

  describe Provisioning::Errors::ValidationError do
    it "includes field in metadata" do
      error = described_class.new("Field is blank", field: :customer_name)

      expect(error.field).to eq(:customer_name)
      expect(error.metadata[:field]).to eq(:customer_name)
    end

    it "has default message with field" do
      error = described_class.new(field: :customer_name)
      expect(error.message).to eq("Validation failed for customer_name")
    end

    it "has default message without field" do
      error = described_class.new
      expect(error.message).to eq("Validation failed")
    end

    describe "#to_normalized_string" do
      it "returns ValidationError prefix" do
        error = described_class.new("Customer is missing", field: :customer)
        expect(error.to_normalized_string).to eq("ValidationError: Customer is missing")
      end
    end
  end

  describe Provisioning::Errors::DeviceUnreachable do
    it "includes device details in metadata" do
      error = described_class.new("Connection timeout",
                                   device_serial: "ABC123",
                                   device_ip: "192.168.1.1")

      expect(error.device_serial).to eq("ABC123")
      expect(error.device_ip).to eq("192.168.1.1")
      expect(error.metadata[:device_serial]).to eq("ABC123")
      expect(error.metadata[:device_ip]).to eq("192.168.1.1")
    end

    it "has default message with device serial" do
      error = described_class.new(device_serial: "XYZ789")
      expect(error.message).to eq("Device XYZ789 is unreachable")
    end

    it "has default message without device serial" do
      error = described_class.new
      expect(error.message).to eq("Device is unreachable")
    end
  end

  describe Provisioning::Errors::AllocationError do
    it "includes resource type in metadata" do
      error = described_class.new("No VLANs available", resource_type: :vlan)

      expect(error.resource_type).to eq(:vlan)
      expect(error.metadata[:resource_type]).to eq(:vlan)
    end

    it "has default message with resource type" do
      error = described_class.new(resource_type: :ip_address)
      expect(error.message).to eq("Failed to allocate ip_address")
    end
  end

  describe Provisioning::Errors::ConfigurationError do
    it "has default message" do
      error = described_class.new
      expect(error.message).to eq("Configuration generation failed")
    end
  end

  describe Provisioning::Errors::PushError do
    it "has default message" do
      error = described_class.new
      expect(error.message).to eq("Failed to push configuration to device")
    end
  end

  describe Provisioning::Errors::ConnectivityError do
    it "has default message" do
      error = described_class.new
      expect(error.message).to eq("Connectivity verification failed")
    end
  end
end
