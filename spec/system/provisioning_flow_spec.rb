# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Provisioning flow", type: :system do
  it "creates and provisions a service order" do
    customer = create(:customer, name: "Flow Customer")
    device = create(:device, serial: "FLOW-ONT-001", customer: customer)

    visit new_service_order_path

    select customer.name, from: "Customer"
    select device.serial, from: "Device"
    select "Basic 100mbps", from: "Plan"
    select "Residential", from: "Segment"
    click_button "Create Service order"

    expect(page).to have_content("Service Order")
    click_button "Provision"

    expect(page).to have_content("queued for provisioning")
    expect(page).to have_content("Provisioning Tasks")
    expect(page).to have_content("Validate order")
  end
end
