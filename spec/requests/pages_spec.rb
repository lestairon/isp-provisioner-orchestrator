# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pages", type: :request do
  describe "GET /" do
    it "returns http success" do
      get root_path
      expect(response).to have_http_status(:success)
    end

    it "displays the home page title" do
      get root_path
      expect(response.body).to include("ISP Provisioner")
    end

    it "includes links to all sections" do
      get root_path
      expect(response.body).to include("View Customers")
      expect(response.body).to include("View Devices")
      expect(response.body).to include("View Service Orders")
    end
  end
end
