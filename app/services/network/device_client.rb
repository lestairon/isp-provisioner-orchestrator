# frozen_string_literal: true

module Network
  class DeviceClient
    class DeviceUnreachableError < StandardError; end
    class PushConfigError < StandardError; end
    class VerifyConnectivityError < StandardError; end

    class << self
      def push_config(device:, config_text:)
        check_reachability!(device)
        simulate_network_delay

        {
          success: true,
          device_id: device.id,
          device_serial: device.serial,
          config_hash: Digest::SHA256.hexdigest(config_text)[0..15],
          pushed_at: Time.current.iso8601
        }
      end

      def verify_connectivity(device:)
        check_reachability!(device)
        simulate_network_delay

        {
          success: true,
          device_id: device.id,
          device_serial: device.serial,
          ping_ms: rand(5..50),
          verified_at: Time.current.iso8601
        }
      end

      private

      def check_reachability!(device)
        if device.simulate_unreachable?
          raise DeviceUnreachableError,
            "Device #{device.serial} is unreachable (simulate_unreachable=true)"
        end
      end

      def simulate_network_delay
        return if Rails.env.test?

        sleep(rand(0.1..0.5))
      end
    end
  end
end
