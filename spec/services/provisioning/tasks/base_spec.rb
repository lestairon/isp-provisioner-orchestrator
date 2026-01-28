# frozen_string_literal: true

require "rails_helper"

RSpec.describe Provisioning::Tasks::Base do
  let(:task) { create(:provisioning_task, kind: "validate_order") }

  describe ".for" do
    it "returns ValidateOrder for validate_order kind" do
      strategy = described_class.for(task)
      expect(strategy).to be_a(Provisioning::Tasks::ValidateOrder)
    end

    it "returns AllocateNetwork for allocate_network kind" do
      task = create(:provisioning_task, kind: "allocate_network")
      strategy = described_class.for(task)
      expect(strategy).to be_a(Provisioning::Tasks::AllocateNetwork)
    end

    it "returns GenerateConfig for generate_config kind" do
      task = create(:provisioning_task, kind: "generate_config")
      strategy = described_class.for(task)
      expect(strategy).to be_a(Provisioning::Tasks::GenerateConfig)
    end

    it "returns PushConfig for push_config kind" do
      task = create(:provisioning_task, kind: "push_config")
      strategy = described_class.for(task)
      expect(strategy).to be_a(Provisioning::Tasks::PushConfig)
    end

    it "returns VerifyConnectivity for verify_connectivity kind" do
      task = create(:provisioning_task, kind: "verify_connectivity")
      strategy = described_class.for(task)
      expect(strategy).to be_a(Provisioning::Tasks::VerifyConnectivity)
    end

    it "raises ArgumentError for unknown kind" do
      task = build(:provisioning_task)
      allow(task).to receive(:kind).and_return("unknown_task")

      expect { described_class.for(task) }.to raise_error(ArgumentError, /Unknown task kind/)
    end
  end

  describe "#execute" do
    it "raises NotImplementedError in base class" do
      strategy = described_class.new(task)
      expect { strategy.execute }.to raise_error(NotImplementedError)
    end
  end
end
