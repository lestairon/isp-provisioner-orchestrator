# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Devices", type: :request do
  describe "GET /devices" do
    it "returns http success" do
      get devices_path
      expect(response).to have_http_status(:success)
    end

    it "displays devices" do
      device = create(:device, serial: "TEST123456")
      get devices_path
      expect(response.body).to include("TEST123456")
    end
  end

  describe "GET /devices/:id" do
    let(:device) { create(:device) }

    it "returns http success" do
      get device_path(device)
      expect(response).to have_http_status(:success)
    end

    it "displays device details" do
      get device_path(device)
      expect(response.body).to include(device.serial)
    end
  end

  describe "GET /devices/new" do
    it "returns http success" do
      get new_device_path
      expect(response).to have_http_status(:success)
    end
  end

  describe "GET /devices/:id/edit" do
    let(:device) { create(:device) }

    it "returns http success" do
      get edit_device_path(device)
      expect(response).to have_http_status(:success)
    end
  end

  describe "POST /devices" do
    it "creates a new device" do
      expect {
        post devices_path, params: { device: { serial: "NEW123456", model: "Router X1" } }
      }.to change(Device, :count).by(1)
    end

    it "redirects to the device page" do
      post devices_path, params: { device: { serial: "NEW123456", model: "Router X1" } }
      expect(response).to redirect_to(Device.last)
    end

    context "with customer assignment" do
      let(:customer) { create(:customer) }

      it "creates a device assigned to a customer" do
        post devices_path, params: { device: { serial: "NEW123456", model: "Router X1", customer_id: customer.id } }
        expect(Device.last.customer).to eq(customer)
      end
    end
  end

  describe "PATCH /devices/:id" do
    let(:device) { create(:device) }

    it "updates the device" do
      patch device_path(device), params: { device: { model: "Updated Model" } }
      expect(device.reload.model).to eq("Updated Model")
    end
  end

  describe "DELETE /devices/:id" do
    let!(:device) { create(:device) }

    it "deletes the device" do
      expect {
        delete device_path(device)
      }.to change(Device, :count).by(-1)
    end
  end
end
