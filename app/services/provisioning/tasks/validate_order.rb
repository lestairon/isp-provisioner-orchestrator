# frozen_string_literal: true

module Provisioning
  module Tasks
    class ValidateOrder < Base
      def execute
        validate_customer!
        validate_device!
        validate_plan!

        { validated: true, validated_at: Time.current.iso8601 }
      end

      private

      def validate_customer!
        raise Provisioning::Errors::ValidationError.new(
          "Customer is missing",
          field: :customer
        ) if customer.nil?

        raise Provisioning::Errors::ValidationError.new(
          "Customer name is blank",
          field: :customer_name
        ) if customer.name.blank?
      end

      def validate_device!
        raise Provisioning::Errors::ValidationError.new(
          "Device is missing",
          field: :device
        ) if device.nil?

        raise Provisioning::Errors::ValidationError.new(
          "Device serial is blank",
          field: :device_serial
        ) if device.serial.blank?

        raise Provisioning::Errors::ValidationError.new(
          "Device MAC address is blank",
          field: :device_mac
        ) if device.mac.blank?
      end

      def validate_plan!
        raise Provisioning::Errors::ValidationError.new(
          "Plan is blank",
          field: :plan
        ) if service_order.plan.blank?

        raise Provisioning::Errors::ValidationError.new(
          "Segment is blank",
          field: :segment
        ) if service_order.segment.blank?
      end
    end
  end
end
