# frozen_string_literal: true

module Provisioning
  module Tasks
    class PushConfig < Base
      def execute
        validate_prerequisites!

        result = Network::DeviceClient.push_config(
          device: device,
          config_text: service_order.config_text
        )

        {
          pushed: true,
          config_hash: result[:config_hash],
          pushed_at: result[:pushed_at]
        }
      rescue Network::DeviceClient::DeviceUnreachableError => e
        raise Provisioning::Errors::DeviceUnreachable.new(
          "Device unreachable: #{e.message}",
          device_serial: device.serial,
          original_error: e
        )
      rescue Network::DeviceClient::PushConfigError => e
        raise Provisioning::Errors::PushError.new(
          "Config push failed: #{e.message}",
          original_error: e
        )
      end

      private

      def validate_prerequisites!
        raise Provisioning::Errors::ValidationError.new(
          "Config not generated",
          field: :config_text
        ) if service_order.config_text.blank?
      end
    end
  end
end
