# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ops Dashboard" do
  describe "GET /ops" do
    context "without authentication required (development without OPS_AUTH)" do
      before do
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("development"))
        allow(ENV).to receive(:[]).and_call_original
        allow(ENV).to receive(:[]).with("OPS_AUTH").and_return(nil)
        allow(ENV).to receive(:fetch).and_call_original
      end

      it "renders the dashboard successfully" do
        get ops_dashboard_path

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Operations Dashboard")
        expect(response.body).to include("Stuck Orders")
        expect(response.body).to include("Failure Rate by Device Model")
        expect(response.body).to include("Provisioning Duration Metrics")
        expect(response.body).to include("Top Error Messages")
      end

      it "displays stats overview" do
        customer = create(:customer)
        device = create(:device, customer: customer)
        create(:service_order, customer: customer, device: device)
          .tap { |order| order.update!(state: :queued) }
          .tap { |order| order.update!(state: :provisioning) }
          .tap { |order| order.update!(state: :active) }
        create(:service_order, customer: customer, device: device)
          .tap { |order| order.update!(state: :queued) }
          .tap { |order| order.update!(state: :provisioning) }
        create(:service_order, customer: customer, device: device)
          .tap { |order| order.update!(state: :queued) }
          .tap { |order| order.update!(state: :provisioning) }
          .tap { |order| order.update!(state: :failed) }

        get ops_dashboard_path

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Total Orders")
      end

      it "accepts custom threshold parameters" do
        get ops_dashboard_path, params: {
          stuck_threshold: 5,
          failure_hours: 12,
          error_days: 3
        }

        expect(response).to have_http_status(:success)
        expect(response.body).to include("5 minutes")
        expect(response.body).to include("12 hours")
        expect(response.body).to include("3 days")
      end
    end

    context "with OPS_AUTH environment variable set" do
      before do
        allow(ENV).to receive(:[]).and_call_original
        allow(ENV).to receive(:[]).with("OPS_AUTH").and_return("admin:secret123")
        allow(ENV).to receive(:fetch).and_call_original
      end

      it "requires authentication" do
        get ops_dashboard_path

        expect(response).to have_http_status(:unauthorized)
      end

      it "allows access with valid credentials" do
        get ops_dashboard_path, headers: {
          "HTTP_AUTHORIZATION" => ActionController::HttpAuthentication::Basic.encode_credentials("admin", "secret123")
        }

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Operations Dashboard")
      end

      it "denies access with invalid credentials" do
        get ops_dashboard_path, headers: {
          "HTTP_AUTHORIZATION" => ActionController::HttpAuthentication::Basic.encode_credentials("admin", "wrongpassword")
        }

        expect(response).to have_http_status(:unauthorized)
      end

      it "denies access with invalid username" do
        get ops_dashboard_path, headers: {
          "HTTP_AUTHORIZATION" => ActionController::HttpAuthentication::Basic.encode_credentials("wronguser", "secret123")
        }

        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "in production environment" do
      before do
        allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("production"))
        allow(ENV).to receive(:[]).and_call_original
        allow(ENV).to receive(:[]).with("OPS_AUTH").and_return("prodadmin:prodsecret")
        allow(ENV).to receive(:fetch).and_call_original
      end

      it "requires authentication" do
        get ops_dashboard_path

        expect(response).to have_http_status(:unauthorized)
      end

      it "allows access with valid production credentials" do
        get ops_dashboard_path, headers: {
          "HTTP_AUTHORIZATION" => ActionController::HttpAuthentication::Basic.encode_credentials("prodadmin", "prodsecret")
        }

        expect(response).to have_http_status(:success)
      end
    end
  end

  describe "database indexes" do
    # Performance-minded assertion: verify key indexes exist
    it "has required indexes for ops dashboard queries" do
      # Check that the indexes we need for performance exist
      connection = ActiveRecord::Base.connection

      # Index for stuck orders query - filtering by updated_at
      provisioning_tasks_indexes = connection.indexes(:provisioning_tasks).map(&:name)
      expect(provisioning_tasks_indexes).to include("index_provisioning_tasks_on_updated_at")
      expect(provisioning_tasks_indexes).to include("index_provisioning_tasks_on_service_order_id_and_state")

      # Index for failure rate query - grouping by device model
      devices_indexes = connection.indexes(:devices).map(&:name)
      expect(devices_indexes).to include("index_devices_on_model")

      # Index for service order state filtering
      service_orders_indexes = connection.indexes(:service_orders).map(&:name)
      expect(service_orders_indexes).to include("index_service_orders_on_state")

      # Index for provisioning events time-based queries
      provisioning_events_indexes = connection.indexes(:provisioning_events).map(&:name)
      expect(provisioning_events_indexes).to include("index_provisioning_events_on_created_at")
    end
  end
end
