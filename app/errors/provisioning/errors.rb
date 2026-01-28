# frozen_string_literal: true

module Provisioning
  module Errors
    class BaseError < StandardError
      attr_reader :original_error, :metadata

      def initialize(message = nil, original_error: nil, **metadata)
        @original_error = original_error
        @metadata = metadata
        super(message || default_message)
      end

      def to_normalized_string
        "#{self.class.name.demodulize}: #{message}"
      end

      def to_event_metadata
        {
          error_class: self.class.name,
          error_type: self.class.name.demodulize.underscore,
          error_message: message,
          original_error_class: original_error&.class&.name,
          original_error_message: original_error&.message
        }.merge(metadata).compact
      end

      private

      def default_message
        "An error occurred during provisioning"
      end
    end

    class ValidationError < BaseError
      attr_reader :field

      def initialize(message = nil, field: nil, **kwargs)
        @field = field
        super(message, **kwargs.merge(field: field))
      end

      private

      def default_message
        field ? "Validation failed for #{field}" : "Validation failed"
      end
    end

    class DeviceUnreachable < BaseError
      attr_reader :device_serial, :device_ip

      def initialize(message = nil, device_serial: nil, device_ip: nil, **kwargs)
        @device_serial = device_serial
        @device_ip = device_ip
        super(message, **kwargs.merge(device_serial: device_serial, device_ip: device_ip))
      end

      private

      def default_message
        if device_serial
          "Device #{device_serial} is unreachable"
        else
          "Device is unreachable"
        end
      end
    end

    class AllocationError < BaseError
      attr_reader :resource_type

      def initialize(message = nil, resource_type: nil, **kwargs)
        @resource_type = resource_type
        super(message, **kwargs.merge(resource_type: resource_type))
      end

      private

      def default_message
        resource_type ? "Failed to allocate #{resource_type}" : "Resource allocation failed"
      end
    end

    class ConfigurationError < BaseError
      private

      def default_message
        "Configuration generation failed"
      end
    end

    class PushError < BaseError
      private

      def default_message
        "Failed to push configuration to device"
      end
    end

    class ConnectivityError < BaseError
      private

      def default_message
        "Connectivity verification failed"
      end
    end
  end
end
