# frozen_string_literal: true

require "rails_helper"

RSpec.describe "ServiceOrders", type: :request do
  let(:customer) { create(:customer) }
  let(:device) { create(:device) }

  describe "GET /service_orders" do
    it "returns http success" do
      get service_orders_path
      expect(response).to have_http_status(:success)
    end

    it "displays service orders" do
      service_order = create(:service_order, plan: "pro_300mbps")
      get service_orders_path
      expect(response.body).to include("pro_300mbps")
    end
  end

  describe "GET /service_orders/:id" do
    let(:service_order) { create(:service_order) }

    it "returns http success" do
      get service_order_path(service_order)
      expect(response).to have_http_status(:success)
    end

    it "displays service order details" do
      get service_order_path(service_order)
      expect(response.body).to include(service_order.plan)
      expect(response.body).to include(service_order.segment)
      expect(response.body).to include(service_order.idempotency_key)
    end

    it "displays the audit section" do
      get service_order_path(service_order)
      expect(response.body).to include("Audit (PaperTrail versions)")
    end

    it "displays PaperTrail versions" do
      service_order.update!(plan: "pro_300mbps")
      get service_order_path(service_order)
      # There should be at least a create version
      expect(response.body).to include("Create")
    end

    describe "turbo stream subscription" do
      it "includes turbo-cable-stream-source for provisioning updates" do
        get service_order_path(service_order)

        # The turbo_stream_from helper renders a turbo-cable-stream-source element
        # The stream name is signed, so we just verify the element exists
        expect(response.body).to include("turbo-cable-stream-source")
        expect(response.body).to include('channel="Turbo::StreamsChannel"')
      end

      it "includes turbo frames for status, tasks, and events sections" do
        get service_order_path(service_order)

        # dom_id with prefix generates "prefix_model_id" format
        expect(response.body).to include("id=\"status_service_order_#{service_order.id}\"")
        expect(response.body).to include("id=\"tasks_service_order_#{service_order.id}\"")
        expect(response.body).to include("id=\"events_service_order_#{service_order.id}\"")
      end
    end
  end

  describe "GET /service_orders/new" do
    it "returns http success" do
      get new_service_order_path
      expect(response).to have_http_status(:success)
    end
  end

  describe "GET /service_orders/:id/edit" do
    let(:service_order) { create(:service_order) }

    it "returns http success" do
      get edit_service_order_path(service_order)
      expect(response).to have_http_status(:success)
    end
  end

  describe "POST /service_orders" do
    it "creates a new service order" do
      expect {
        post service_orders_path, params: {
          service_order: {
            customer_id: customer.id,
            device_id: device.id,
            plan: "basic_100mbps",
            segment: "residential"
          }
        }
      }.to change(ServiceOrder, :count).by(1)
    end

    it "redirects to the service order page" do
      post service_orders_path, params: {
        service_order: {
          customer_id: customer.id,
          device_id: device.id,
          plan: "basic_100mbps",
          segment: "residential"
        }
      }
      expect(response).to redirect_to(ServiceOrder.last)
    end

    it "ignores state parameter on create" do
      post service_orders_path, params: {
        service_order: {
          customer_id: customer.id,
          device_id: device.id,
          plan: "basic_100mbps",
          segment: "residential",
          state: "active"
        }
      }

      expect(ServiceOrder.last.state).to eq("draft")
    end
  end

  describe "PATCH /service_orders/:id" do
    let(:service_order) { create(:service_order) }

    it "updates the service order" do
      patch service_order_path(service_order), params: { service_order: { plan: "enterprise_1000mbps" } }
      expect(service_order.reload.plan).to eq("enterprise_1000mbps")
    end

    it "creates a PaperTrail version on update" do
      expect {
        patch service_order_path(service_order), params: { service_order: { plan: "enterprise_1000mbps" } }
      }.to change { service_order.versions.count }.by(1)
    end

    it "ignores state parameter on update" do
      patch service_order_path(service_order), params: { service_order: { state: "active" } }

      expect(service_order.reload.state).to eq("draft")
    end
  end

  describe "POST /service_orders/:id/retry_provisioning" do
    it "re-queues a failed order" do
      service_order = create(:service_order)
      service_order.update!(state: :queued)
      service_order.update!(state: :provisioning)
      service_order.update!(state: :failed)

      create(:provisioning_task,
        service_order: service_order,
        kind: "push_config",
        state: :failed,
        last_error: "Device unreachable"
      )

      post retry_provisioning_service_order_path(service_order)

      expect(response).to redirect_to(service_order_path(service_order))
      expect(service_order.reload.state).to eq("queued")
    end
  end

  describe "POST /service_orders/:id/cancel_provisioning" do
    it "cancels a queued order" do
      service_order = create(:service_order)
      service_order.update!(state: :queued)

      post cancel_provisioning_service_order_path(service_order)

      expect(response).to redirect_to(service_order_path(service_order))
      expect(service_order.reload.state).to eq("cancelled")
    end
  end

  describe "DELETE /service_orders/:id" do
    let!(:service_order) { create(:service_order) }

    it "deletes the service order" do
      expect {
        delete service_order_path(service_order)
      }.to change(ServiceOrder, :count).by(-1)
    end
  end
end
