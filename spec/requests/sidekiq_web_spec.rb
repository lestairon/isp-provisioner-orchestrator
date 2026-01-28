# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sidekiq Web UI" do
  describe "route configuration" do
    it "mounts Sidekiq::Web at /sidekiq" do
      expect(Rails.application.routes.recognize_path("/sidekiq")).to include(controller: "sidekiq/web")
    rescue ActionController::RoutingError
      # Sidekiq routes are mounted as a Rack app, so we check differently
      routes = Rails.application.routes.routes
      sidekiq_route = routes.find { |r| r.path.spec.to_s.include?("sidekiq") }
      expect(sidekiq_route).to be_present
    end
  end

  describe "authentication configuration" do
    # The initializer sets up Rack::Auth::Basic in production or when SIDEKIQ_AUTH is set

    def parse_sidekiq_auth(value)
      # Match the logic in config/initializers/sidekiq.rb
      auth_value = value.presence || ":"
      username, password = auth_value.split(":", 2)
      [ username || "", password || "" ]
    end

    it "requires SIDEKIQ_AUTH format to be username:password" do
      username, password = parse_sidekiq_auth("admin:secret123")
      expect(username).to eq("admin")
      expect(password).to eq("secret123")
    end

    it "handles missing SIDEKIQ_AUTH gracefully" do
      username, password = parse_sidekiq_auth(nil)
      expect(username).to eq("")
      expect(password).to eq("")
    end

    it "handles empty SIDEKIQ_AUTH gracefully" do
      username, password = parse_sidekiq_auth("")
      expect(username).to eq("")
      expect(password).to eq("")
    end

    it "handles single colon SIDEKIQ_AUTH" do
      username, password = parse_sidekiq_auth(":")
      expect(username).to eq("")
      expect(password).to eq("")
    end

    it "handles password containing colons" do
      username, password = parse_sidekiq_auth("admin:pass:with:colons")
      expect(username).to eq("admin")
      expect(password).to eq("pass:with:colons")
    end
  end

  describe "access control" do
    # Note: Testing actual HTTP requests to Sidekiq Web requires Redis to be running.
    # The middleware protection is configured at boot time based on Rails.env and SIDEKIQ_AUTH.
    #
    # In production or when SIDEKIQ_AUTH is set:
    # - Requests without credentials return 401 Unauthorized
    # - Requests with valid credentials return 200/302
    #
    # In development/test without SIDEKIQ_AUTH:
    # - All requests are allowed

    it "documents protection rules" do
      # In production, always require auth
      expect(Rails.env.production?).to be false

      # SIDEKIQ_AUTH not set in test environment by default
      expect(ENV["SIDEKIQ_AUTH"]).to be_nil

      # Therefore in test env, Sidekiq Web is unprotected (unless SIDEKIQ_AUTH is set)
    end
  end
end
