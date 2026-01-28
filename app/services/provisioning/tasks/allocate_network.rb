# frozen_string_literal: true

module Provisioning
  module Tasks
    class AllocateNetwork < Base
      VLAN_RANGES = {
        "residential" => 100..199,
        "business" => 200..299,
        "enterprise" => 300..399
      }.freeze

      def execute
        allocate_vlan!
        allocate_pppoe_credentials!
        build_network_profile!

        {
          allocated: true,
          vlan_id: service_order.vlan_id,
          pppoe_username: service_order.pppoe_username,
          allocated_at: Time.current.iso8601
        }
      rescue ActiveRecord::RecordInvalid => e
        raise Provisioning::Errors::AllocationError.new(
          "Failed to save network allocation: #{e.message}",
          resource_type: :network_profile,
          original_error: e
        )
      end

      private

      def allocate_vlan!
        range = VLAN_RANGES[service_order.segment] || VLAN_RANGES["residential"]
        vlan_id = rand(range)

        service_order.update!(vlan_id: vlan_id)
      rescue ActiveRecord::RecordInvalid => e
        raise Provisioning::Errors::AllocationError.new(
          "Failed to allocate VLAN: #{e.message}",
          resource_type: :vlan,
          original_error: e
        )
      end

      def allocate_pppoe_credentials!
        username = "pppoe_#{customer.id}_#{service_order.id}"
        password = SecureRandom.alphanumeric(16)

        service_order.update!(
          pppoe_username: username,
          pppoe_password: password
        )
      rescue ActiveRecord::RecordInvalid => e
        raise Provisioning::Errors::AllocationError.new(
          "Failed to allocate PPPoE credentials: #{e.message}",
          resource_type: :pppoe_credentials,
          original_error: e
        )
      end

      def build_network_profile!
        profile = {
          vlan_id: service_order.vlan_id,
          pppoe_username: service_order.pppoe_username,
          segment: service_order.segment,
          plan: service_order.plan,
          bandwidth_mbps: extract_bandwidth,
          allocated_at: Time.current.iso8601
        }

        service_order.update!(network_profile: profile)
      end

      def extract_bandwidth
        match = service_order.plan.match(/(\d+)mbps/i)
        match ? match[1].to_i : 100
      end
    end
  end
end
