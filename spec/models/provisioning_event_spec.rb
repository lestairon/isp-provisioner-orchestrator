# frozen_string_literal: true

require "rails_helper"

RSpec.describe ProvisioningEvent do
  describe "associations" do
    it { is_expected.to belong_to(:service_order) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:event_type) }
    it { is_expected.to validate_inclusion_of(:event_type).in_array(ProvisioningEvent::EVENT_TYPES) }
    it { is_expected.to validate_presence_of(:message) }
  end

  describe "scopes" do
    describe ".recent_first" do
      it "returns events ordered by created_at descending" do
        service_order = create(:service_order)
        event1 = create(:provisioning_event, service_order: service_order, created_at: 2.minutes.ago)
        event2 = create(:provisioning_event, service_order: service_order, created_at: 1.minute.ago)
        event3 = create(:provisioning_event, service_order: service_order, created_at: Time.current)

        expect(described_class.recent_first).to eq([event3, event2, event1])
      end
    end
  end
end
