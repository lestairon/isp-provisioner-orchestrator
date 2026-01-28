# frozen_string_literal: true

require "rails_helper"

RSpec.describe ServiceOrder, type: :model do
  describe "validations" do
    it "is valid with valid attributes" do
      service_order = build(:service_order)
      expect(service_order).to be_valid
    end

    it "is invalid without a plan" do
      service_order = build(:service_order, plan: nil)
      expect(service_order).not_to be_valid
      expect(service_order.errors[:plan]).to include("can't be blank")
    end

    it "is invalid with an unsupported plan" do
      service_order = build(:service_order, plan: "invalid_plan")
      expect(service_order).not_to be_valid
      expect(service_order.errors[:plan]).to include("is not included in the list")
    end

    it "is invalid without a segment" do
      service_order = build(:service_order, segment: nil)
      expect(service_order).not_to be_valid
      expect(service_order.errors[:segment]).to include("can't be blank")
    end

    it "is invalid with an unsupported segment" do
      service_order = build(:service_order, segment: "unknown")
      expect(service_order).not_to be_valid
      expect(service_order.errors[:segment]).to include("is not included in the list")
    end

    it "is invalid without a customer" do
      service_order = build(:service_order, customer: nil)
      expect(service_order).not_to be_valid
      expect(service_order.errors[:customer]).to include("must exist")
    end

    it "is invalid without a device" do
      service_order = build(:service_order, device: nil)
      expect(service_order).not_to be_valid
      expect(service_order.errors[:device]).to include("must exist")
    end

    describe "idempotency_key" do
      it "generates idempotency_key on create if not provided" do
        service_order = build(:service_order, idempotency_key: nil)
        service_order.valid?
        expect(service_order.idempotency_key).to be_present
      end

      it "is invalid with a duplicate idempotency_key" do
        existing_order = create(:service_order)
        service_order = build(:service_order, idempotency_key: existing_order.idempotency_key)
        expect(service_order).not_to be_valid
        expect(service_order.errors[:idempotency_key]).to include("has already been taken")
      end
    end

    it "requires initial state to be draft" do
      service_order = build(:service_order, state: :queued)
      expect(service_order).not_to be_valid
      expect(service_order.errors[:state]).to include("must start as draft")
    end
  end

  describe "state transitions" do
    it "allows a valid transition from draft to queued" do
      service_order = create(:service_order)
      expect(service_order.update(state: :queued)).to be true
      expect(service_order.state).to eq("queued")
    end

    it "blocks invalid transitions from draft to active" do
      service_order = create(:service_order)
      expect(service_order.update(state: :active)).to be false
      expect(service_order.errors[:state]).to include("cannot transition from draft to active")
    end
  end

  describe "enums" do
    it "defines state enum" do
      expect(ServiceOrder.states).to eq({
        "draft" => 0,
        "queued" => 1,
        "provisioning" => 2,
        "active" => 3,
        "failed" => 4,
        "cancelled" => 5
      })
    end
  end

  describe "associations" do
    it "belongs to customer" do
      association = described_class.reflect_on_association(:customer)
      expect(association.macro).to eq(:belongs_to)
    end

    it "belongs to device" do
      association = described_class.reflect_on_association(:device)
      expect(association.macro).to eq(:belongs_to)
    end
  end

  describe "paper_trail" do
    it "tracks changes" do
      service_order = create(:service_order)
      expect(service_order).to respond_to(:versions)
    end
  end
end
