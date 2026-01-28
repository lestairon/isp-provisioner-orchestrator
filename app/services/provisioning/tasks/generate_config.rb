# frozen_string_literal: true

module Provisioning
  module Tasks
    class GenerateConfig < Base
      def execute
        validate_prerequisites!
        config_text = build_config_text
        service_order.update!(config_text: config_text)

        {
          generated: true,
          config_size: config_text.bytesize,
          generated_at: Time.current.iso8601
        }
      rescue ActiveRecord::RecordInvalid => e
        raise Provisioning::Errors::ConfigurationError.new(
          "Failed to save configuration: #{e.message}",
          original_error: e
        )
      end

      private

      def validate_prerequisites!
        raise Provisioning::Errors::ValidationError.new(
          "Network not allocated (missing VLAN)",
          field: :vlan_id
        ) if service_order.vlan_id.nil?

        raise Provisioning::Errors::ValidationError.new(
          "Network not allocated (missing PPPoE username)",
          field: :pppoe_username
        ) if service_order.pppoe_username.nil?
      end

      def build_config_text
        <<~CONFIG
          ! Configuration for #{device.model} (#{device.serial})
          ! Generated: #{Time.current.iso8601}
          ! Order: #{service_order.id}
          ! Customer: #{customer.name}
          !
          configure terminal
          !
          interface GigabitEthernet0/1
           description Customer: #{customer.name}
           switchport access vlan #{service_order.vlan_id}
           spanning-tree portfast
          !
          pppoe-client
           username #{service_order.pppoe_username}
           password #{service_order.pppoe_password}
           service-name ISP-#{service_order.segment.upcase}
          !
          qos policy-map #{service_order.plan}
           class-default
            bandwidth #{service_order.network_profile["bandwidth_mbps"]} mbps
          !
          end
          write memory
        CONFIG
      end
    end
  end
end
