# frozen_string_literal: true

require "rails_helper"

RSpec.describe Customer, type: :model do
  describe "validations" do
    it "is valid with valid attributes" do
      customer = build(:customer)
      expect(customer).to be_valid
    end

    it "is invalid without a name" do
      customer = build(:customer, name: nil)
      expect(customer).not_to be_valid
      expect(customer.errors[:name]).to include("can't be blank")
    end

    it "is valid without an email" do
      customer = build(:customer, email: nil)
      expect(customer).to be_valid
    end

    it "is valid without a phone" do
      customer = build(:customer, phone: nil)
      expect(customer).to be_valid
    end
  end

  describe "associations" do
    it "has many devices" do
      association = described_class.reflect_on_association(:devices)
      expect(association.macro).to eq(:has_many)
    end

    it "has many service_orders" do
      association = described_class.reflect_on_association(:service_orders)
      expect(association.macro).to eq(:has_many)
    end
  end

  describe "paper_trail" do
    it "tracks changes" do
      customer = create(:customer)
      expect(customer).to respond_to(:versions)
    end
  end
end
