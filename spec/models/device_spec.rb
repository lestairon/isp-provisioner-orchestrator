# frozen_string_literal: true

require "rails_helper"

RSpec.describe Device, type: :model do
  describe "validations" do
    it "is valid with valid attributes" do
      device = build(:device)
      expect(device).to be_valid
    end

    it "is invalid without a serial" do
      device = build(:device, serial: nil)
      expect(device).not_to be_valid
      expect(device.errors[:serial]).to include("can't be blank")
    end

    it "is invalid without a model" do
      device = build(:device, model: nil)
      expect(device).not_to be_valid
      expect(device.errors[:model]).to include("can't be blank")
    end

    it "is valid without a customer" do
      device = build(:device, customer: nil)
      expect(device).to be_valid
    end

    it "is valid without a mac" do
      device = build(:device, mac: nil)
      expect(device).to be_valid
    end

    it "is invalid with a malformed mac" do
      device = build(:device, mac: "invalid-mac")
      expect(device).not_to be_valid
      expect(device.errors[:mac]).to include("must be MAC format (AA:BB:CC:DD:EE:FF)")
    end

    describe "serial uniqueness" do
      it "is invalid with a duplicate serial" do
        create(:device, serial: "ABC123")
        device = build(:device, serial: "ABC123")
        expect(device).not_to be_valid
        expect(device.errors[:serial]).to include("has already been taken")
      end
    end
  end

  describe "enums" do
    it "defines status enum" do
      expect(Device.statuses).to eq({
        "inventory" => 0,
        "assigned" => 1,
        "active" => 2,
        "retired" => 3
      })
    end
  end

  describe "associations" do
    it "belongs to customer optionally" do
      association = described_class.reflect_on_association(:customer)
      expect(association.macro).to eq(:belongs_to)
      expect(association.options[:optional]).to be true
    end

    it "has many service_orders" do
      association = described_class.reflect_on_association(:service_orders)
      expect(association.macro).to eq(:has_many)
    end
  end

  describe "paper_trail" do
    it "tracks changes" do
      device = create(:device)
      expect(device).to respond_to(:versions)
    end
  end
end
