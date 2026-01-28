# frozen_string_literal: true

module Provisioning
  module Tasks
    class VerifyConnectivity < Base
      def execute
        result = Network::DeviceClient.verify_connectivity(device: device)

        {
          verified: true,
          ping_ms: result[:ping_ms],
          verified_at: result[:verified_at]
        }
      rescue Network::DeviceClient::DeviceUnreachableError => e
        raise Provisioning::Errors::DeviceUnreachable.new(
          "Device unreachable during verification: #{e.message}",
          device_serial: device.serial,
          original_error: e
        )
      rescue Network::DeviceClient::VerifyConnectivityError => e
        raise Provisioning::Errors::ConnectivityError.new(
          "Connectivity verification failed: #{e.message}",
          original_error: e
        )
      end
    end
  end
end
