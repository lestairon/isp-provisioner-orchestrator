# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Customers", type: :request do
  describe "GET /customers" do
    it "returns http success" do
      get customers_path
      expect(response).to have_http_status(:success)
    end

    it "displays customers" do
      customer = create(:customer, name: "Test Customer")
      get customers_path
      expect(response.body).to include("Test Customer")
    end
  end

  describe "GET /customers/:id" do
    let(:customer) { create(:customer) }

    it "returns http success" do
      get customer_path(customer)
      expect(response).to have_http_status(:success)
    end

    it "displays customer details" do
      get customer_path(customer)
      expect(response.body).to include(customer.name)
    end
  end

  describe "GET /customers/new" do
    it "returns http success" do
      get new_customer_path
      expect(response).to have_http_status(:success)
    end
  end

  describe "GET /customers/:id/edit" do
    let(:customer) { create(:customer) }

    it "returns http success" do
      get edit_customer_path(customer)
      expect(response).to have_http_status(:success)
    end
  end

  describe "POST /customers" do
    it "creates a new customer" do
      expect {
        post customers_path, params: { customer: { name: "New Customer", email: "test@example.com" } }
      }.to change(Customer, :count).by(1)
    end

    it "redirects to the customer page" do
      post customers_path, params: { customer: { name: "New Customer" } }
      expect(response).to redirect_to(Customer.last)
    end
  end

  describe "PATCH /customers/:id" do
    let(:customer) { create(:customer) }

    it "updates the customer" do
      patch customer_path(customer), params: { customer: { name: "Updated Name" } }
      expect(customer.reload.name).to eq("Updated Name")
    end
  end

  describe "DELETE /customers/:id" do
    let!(:customer) { create(:customer) }

    it "deletes the customer" do
      expect {
        delete customer_path(customer)
      }.to change(Customer, :count).by(-1)
    end
  end
end
